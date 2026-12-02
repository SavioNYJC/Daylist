begin;

-- Profile icon: a photo if uploaded, else a chosen icon + colour, else the username initial.
alter table public.profiles
  add column if not exists avatar_url text,
  add column if not exists avatar_icon integer,
  add column if not exists avatar_color bigint;

-- Public-read bucket; each user may only write inside their own <user_id>/ folder.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('avatars', 'avatars', true, 2097152, array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do nothing;

drop policy if exists "Users upload own avatar" on storage.objects;
create policy "Users upload own avatar"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'avatars'
  and (storage.foldername(name))[1] = (select auth.uid())::text
);

drop policy if exists "Users update own avatar" on storage.objects;
create policy "Users update own avatar"
on storage.objects for update to authenticated
using (
  bucket_id = 'avatars'
  and (storage.foldername(name))[1] = (select auth.uid())::text
);

drop policy if exists "Users delete own avatar" on storage.objects;
create policy "Users delete own avatar"
on storage.objects for delete to authenticated
using (
  bucket_id = 'avatars'
  and (storage.foldername(name))[1] = (select auth.uid())::text
);

-- Return type changes, so the function must be recreated.
drop function if exists public.search_usernames(text);
create function public.search_usernames(query text)
returns table (
  username text,
  avatar_url text,
  avatar_icon integer,
  avatar_color bigint
)
language sql
stable
security invoker
set search_path = ''
as $$
  select p.username, p.avatar_url, p.avatar_icon, p.avatar_color
  from public.profiles p
  where p.username is not null
    and p.user_id <> auth.uid()
    and char_length(btrim(query)) >= 2
    and (
      strpos(lower(p.username), lower(btrim(query))) = 1
      or extensions.similarity(lower(p.username), lower(btrim(query))) > 0.2
    )
  order by
    strpos(lower(p.username), lower(btrim(query))) = 1 desc,
    extensions.similarity(lower(p.username), lower(btrim(query))) desc
  limit 5;
$$;

revoke all on function public.search_usernames(text) from public;
grant execute on function public.search_usernames(text) to authenticated;

commit;
