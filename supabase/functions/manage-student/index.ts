
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

const corsHeaders = {
  "Access-Control-Allow-Origin": Deno.env.get("ALLOWED_ORIGIN") || "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function jsonResponse(data: unknown, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: {
      ...corsHeaders,
      "Content-Type": "application/json",
    },
  });
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  if (req.method !== "POST") {
    return jsonResponse({ error: "Method not allowed" }, 405);
  }

  try {
    // Server-side Service Role Client
    const adminClient = createClient(supabaseUrl, serviceRoleKey, {
      auth: {
        autoRefreshToken: false,
        persistSession: false,
      },
    });

    // 1. Authorization Header Validation
    const authHeader = req.headers.get("Authorization");

    if (!authHeader || !/^Bearer\s+\S+$/i.test(authHeader)) {
      return jsonResponse({ error: "Valid Authorization token required" }, 401);
    }

    const token = authHeader.replace(/^Bearer\s+/i, "").trim();

    // 2. Verify JWT with Supabase Auth
    const {
      data: { user },
      error: userError,
    } = await adminClient.auth.getUser(token);

    if (userError || !user) {
      console.error("User verification failed:", userError?.message);
      return jsonResponse({ error: "Invalid login session" }, 401);
    }

    // 3. Verify Active Admin AND Admin Role
    const { data: adminRecord, error: adminError } = await adminClient
      .from("admin_users")
      .select("id, is_active, role")
      .eq("user_id", user.id)
      .eq("is_active", true)
      .eq("role", "admin")
      .maybeSingle()

    if (adminError) {
      console.error("Admin verification failed:", adminError.message);
      return jsonResponse({ error: "Unable to verify admin access" }, 500);
    }

    if (!adminRecord) {
      return jsonResponse({ error: "Active Admin access required" }, 403);
    }

    // 4. Parse and Validate Request Body
    let body: Record<string, unknown>;

    try {
      const parsedBody = await req.json();

      if (
        !parsedBody ||
        typeof parsedBody !== "object" ||
        Array.isArray(parsedBody)
      ) {
        return jsonResponse({ error: "Invalid request body" }, 400);
      }

      body = parsedBody as Record<string, unknown>;
    } catch {
      return jsonResponse({ error: "Invalid JSON request body" }, 400);
    }

    const studentId =
      typeof body.student_id === "string" ? body.student_id.trim() : "";

    const action =
      typeof body.action === "string" ? body.action.trim() : "";

    const reason =
      typeof body.reason === "string" ? body.reason.trim() : "";

    const uuidPattern =
      /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

    if (!uuidPattern.test(studentId)) {
      return jsonResponse({ error: "Valid student_id is required" }, 400);
    }

    if (!["block", "unblock"].includes(action)) {
      return jsonResponse({
        error: "Action must be block or unblock",
      }, 400);
    }

    if (reason.length > 1000) {
      return jsonResponse({
        error: "Reason cannot exceed 1000 characters",
      }, 400);
    }

    // 5. Prevent Admin From Changing Own Account
    if (studentId === user.id) {
      return jsonResponse({
        error: "You cannot change your own account status",
      }, 400);
    }

    // 6. Verify Target Auth User Exists
    const { data: student, error: studentError } =
      await adminClient.auth.admin.getUserById(studentId);

    if (studentError || !student.user) {
      return jsonResponse({ error: "Student account not found" }, 404);
    }

    // 7. Never Allow Admin Accounts to Be Blocked as Students
    // Fail closed if the admin lookup itself fails.
    const { data: targetAdmin, error: targetAdminError } = await adminClient
      .from("admin_users")
      .select("id")
      .eq("user_id", studentId)
      .maybeSingle();

    if (targetAdminError) {
      console.error("Target admin lookup failed:", targetAdminError.message);
      return jsonResponse({
        error: "Unable to verify target account permissions",
      }, 500);
    }

    if (targetAdmin) {
      return jsonResponse({
        error: "Admin accounts cannot be blocked from Student Management",
      }, 403);
    }

    // 8. Read Current Student Status
    const { data: currentStatus, error: statusError } = await adminClient
      .from("student_account_status")
      .select("*")
      .eq("user_id", studentId)
      .maybeSingle();

    if (statusError) {
      throw statusError;
    }

    const isCurrentlyBlocked = currentStatus?.status === "blocked";

    if (action === "block" && isCurrentlyBlocked) {
      return jsonResponse({ error: "Student is already blocked" }, 409);
    }

    if (action === "unblock" && !isCurrentlyBlocked) {
      return jsonResponse({ error: "Student is not blocked" }, 409);
    }

    const newStatus = action === "block" ? "blocked" : "active";
    const now = new Date().toISOString();

    // 9. Save New Student Status (update existing row or insert new row)
    const statusPayload = {
      user_id: studentId,
      status: newStatus,
      block_reason: action === "block" ? reason || null : null,
      blocked_at: action === "block" ? now : null,
      blocked_by: action === "block" ? user.id : null,
      updated_at: now,
    };

    const { error: updateError } = currentStatus
      ? await adminClient
          .from("student_account_status")
          .update(statusPayload)
          .eq("user_id", studentId)
      : await adminClient
          .from("student_account_status")
          .insert(statusPayload);

    if (updateError) {
      console.error("Status save failed:", updateError);
      throw updateError;
    }

    // 10. Apply Supabase Auth Ban / Unban
    const { error: authUpdateError } =
      await adminClient.auth.admin.updateUserById(studentId, {
        ban_duration: action === "block" ? "876000h" : "none",
      });

    if (authUpdateError) {
      // Restore previous database status if Auth update fails.
      if (currentStatus) {
        const { error: rollbackError } = await adminClient
          .from("student_account_status")
          .update(currentStatus)
          .eq("user_id", studentId);

        if (rollbackError) {
          console.error("Status rollback failed:", rollbackError.message);
        }
      } else {
        const { error: rollbackError } = await adminClient
          .from("student_account_status")
          .delete()
          .eq("user_id", studentId);

        if (rollbackError) {
          console.error("Status rollback failed:", rollbackError.message);
        }
      }

      console.error("Auth ban/unban failed:", authUpdateError);
      throw authUpdateError;
    }

    // 11. Save Action History
    const { error: historyError } = await adminClient
      .from("student_account_history")
      .insert({
        student_id: studentId,
        action: action === "block" ? "blocked" : "unblocked",
        reason: reason || null,
        performed_by: user.id,
      });

    if (historyError) {
      // Status change succeeded; log history failure for investigation.
      console.error("History insert failed:", historyError.message);
    }

    return jsonResponse({
      success: true,
      message:
        action === "block"
          ? "Student account blocked successfully"
          : "Student account unblocked successfully",
      student_id: studentId,
      status: newStatus,
    });
  } catch (error) {
    console.error("Manage Student Error:", error);
    const detail =
      error && typeof error === "object" && "message" in error && typeof error.message === "string"
        ? error.message
        : "";

    return jsonResponse({
      error: detail
        ? `Internal server error while updating student account: ${detail}`
        : "Internal server error while updating student account",
    }, 500);
  }
});
