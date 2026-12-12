-- apps/student_app/supabase/migrations/009_security_and_rpc_fixes.sql
BEGIN;

-- 1. पुराने टूटे हुए 002 submit_test_attempt फंक्शन को सुरक्षित रूप से हटाएँ
DROP FUNCTION IF EXISTS public.submit_test_attempt(UUID, JSONB, UUID, INTEGER);

-- 2. Announcements के सटीक Read Counts के लिए RPC (1000-row limit समस्या का स्थायी समाधान)
CREATE OR REPLACE FUNCTION public.get_announcement_read_counts()
RETURNS TABLE (announcement_id UUID, read_count BIGINT)
LANGUAGE sql
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT ar.announcement_id, COUNT(*)::BIGINT AS read_count
  FROM public.announcement_reads ar
  WHERE EXISTS (
    SELECT 1 FROM public.admin_users au
    WHERE au.user_id = auth.uid() AND au.is_active = TRUE
  )
  GROUP BY ar.announcement_id;
$$;

REVOKE ALL ON FUNCTION public.get_announcement_read_counts() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_announcement_read_counts() TO authenticated;

-- 3. Blocked Student को नया Test शुरू करने से रोकने के लिए Helper Check
CREATE OR REPLACE FUNCTION public.is_student_blocked(p_user_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.student_account_status sas
    WHERE sas.user_id = p_user_id
      AND sas.status = 'blocked'
  );
$$;

REVOKE ALL ON FUNCTION public.is_student_blocked(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_student_blocked(UUID) TO authenticated;

COMMIT;