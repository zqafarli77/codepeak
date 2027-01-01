-- Run once in Supabase SQL Editor before publishing the updated site.
create table if not exists public.practice_progress (
 user_id uuid not null references auth.users(id) on delete cascade,
 problem_id integer not null,
 created_at timestamptz not null default now(),
 primary key (user_id, problem_id)
);
alter table public.practice_progress enable row level security;
grant select, insert, update on public.practice_progress to authenticated;
create policy "read own practice progress" on public.practice_progress for select to authenticated using (auth.uid() = user_id);
create policy "insert own practice progress" on public.practice_progress for insert to authenticated with check (auth.uid() = user_id);
create policy "update own practice progress" on public.practice_progress for update to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id);
