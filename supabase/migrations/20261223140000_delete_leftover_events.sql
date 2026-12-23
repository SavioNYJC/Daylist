-- PERMANENTLY deletes events that are in no playlist. Deleting an event in the
-- app used to remove only its playlist entry, leaving its name, notes and
-- location behind. To see how many rows this removes, first run:
--
--   select count(*) from public.events e
--   where e.created_at < now() - interval '1 day'
--     and not exists (
--       select 1 from public.playlist_items pi where pi.event_id = e.id
--     );
--
-- The one-day margin protects events the app is still adding to a playlist.
delete from public.events e
where e.created_at < now() - interval '1 day'
  and not exists (
    select 1 from public.playlist_items pi where pi.event_id = e.id
  );
