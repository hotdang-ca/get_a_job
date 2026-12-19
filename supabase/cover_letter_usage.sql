-- Usage log for the generate-cover-letter edge function.
-- Run this once in the Supabase SQL editor before deploying the function.
-- The edge function uses the service role key, which bypasses RLS.
-- No policies are added, so app clients cannot read or write this table.

create table if not exists public.cover_letter_usage (
  id uuid primary key default gen_random_uuid(),
  created_at timestamptz not null default now(),
  user_id uuid references auth.users(id) on delete set null,
  ip_hash text not null,
  kind text not null check (kind in ('user', 'guest'))
);

create index if not exists cover_letter_usage_created_at_idx
  on public.cover_letter_usage (created_at);

create index if not exists cover_letter_usage_ip_hash_created_at_idx
  on public.cover_letter_usage (ip_hash, created_at);

create index if not exists cover_letter_usage_user_id_created_at_idx
  on public.cover_letter_usage (user_id, created_at);

alter table public.cover_letter_usage enable row level security;
