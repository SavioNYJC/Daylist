begin;

-- Blend partners used to be able to read ALL of each other's events (every
-- date, every column, including location and notes) because the policy below
-- only checked that an accepted blend existed. Partners now go through
-- blend_partner_events(), which returns only the side-by-side columns and only
-- for a day the blend covers. Owners keep full access through their own
-- policies, which this migration does not touch.
drop policy if exists "Blend partners read events" on public.events;

-- Events of `partner` overlapping [day_start, day_end), if the caller has an
-- accepted blend with them that includes `day`. day_start/day_end are the
-- caller's local midnights in UTC; they must sit within that date's possible
-- time zone offsets (UTC-12..UTC+14) and span at most 25 hours (DST), so a
-- caller can't widen the window beyond the shared day.
create or replace function public.blend_partner_events(
  partner uuid,
  day date,
  day_start timestamptz,
  day_end timestamptz
)
returns table (
  event_name text,
  start_time timestamptz,
  end_time timestamptz,
  icon_codepoint integer,
  completed_at timestamptz
)
language sql
stable
security definer
set search_path = ''
as $$
  select
    e.event_name::text,
    e.start_time::timestamptz,
    e.end_time::timestamptz,
    e.icon_codepoint,
    e.completed_at
  from public.events e
  where e.user_id = partner
    and e.end_time > day_start
    and e.start_time < day_end
    and day_end > day_start
    and day_end - day_start <= interval '25 hours'
    -- Deleting a playlist leaves its events behind; don't show those.
    and exists (select 1 from public.playlist_items pi where pi.event_id = e.id)
    and day_start between (day::timestamp at time zone 'UTC') - interval '14 hours'
                      and (day::timestamp at time zone 'UTC') + interval '12 hours'
    and exists (
      select 1
      from public.blends b
      where b.status = 'accepted'
        and day = any (b.selected_dates)
        and (
          (b.user1_id = (select auth.uid()) and b.user2_id = partner)
          or (b.user2_id = (select auth.uid()) and b.user1_id = partner)
        )
    )
  order by e.start_time;
$$;

revoke all on function public.blend_partner_events(uuid, date, timestamptz, timestamptz) from public, anon;
grant execute on function public.blend_partner_events(uuid, date, timestamptz, timestamptz) to authenticated;

commit;
