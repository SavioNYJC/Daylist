begin;

create extension if not exists pg_trgm with schema extensions;

-- Suggests usernames close to what was typed (prefix or trigram match) so typos can be corrected.
create or replace function public.search_usernames(query text)
returns table (username text)
language sql
stable
security invoker
set search_path = ''
as $$
  select p.username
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
