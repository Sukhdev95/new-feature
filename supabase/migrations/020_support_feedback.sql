-- TestKosh: In-app student support, bug reports, question error reports, and feature suggestions.
-- Students can submit and view their own tickets; active admins can view and update status/notes.

BEGIN;

CREATE TABLE IF NOT EXISTS public.support_feedback (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    category TEXT NOT NULL CHECK (category IN ('bug', 'question_error', 'suggestion', 'account_help')),
    subject TEXT NOT NULL,
    message TEXT NOT NULL,
    screen_context TEXT NULL,
    status TEXT NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'in_review', 'resolved')),
    admin_note TEXT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);

CREATE INDEX IF NOT EXISTS idx_support_feedback_user_created
    ON public.support_feedback (user_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_support_feedback_status_created
    ON public.support_feedback (status, created_at DESC);

ALTER TABLE public.support_feedback ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Students can view own support feedback" ON public.support_feedback;
CREATE POLICY "Students can view own support feedback"
    ON public.support_feedback
    FOR SELECT
    TO authenticated
    USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Students can submit own support feedback" ON public.support_feedback;
CREATE POLICY "Students can submit own support feedback"
    ON public.support_feedback
    FOR INSERT
    TO authenticated
    WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Admins can view all support feedback" ON public.support_feedback;
CREATE POLICY "Admins can view all support feedback"
    ON public.support_feedback
    FOR SELECT
    TO authenticated
    USING (
        EXISTS (
            SELECT 1
            FROM public.admin_users au
            WHERE au.user_id = auth.uid()
              AND au.is_active = true
              AND au.role = 'admin'
        )
    );

DROP POLICY IF EXISTS "Admins can update support feedback" ON public.support_feedback;
CREATE POLICY "Admins can update support feedback"
    ON public.support_feedback
    FOR UPDATE
    TO authenticated
    USING (
        EXISTS (
            SELECT 1
            FROM public.admin_users au
            WHERE au.user_id = auth.uid()
              AND au.is_active = true
              AND au.role = 'admin'
        )
    )
    WITH CHECK (
        EXISTS (
            SELECT 1
            FROM public.admin_users au
            WHERE au.user_id = auth.uid()
              AND au.is_active = true
              AND au.role = 'admin'
        )
    );

GRANT SELECT, INSERT ON TABLE public.support_feedback TO authenticated;
GRANT UPDATE (status, admin_note, updated_at) ON TABLE public.support_feedback TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.support_feedback TO service_role;

COMMIT;
