-- TestKosh question image support (manual migration; NOT auto-applied)
-- Images live in Supabase Storage. questions.question_media stores URL + small metadata only.

alter table public.questions
  add column if not exists question_media jsonb not null default '[]'::jsonb;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('question-media', 'question-media', true, 307200, array['image/webp'])
on conflict (id) do update set
  public = excluded.public,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

-- Public bucket: students can display question images without authenticated Storage reads.
drop policy if exists "Question media public read" on storage.objects;
create policy "Question media public read"
on storage.objects for select
using (bucket_id = 'question-media');

-- Only active TestKosh admins may upload, replace, or remove question images.
-- Uses the project's existing public.is_active_admin() authorization helper.
drop policy if exists "Question media admin insert" on storage.objects;
create policy "Question media admin insert"
on storage.objects for insert to authenticated
with check (bucket_id = 'question-media' and public.is_active_admin());

drop policy if exists "Question media admin update" on storage.objects;
create policy "Question media admin update"
on storage.objects for update to authenticated
using (bucket_id = 'question-media' and public.is_active_admin())
with check (bucket_id = 'question-media' and public.is_active_admin());

drop policy if exists "Question media admin delete" on storage.objects;
create policy "Question media admin delete"
on storage.objects for delete to authenticated
using (bucket_id = 'question-media' and public.is_active_admin());
