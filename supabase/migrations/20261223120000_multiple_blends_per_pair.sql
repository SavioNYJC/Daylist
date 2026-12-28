begin;

-- Two people can now have several blends, as long as their dates don't
-- overlap (checked by the app when inviting). Rows used to be identified by
-- the user pair, so a past blend blocked every new one.
alter table public.blends
  add column if not exists blend_id uuid not null default gen_random_uuid();
create unique index if not exists blends_blend_id_key
  on public.blends (blend_id);

-- Drop whatever enforces one row per pair, including a primary key or unique
-- constraint made in the dashboard under an unknown name.
do $$
declare
  item record;
begin
  for item in
    select i.indexrelid::regclass as index_name, c.conname
    from pg_index i
    left join pg_constraint c
      on c.conindid = i.indexrelid and c.conrelid = i.indrelid
    where i.indrelid = 'public.blends'::regclass
      and i.indisunique
      and (
        select array_agg(a.attname::text order by a.attname::text)
        from pg_attribute a
        where a.attrelid = i.indrelid and a.attnum = any (i.indkey)
      ) = array['user1_id', 'user2_id']
  loop
    if item.conname is null then
      execute format('drop index %s', item.index_name);
    else
      execute format('alter table public.blends drop constraint %I', item.conname);
    end if;
  end loop;

  if not exists (
    select 1 from pg_constraint
    where conrelid = 'public.blends'::regclass and contype = 'p'
  ) then
    alter table public.blends add primary key (blend_id);
  end if;
end;
$$;

create index if not exists blends_user_pair_idx
  on public.blends (user1_id, user2_id);

-- Hide one specific blend from the archive, not every blend with that person.
alter table public.archived_blend_deletions
  add column if not exists blend_id uuid
    references public.blends(blend_id) on delete cascade;

-- Only blends that were already past when hidden: a newer blend between the
-- same two people must not inherit the old one's marker.
update public.archived_blend_deletions d
set blend_id = b.blend_id
from public.blends b
where d.blend_id is null
  and b.user1_id = d.user1_id
  and b.user2_id = d.user2_id
  and b.status = 'accepted'
  and (d.deleted_at at time zone 'UTC')::date
    >= all (select unnest(b.selected_dates));

-- Markers left behind by blends that no longer exist.
delete from public.archived_blend_deletions where blend_id is null;

alter table public.archived_blend_deletions
  drop constraint if exists archived_blend_deletions_pkey;
alter table public.archived_blend_deletions
  add primary key (user_id, blend_id);

commit;
