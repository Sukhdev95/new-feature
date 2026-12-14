New-Item -ItemType Directory -Force -Path "supabase\migrations" | Out-Null
@'
BEGIN;

CREATE TABLE IF NOT EXISTS public.question_reports (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    question_id UUID NOT NULL REFERENCES public.questions(id) ON DELETE CASCADE,
    reported_by UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    reason TEXT NOT NULL CHECK (reason IN ('wrong_answer', 'typo', 'translation_issue', 'other')),
    note TEXT,
    status TEXT NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'resolved', 'dismissed')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_question_reports_question_status
    ON public.question_reports (question_id, status);

ALTER TABLE public.question_reports ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Students can view own question reports" ON public.question_reports;
CREATE POLICY "Students can view own question reports"
    ON public.question_reports FOR SELECT TO authenticated
    USING (auth.uid() = reported_by);

DROP POLICY IF EXISTS "Admins can manage question reports" ON public.question_reports;
CREATE POLICY "Admins can manage question reports"
    ON public.question_reports FOR ALL TO authenticated
    USING (
        EXISTS (
            SELECT 1 FROM public.admin_users au
            WHERE au.user_id = auth.uid() AND au.is_active = TRUE
        )
    )
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.admin_users au
            WHERE au.user_id = auth.uid() AND au.is_active = TRUE
        )
    );

CREATE OR REPLACE FUNCTION public.submit_question_report(
    p_question_id UUID,
    p_reason TEXT,
    p_note TEXT DEFAULT NULL
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_user_id UUID := auth.uid();
    v_report_id UUID;
    v_clean_note TEXT := NULLIF(BTRIM(COALESCE(p_note, '')), '');
BEGIN
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Please login first.';
    END IF;

    IF p_question_id IS NULL OR p_reason NOT IN ('wrong_answer', 'typo', 'translation_issue', 'other') THEN
        RAISE EXCEPTION 'Valid question ID and reason are required.';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM public.questions q WHERE q.id = p_question_id) THEN
        RAISE EXCEPTION 'Question not found.';
    END IF;

    INSERT INTO public.question_reports (question_id, reported_by, reason, note)
    VALUES (p_question_id, v_user_id, p_reason, LEFT(v_clean_note, 500))
    RETURNING id INTO v_report_id;

    UPDATE public.question_quality_reviews qr
       SET review_status = 'pending',
           review_note = COALESCE(
               'Student report (' || p_reason || ')' ||
               CASE WHEN v_clean_note IS NOT NULL THEN ': ' || LEFT(v_clean_note, 200) ELSE '' END,
               qr.review_note
           ),
           updated_at = NOW()
     WHERE qr.question_id = p_question_id;

    RETURN v_report_id;
END;
$$;

REVOKE ALL ON FUNCTION public.submit_question_report(UUID, TEXT, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.submit_question_report(UUID, TEXT, TEXT) TO authenticated;

CREATE OR REPLACE FUNCTION public.create_quick_mix_test(
    p_subject_id UUID DEFAULT NULL,
    p_topic_id UUID DEFAULT NULL,
    p_origin TEXT DEFAULT 'both',
    p_question_count INTEGER DEFAULT 10
)
RETURNS TABLE (
    test_id UUID,
    title TEXT,
    duration_minutes INTEGER,
    total_questions INTEGER,
    total_marks INTEGER
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_user_id UUID := auth.uid();
    v_count INTEGER;
    v_picked_count INTEGER := 0;
    v_total_marks NUMERIC(10,2) := 0;
    v_duration INTEGER;
    v_test_id UUID;
    v_title TEXT;
    v_picked_ids UUID[];
BEGIN
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Please login first.';
    END IF;

    IF public.is_student_blocked(v_user_id) THEN
        RAISE EXCEPTION 'Your account has been suspended.';
    END IF;

    v_count := CASE
        WHEN p_question_count IN (10, 20, 30) THEN p_question_count
        ELSE 10
    END;

    SELECT ARRAY_AGG(picked.id), COUNT(*)::INTEGER, COALESCE(SUM(picked.marks), 0)
      INTO v_picked_ids, v_picked_count, v_total_marks
      FROM (
          SELECT q.id, COALESCE(q.marks, 1) AS marks
            FROM public.questions q
            JOIN public.question_quality_reviews qr ON qr.question_id = q.id
           WHERE q.is_active = TRUE
             AND qr.review_status = 'approved'
             AND qr.source_verified = TRUE
             AND qr.answer_verified = TRUE
             AND qr.fact_verified = TRUE
             AND (p_subject_id IS NULL OR q.subject_id = p_subject_id)
             AND (p_topic_id IS NULL OR q.topic_id = p_topic_id)
             AND (p_origin = 'both' OR p_origin IS NULL OR q.question_origin = p_origin)
           ORDER BY RANDOM()
           LIMIT v_count
      ) AS picked;

    IF COALESCE(v_picked_count, 0) = 0 THEN
        RAISE EXCEPTION 'No approved questions match these filters.';
    END IF;

    v_duration := GREATEST(5, v_picked_count);
    v_title := 'Quick Mix (' || v_picked_count || ' Qs)';

    INSERT INTO public.tests (
        title, title_hi, title_en, description, test_type,
        subject_id, topic_id, duration_minutes, total_questions,
        total_marks, negative_marking, negative_marks, is_published
    )
    VALUES (
        v_title,
        'क्विक मिक्स (' || v_picked_count || ' प्रश्न)',
        v_title,
        'Auto-generated practice set from verified questions.',
        'mixed_test',
        p_subject_id,
        p_topic_id,
        v_duration,
        v_picked_count,
        GREATEST(1, ROUND(v_total_marks)::INTEGER),
        FALSE,
        0,
        TRUE
    )
    RETURNING id INTO v_test_id;

    INSERT INTO public.test_questions (test_id, question_id, sort_order, marks, negative_marks)
    SELECT
        v_test_id,
        q.id,
        ord.pos::INTEGER,
        COALESCE(q.marks, 1),
        COALESCE(q.negative_marks, 0)
      FROM unnest(v_picked_ids) WITH ORDINALITY AS ord(question_id, pos)
      JOIN public.questions q ON q.id = ord.question_id;

    RETURN QUERY
    SELECT v_test_id, v_title, v_duration, v_picked_count, GREATEST(1, ROUND(v_total_marks)::INTEGER);
END;
$$;

REVOKE ALL ON FUNCTION public.create_quick_mix_test(UUID, UUID, TEXT, INTEGER) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_quick_mix_test(UUID, UUID, TEXT, INTEGER) TO authenticated;

CREATE OR REPLACE FUNCTION public.get_resumable_test_attempt()
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_user_id UUID := auth.uid();
    v_row RECORD;
    v_remaining INTEGER;
    v_answers JSONB;
    v_review_ids JSONB;
BEGIN
    IF v_user_id IS NULL THEN
        RETURN NULL;
    END IF;

    SELECT
        ta.id AS attempt_id,
        ta.test_id,
        ta.started_at,
        COALESCE(t.title_hi, t.title_en, t.title, 'Test') AS test_title,
        COALESCE(t.duration_minutes, 30) AS duration_minutes,
        COALESCE(t.total_marks, 0)::INTEGER AS total_marks
      INTO v_row
      FROM public.test_attempts ta
      JOIN public.tests t ON t.id = ta.test_id
     WHERE ta.user_id = v_user_id
       AND ta.status = 'in_progress'
     ORDER BY ta.started_at DESC
     LIMIT 1;

    IF v_row.attempt_id IS NULL THEN
        RETURN NULL;
    END IF;

    v_remaining := (v_row.duration_minutes * 60) - GREATEST(
        0,
        FLOOR(EXTRACT(EPOCH FROM (clock_timestamp() - v_row.started_at)))::INTEGER
    );

    IF v_remaining <= 0 THEN
        RETURN NULL;
    END IF;

    SELECT COALESCE(
        jsonb_object_agg(aa.question_id::TEXT, aa.selected_option_id::TEXT),
        '{}'::JSONB
    )
      INTO v_answers
      FROM public.attempt_answers aa
     WHERE aa.attempt_id = v_row.attempt_id
       AND aa.selected_option_id IS NOT NULL;

    SELECT COALESCE(jsonb_agg(aa.question_id::TEXT), '[]'::JSONB)
      INTO v_review_ids
      FROM public.attempt_answers aa
     WHERE aa.attempt_id = v_row.attempt_id
       AND aa.is_marked_for_review = TRUE;

    RETURN jsonb_build_object(
        'attempt_id', v_row.attempt_id,
        'test_id', v_row.test_id,
        'test_title', v_row.test_title,
        'duration_minutes', v_row.duration_minutes,
        'total_marks', v_row.total_marks,
        'remaining_seconds', v_remaining,
        'saved_answers', v_answers,
        'review_ids', v_review_ids
    );
END;
$$;

REVOKE ALL ON FUNCTION public.get_resumable_test_attempt() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_resumable_test_attempt() TO authenticated;

COMMIT;
'@ | Set-Content "supabase\migrations\010_new_features.sql" -Encoding UTF8