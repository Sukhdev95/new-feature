BEGIN;

-- 1. Report करने से Question/Test बंद न हो
create or replace function public.submit_question_report(
  p_question_id uuid, p_reason text, p_note text default null
) returns uuid language plpgsql security definer set search_path = '' as $$
declare v_id uuid;
begin
  if auth.uid() is null then raise exception 'Please login first.'; end if;
  if p_question_id is null or p_reason is null
     or p_reason not in ('wrong_answer','typo','translation_issue','other') then
    raise exception 'Valid question ID and reason are required.';
  end if;
  select id into v_id from public.question_reports
   where question_id = p_question_id and reported_by = auth.uid() and status = 'open' limit 1;
  if v_id is null then
    insert into public.question_reports (question_id, reported_by, reason, note)
    values (p_question_id, auth.uid(), p_reason, left(nullif(btrim(p_note), ''), 500))
    returning id into v_id;
  end if;
  return v_id;
end $$;

-- 2. Server time limit (60 sec grace)
create or replace function public.is_attempt_expired(p_attempt_id uuid)
returns boolean language sql security definer set search_path = '' as $$
  select exists (
    select 1 from public.test_attempts a join public.tests t on t.id = a.test_id
    where a.id = p_attempt_id and a.user_id = auth.uid() and t.duration_minutes > 0
      and clock_timestamp() > a.started_at + make_interval(mins => t.duration_minutes::int, secs => 60)
  );
$$;
revoke all on function public.is_attempt_expired(uuid) from public, anon, authenticated;

do $$ begin
  if to_regprocedure('public.save_answer_core(uuid,uuid,uuid,boolean)') is null then
    alter function public.save_test_attempt_answer(uuid,uuid,uuid,boolean) rename to save_answer_core;
  end if;
  if to_regprocedure('public.finalize_attempt_core(uuid,uuid,jsonb,integer)') is null then
    alter function public.finalize_test_attempt(uuid,uuid,jsonb,integer) rename to finalize_attempt_core;
  end if;
end $$;
revoke all on function public.save_answer_core(uuid,uuid,uuid,boolean) from public, anon, authenticated;
revoke all on function public.finalize_attempt_core(uuid,uuid,jsonb,integer) from public, anon, authenticated;

create or replace function public.save_test_attempt_answer(
  p_attempt_id uuid, p_question_id uuid, p_selected_option_id uuid,
  p_is_marked_for_review boolean default false
) returns void language plpgsql security definer set search_path = '' as $$
begin
  if public.is_attempt_expired(p_attempt_id) then raise exception 'Test time is over.'; end if;
  perform public.save_answer_core(p_attempt_id, p_question_id, p_selected_option_id, p_is_marked_for_review);
end $$;

-- देर से Submit पर सिर्फ समय रहते Save हुए Answers गिने जाएँगे
create or replace function public.finalize_test_attempt(
  p_attempt_id uuid, p_test_id uuid, p_answers jsonb, p_time_taken_seconds integer default 0
) returns uuid language plpgsql security definer set search_path = '' as $$
begin
  if public.is_attempt_expired(p_attempt_id) then
    select coalesce(jsonb_agg(jsonb_build_object(
             'question_id', q.id, 'selected_option_id', aa.selected_option_id)), '[]'::jsonb)
      into p_answers
      from public.test_questions tq
      join public.questions q on q.id = tq.question_id and q.is_active
      left join public.attempt_answers aa
        on aa.attempt_id = p_attempt_id and aa.question_id = q.id
     where tq.test_id = p_test_id;
  end if;
  return public.finalize_attempt_core(p_attempt_id, p_test_id, p_answers, p_time_taken_seconds);
end $$;

revoke all on function public.save_test_attempt_answer(uuid,uuid,uuid,boolean) from public, anon;
revoke all on function public.finalize_test_attempt(uuid,uuid,jsonb,integer) from public, anon;
grant execute on function public.save_test_attempt_answer(uuid,uuid,uuid,boolean) to authenticated;
grant execute on function public.finalize_test_attempt(uuid,uuid,jsonb,integer) to authenticated;

-- 4. Leaderboard सिर्फ login वालों के लिए
revoke execute on function public.get_student_leaderboard_v2(text,uuid,uuid,text) from public, anon;

COMMIT;
