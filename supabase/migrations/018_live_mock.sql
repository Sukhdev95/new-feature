alter table public.tests add column if not exists live_ends_at timestamptz;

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
    where a.status = 'submitted' and a.started_at >= m.scheduled_publish_at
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