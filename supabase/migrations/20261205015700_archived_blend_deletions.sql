begin;

create table if not exists public.archived_blend_deletions (
  user_id uuid not null references auth.users(id) on delete cascade,
  user1_id uuid not null,
  user2_id uuid not null,
  deleted_at timestamptz not null default now(),
  primary key (user_id, user1_id, user2_id),
  check (user1_id <> user2_id),
  check (user_id = user1_id or user_id = user2_id)
);

alter table public.archived_blend_deletions enable row level security;

drop policy if exists "Users read their own archived blend deletions"
  on public.archived_blend_deletions;
create policy "Users read their own archived blend deletions"
  on public.archived_blend_deletions
  for select to authenticated
  using (user_id = (select auth.uid()));

drop policy if exists "Users insert their own archived blend deletions"
  on public.archived_blend_deletions;
create policy "Users insert their own archived blend deletions"
  on public.archived_blend_deletions
  for insert to authenticated
  with check (user_id = (select auth.uid()));

drop policy if exists "Users update their own archived blend deletions"
  on public.archived_blend_deletions;
create policy "Users update their own archived blend deletions"
  on public.archived_blend_deletions
  for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

grant select, insert, update
  on public.archived_blend_deletions
  to authenticated;

commit;
