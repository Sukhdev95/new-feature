-- 023_saved_question_check_and_uniform_quick_mix.sql
-- 1. Dedicated secure RPC for checking Saved/Bookmarked Question answers (works for right, wrong,
--    and practice bookmarks while still blocking unsubmitted Live Mock answers).
-- 2. Uniform 1 mark per question in Quick Mix tests (10 Qs = 10 Marks, 20 Qs = 20 Marks, etc.).

CREATE OR REPLACE FUNCTION public.check_saved_question_answer(
    p_question_id UUID,
    p_selected_option_id UUID
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_user_id UUID := auth.uid();
    v_correct_option_id UUID;
    v_exp_text TEXT;
    v_exp_hi TEXT;
    v_exp_en TEXT;
BEGIN
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Please login first.';
    END IF;

    IF public.is_student_blocked(v_user_id) THEN
        RAISE EXCEPTION 'Your account has been suspended.';
    END IF;

    -- Confirm the student has actually bookmarked this question
    IF NOT EXISTS (
        SELECT 1
          FROM public.saved_questions sq
         WHERE sq.user_id = v_user_id
           AND sq.question_id = p_question_id
    ) THEN
        RAISE EXCEPTION 'Question is not in your saved bookmarks.';
    END IF;

    -- Anti-cheat: block revealing answers for any active Live Mock the student has not submitted
    IF EXISTS (
        SELECT 1
          FROM public.test_questions tq
          JOIN public.tests t ON t.id = tq.test_id
         WHERE tq.question_id = p_question_id
           AND t.test_type = 'live_mock'
           AND t.is_published = TRUE
           AND NOT EXISTS (
               SELECT 1
                 FROM public.test_attempts ta
                WHERE ta.test_id = t.id
                  AND ta.user_id = v_user_id
                  AND ta.status = 'submitted'
           )
    ) THEN
        RAISE EXCEPTION 'Submit the Live Mock test before checking this answer.';
    END IF;

    SELECT qa.correct_option_id
      INTO v_correct_option_id
      FROM public.question_answers qa
     WHERE qa.question_id = p_question_id
     LIMIT 1;

    IF v_correct_option_id IS NULL THEN
        RAISE EXCEPTION 'Answer key not available for this question.';
    END IF;

    SELECT qe.explanation_text, qe.explanation_text_hi, qe.explanation_text_en
      INTO v_exp_text, v_exp_hi, v_exp_en
      FROM public.question_explanations qe
     WHERE qe.question_id = p_question_id
     LIMIT 1;

    RETURN jsonb_build_object(
        'question_id', p_question_id,
        'selected_option_id', p_selected_option_id,
        'correct_option_id', v_correct_option_id,
        'is_correct', (p_selected_option_id = v_correct_option_id),
        'explanation_text', v_exp_text,
        'explanation_text_hi', v_exp_hi,
        'explanation_text_en', v_exp_en
    );
END;
$$;

REVOKE ALL ON FUNCTION public.check_saved_question_answer(UUID, UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.check_saved_question_answer(UUID, UUID) TO authenticated;

-- Update Quick Mix to always use uniform 1 mark per question (10 Qs = 10 Marks)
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

    SELECT ARRAY_AGG(picked.id), COUNT(*)::INTEGER
      INTO v_picked_ids, v_picked_count
      FROM (
          SELECT q.id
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
        v_picked_count,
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
        1,
        0
      FROM unnest(v_picked_ids) WITH ORDINALITY AS ord(question_id, pos)
      JOIN public.questions q ON q.id = ord.question_id;

    RETURN QUERY
    SELECT v_test_id, v_title, v_duration, v_picked_count, v_picked_count;
END;
$$;

REVOKE ALL ON FUNCTION public.create_quick_mix_test(UUID, UUID, TEXT, INTEGER) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_quick_mix_test(UUID, UUID, TEXT, INTEGER) TO authenticated;