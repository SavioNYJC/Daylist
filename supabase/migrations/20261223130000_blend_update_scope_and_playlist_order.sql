begin;

-- Invitees could change any column while responding: swapping user1_id for
-- someone else's id and accepting gave access to that person's events.
-- Responding only ever needs the status.
revoke update on public.blends from anon, authenticated;
grant update (status) on public.blends to authenticated;

-- Everyone who sees a profile loads its photo, so it must come from our own
-- bucket and the user's own folder, not a server that could log visitors.
update public.profiles
set avatar_url = null
where avatar_url is not null
  and not starts_with(
    avatar_url,
    'https://owhfuqhpuoluyapbuhge.supabase.co/storage/v1/object/public/avatars/'
      || user_id::text || '/'
  );

alter table public.profiles drop constraint if exists profiles_avatar_url_own;
alter table public.profiles add constraint profiles_avatar_url_own check (
  avatar_url is null
  or starts_with(
    avatar_url,
    'https://owhfuqhpuoluyapbuhge.supabase.co/storage/v1/object/public/avatars/'
      || user_id::text || '/'
  )
);

-- Saves a reordered playlist all at once, so a dropped connection can't leave
-- it half saved. Runs as the caller: the tables' own policies still apply.
-- new_order: [{"id", "start_time", "end_time"}, ...] in playlist order.
create or replace function public.reorder_playlist(
  target_playlist uuid,
  new_order jsonb
)
returns void
language plpgsql
security invoker
set search_path = ''
as $$
declare
  item record;
begin
  for item in
    select
      (entry ->> 'id')::uuid as event_id,
      (entry ->> 'start_time')::timestamptz as start_time,
      (entry ->> 'end_time')::timestamptz as end_time,
      ordinality - 1 as new_position
    from jsonb_array_elements(new_order) with ordinality as rows(entry, ordinality)
  loop
    update public.playlist_items
    set position = item.new_position
    where playlist_id = target_playlist and event_id = item.event_id;
    if not found then
      raise exception 'A playlist item could not be updated.';
    end if;

    update public.events
    set start_time = item.start_time, end_time = item.end_time
    where id = item.event_id;
    if not found then
      raise exception 'An event time could not be saved.';
    end if;
  end loop;
end;
$$;

revoke all on function public.reorder_playlist(uuid, jsonb) from public, anon;
grant execute on function public.reorder_playlist(uuid, jsonb) to authenticated;

commit;
