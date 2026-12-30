-- TestKosh: fair subject-wise, exam-wise and overall leaderboard
-- Uses each student's best attempt per test and averages normalized test percentages.
-- Safe to apply alongside the existing get_student_leaderboard RPC.

CREATE OR REPLACE FUNCTION public.get_student_leaderboard_v2(
  p_timeframe text DEFAULT 'all',
  p_test_id uuid DEFAULT NULL,
  p_subject_id uuid DEFAULT NULL,
  p_exam_name text DEFAULT NULL
)
RETURNS TABLE (
  user_id uuid,
  full_name text,
  tests_count bigint,
  obtained_marks numeric,
  total_marks numeric,
  attempted_questions bigint,
  correct_answers bigint,
  wrong_answers bigint,
  time_taken_seconds bigint,
  accuracy numeric
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog', 'public', 'pg_temp'
AS $function$
DECLARE
  v_cutoff timestamptz;
BEGIN
  IF p_timeframe = 'weekly' THEN
    v_cutoff := now() - interval '7 days';
  ELSIF p_timeframe = 'monthly' THEN
    v_cutoff := now() - interval '30 days';
  ELSE
    v_cutoff := NULL;
  END IF;

  RETURN QUERY
  WITH ranked_attempts AS (
    SELECT
      ta.user_id,
      ta.test_id,
      COALESCE(ta.obtained_marks, 0)::numeric AS raw_obtained,
      COALESCE(ta.total_marks, 0)::numeric AS raw_total,
      COALESCE(ta.attempted_questions, 0)::bigint AS attempted_questions,
      COALESCE(ta.correct_answers, 0)::bigint AS correct_answers,
      COALESCE(ta.wrong_answers, 0)::bigint AS wrong_answers,
      COALESCE(ta.time_taken_seconds, 0)::bigint AS time_taken_seconds,
      CASE
        WHEN COALESCE(ta.total_marks, 0) > 0
        THEN (ta.obtained_marks::numeric / ta.total_marks::numeric) * 100
        ELSE 0::numeric
      END AS normalized_score,
      ROW_NUMBER() OVER (
        PARTITION BY ta.user_id, ta.test_id
        ORDER BY
          CASE
            WHEN COALESCE(ta.total_marks, 0) > 0
            THEN ta.obtained_marks::numeric / ta.total_marks::numeric
            ELSE 0
          END DESC,
          COALESCE(ta.time_taken_seconds, 2147483647) ASC,
          COALESCE(ta.submitted_at, ta.created_at) ASC
      ) AS attempt_rank
    FROM public.test_attempts ta
    INNER JOIN public.tests t ON t.id = ta.test_id
    WHERE ta.status = 'submitted' AND ta.user_id IS NOT NULL
      AND t.is_published = true
      AND (p_test_id IS NULL OR ta.test_id = p_test_id)
      AND (p_subject_id IS NULL OR t.subject_id = p_subject_id)
      AND (
        NULLIF(BTRIM(p_exam_name), '') IS NULL
        OR LOWER(BTRIM(t.original_exam_name)) = LOWER(BTRIM(p_exam_name))
      )
      AND (
        v_cutoff IS NULL
        OR COALESCE(ta.submitted_at, ta.created_at) >= v_cutoff
      )
  ),
  best_attempts AS (
    SELECT *
    FROM ranked_attempts
    WHERE attempt_rank = 1
  ),
  aggregated AS (
    SELECT
      ba.user_id,
      COUNT(*)::bigint AS tests_count,
      ROUND(AVG(ba.normalized_score), 2) AS normalized_score_sum,
      (COUNT(*) * 100)::numeric AS normalized_total,
      SUM(ba.attempted_questions)::bigint AS attempted_questions,
      SUM(ba.correct_answers)::bigint AS correct_answers,
      SUM(ba.wrong_answers)::bigint AS wrong_answers,
      SUM(ba.time_taken_seconds)::bigint AS time_taken_seconds
    FROM best_attempts ba
    GROUP BY ba.user_id
    -- एक Test की list छोड़कर, Rank के लिए कम से कम 5 अलग Tests
    HAVING p_test_id IS NOT NULL OR COUNT(*) >= 5
  )
  SELECT
    a.user_id,
    COALESCE(
      NULLIF(BTRIM(p.full_name), ''),
      'Aspirant #' || UPPER(SUBSTRING(a.user_id::text, 1, 4))
    ) AS full_name,
    a.tests_count,
    a.normalized_score_sum AS obtained_marks,
    100::numeric AS total_marks,
    a.attempted_questions,
    a.correct_answers,
    a.wrong_answers,
    a.time_taken_seconds,
    CASE
      WHEN a.attempted_questions > 0
      THEN ROUND(
        (a.correct_answers::numeric / a.attempted_questions::numeric) * 100,
        1
      )
      ELSE 0::numeric
    END AS accuracy
  FROM aggregated a
  LEFT JOIN public.profiles p ON p.id = a.user_id
  ORDER BY a.normalized_score_sum DESC, accuracy DESC, a.time_taken_seconds ASC
  LIMIT 100;
END;
$function$;

REVOKE ALL ON FUNCTION public.get_student_leaderboard_v2(text, uuid, uuid, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_student_leaderboard_v2(text, uuid, uuid, text) TO authenticated;
create or replace function public.get_live_mocks()
returns table (test_id uuid, title text, duration_minutes int, total_marks int,
  starts_at timestamptz, ends_at timestamptz, is_open boolean, my_rank bigint, participants bigint)
language sql security definer set search_path = '' as $$
  with mocks as (
    select t.* from public.tests t
    where t.scheduled_publish_at is not null and t.live_ends_at > now() - interval '3 days'
  ), firsts as (
    -- Live समय के अंदर हर Student का सिर्फ पहला Submit हुआ Attempt
    select distinct on (a.test_id, a.user_id) a.test_id, a.user_id, a.obtained_marks, a.time_taken_seconds
    from public.test_attempts a join mocks m on m.id = a.test_id
    where a.status = 'submitted' and a.user_id is not null and a.started_at >= m.scheduled_publish_at
      and a.submitted_at <= m.live_ends_at + interval '1 minute'
    order by a.test_id, a.user_id, a.submitted_at
  ), ranked as (
    select f.test_id, f.user_id,
      rank() over (partition by f.test_id order by f.obtained_marks desc, f.time_taken_seconds) as r,
      count(*) over (partition by f.test_id) as total
    from firsts f
  )
  select m.id, coalesce(m.title_hi, m.title_en, m.title, 'Live Mock')::text,
    coalesce(m.duration_minutes, 30)::int, coalesce(m.total_marks, 0)::int,
    m.scheduled_publish_at, m.live_ends_at,
    m.is_published and now() between m.scheduled_publish_at and m.live_ends_at,
    r.r, coalesce((select max(x.total) from ranked x where x.test_id = m.id), 0)
  from mocks m left join ranked r on r.test_id = m.id and r.user_id = auth.uid()
  where auth.uid() is not null
  order by m.scheduled_publish_at;
$$;
revoke all on function public.get_live_mocks() from public, anon;
grant execute on function public.get_live_mocks() to authenticated;