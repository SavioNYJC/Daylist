begin;

-- Brings public.blends to the shape lib/services/blend_service.dart expects.
-- Safe to run on a fresh project or on top of the dashboard-made table.
create table if not exists public.blends (
  user1_id uuid not null references auth.users(id) on delete cascade,
  user2_id uuid not null references auth.users(id) on delete cascade,
  status text not null default 'pending',
  selected_dates date[] not null default '{}',
  description text,
  created_at timestamptz not null default now()
);

alter table public.blends
  add column if not exists status text not null default 'pending',
  add column if not exists selected_dates date[] not null default '{}',
  add column if not exists description text,
  add column if not exists created_at timestamptz not null default now();

-- The app writes 'pending' / 'accepted' / 'rejected' as plain strings; an enum
-- without 'rejected' (or a bool) makes declining an invite fail.
-- Only converted when needed: retyping a column that existing policies
-- reference fails, so a column that is already text is left alone.
do $$
begin
  if (
    select data_type
    from information_schema.columns
    where table_schema = 'public' and table_name = 'blends' and column_name = 'status'
  ) <> 'text' then
    alter table public.blends alter column status drop default;
    alter table public.blends alter column status type text using status::text;
  end if;
end;
$$;
alter table public.blends alter column status set default 'pending';

alter table public.blends drop constraint if exists blends_status_check;
alter table public.blends add constraint blends_status_check
  check (status in ('pending', 'accepted', 'rejected'));

alter table public.blends drop constraint if exists blends_distinct_users;
alter table public.blends add constraint blends_distinct_users
  check (user1_id <> user2_id);

-- One row per inviter/invitee pair; the app looks rows up by this pair.
create unique index if not exists blends_user_pair_key
  on public.blends (user1_id, user2_id);

alter table public.blends enable row level security;

drop policy if exists "Blend members read blends" on public.blends;
create policy "Blend members read blends"
  on public.blends for select to authenticated
  using ((select auth.uid()) in (user1_id, user2_id));

drop policy if exists "Users send blend invitations" on public.blends;
create policy "Users send blend invitations"
  on public.blends for insert to authenticated
  with check (user1_id = (select auth.uid()) and status = 'pending');

drop policy if exists "Invitees respond to blend invitations" on public.blends;
create policy "Invitees respond to blend invitations"
  on public.blends for update to authenticated
  using (user2_id = (select auth.uid()) and status = 'pending')
  with check (user2_id = (select auth.uid()) and status in ('accepted', 'rejected'));

-- Re-inviting after a decline deletes the old row, from either side.
drop policy if exists "Blend members delete blends" on public.blends;
create policy "Blend members delete blends"
  on public.blends for delete to authenticated
  using ((select auth.uid()) in (user1_id, user2_id));

grant select, insert, update, delete on public.blends to authenticated;

-- Accepted blend partners can read each other's events (side-by-side view,
-- home previews and completion state).
drop policy if exists "Blend partners read events" on public.events;
create policy "Blend partners read events"
  on public.events for select to authenticated
  using (
    exists (
      select 1
      from public.blends b
      where b.status = 'accepted'
        and (
          (b.user1_id = (select auth.uid()) and b.user2_id = events.user_id)
          or (b.user2_id = (select auth.uid()) and b.user1_id = events.user_id)
        )
    )
  );

create index if not exists blends_user2_id_idx on public.blends (user2_id);
create index if not exists events_user_id_start_time_idx
  on public.events (user_id, start_time);

commit;
