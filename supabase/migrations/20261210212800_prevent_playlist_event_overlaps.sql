create or replace function public.prevent_playlist_event_overlap()
returns trigger
language plpgsql
as $$
declare
  candidate_start public.events.start_time%type;
  candidate_end public.events.end_time%type;
begin
  perform pg_advisory_xact_lock(hashtextextended(new.playlist_id::text, 0));

  select start_time, end_time
  into candidate_start, candidate_end
  from public.events
  where id = new.event_id;

  if not found then
    return new;
  end if;

  if exists (
    select 1
    from public.playlist_items item
    join public.events event on event.id = item.event_id
    where item.playlist_id = new.playlist_id
      and item.event_id <> new.event_id
      and event.start_time < candidate_end
      and event.end_time > candidate_start
  ) then
    raise exception using
      errcode = '23P01',
      message = 'This event overlaps with another event in this playlist.';
  end if;

  return new;
end;
$$;

drop trigger if exists prevent_playlist_event_overlap
  on public.playlist_items;

create trigger prevent_playlist_event_overlap
before insert on public.playlist_items
for each row
execute function public.prevent_playlist_event_overlap();
