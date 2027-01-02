-- 022_quick_mix_isolation_and_rls.sql
-- Isolate student-generated Quick Mix tests so they are visible only to their creator
-- and never leak to other students or flood the public tests catalog.

ALTER TABLE public.tests
  ADD COLUMN IF NOT EXISTS created_by UUID REFERENCES auth.users(id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS idx_tests_type_created_by
  ON public.tests (test_type, created_by)
  WHERE test_type = 'mixed_test';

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
        total_marks, negative_marking, negative_marks, is_published, created_by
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
        TRUE,
        v_user_id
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

-- Restrict Quick Mix (mixed_test) rows in tests RLS to only the student who created them
DROP POLICY IF EXISTS "Students can view published tests" ON public.tests;
CREATE POLICY "Students can view published tests"
  ON public.tests
  FOR SELECT
  TO anon, authenticated
  USING (
    is_published = TRUE
    AND (
      test_type IS DISTINCT FROM 'mixed_test'
      OR created_by = auth.uid()
    )
    AND (
      subject_id IS NULL
      OR EXISTS (
        SELECT 1
          FROM public.subjects s
         WHERE s.id = tests.subject_id
           AND s.is_active = TRUE
      )
    )
  );