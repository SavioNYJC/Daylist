-- One playlist per user per day. The app opens the existing playlist when
-- you try to create a second one; this makes the database enforce it too.
--
-- If this fails with "could not create unique index", some days already have
-- more than one playlist. List them with:
--
--   select user_id, date, count(*), array_agg(id) as playlist_ids
--   from public.playlists
--   group by user_id, date
--   having count(*) > 1;
--
-- Delete (or move the events out of) the extras, then run this again.
-- For a timestamptz column the check is per UTC day, which matches the app:
-- it stores each playlist's date as midnight with no offset.

do $$
declare
  column_type text;
begin
  select data_type into column_type
  from information_schema.columns
  where table_schema = 'public'
    and table_name = 'playlists'
    and column_name = 'date';

  if column_type = 'date' then
    execute 'create unique index if not exists playlists_one_per_day
      on public.playlists (user_id, date)';
  elsif column_type = 'timestamp with time zone' then
    execute 'create unique index if not exists playlists_one_per_day
      on public.playlists (user_id, ((date at time zone ''UTC'')::date))';
  else
    execute 'create unique index if not exists playlists_one_per_day
      on public.playlists (user_id, (date::date))';
  end if;
end $$;
