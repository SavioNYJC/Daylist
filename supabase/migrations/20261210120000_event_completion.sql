-- Event completion lives on the event row so it syncs across devices and is
-- visible to blend partners (previously it was only stored on-device).
alter table public.events
  add column if not exists completed_at timestamptz;
