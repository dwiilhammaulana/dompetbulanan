-- Jalankan berkas ini sekali melalui Supabase Dashboard > SQL Editor.
-- Modul ini sepenuhnya terpisah dari wallets/categories/transactions utama.

create table if not exists public.custody_accounts (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  name text not null check (char_length(btrim(name)) between 1 and 80),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (id, user_id)
);

create table if not exists public.custody_entries (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  account_id text not null,
  entry_type text not null check (entry_type in ('deposit', 'withdrawal')),
  amount numeric not null check (amount > 0),
  entry_date date not null,
  note text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (account_id, user_id)
    references public.custody_accounts(id, user_id) on delete cascade
);

create index if not exists custody_accounts_user_created_idx
  on public.custody_accounts(user_id, created_at desc);
create index if not exists custody_entries_user_account_date_idx
  on public.custody_entries(
    user_id,
    account_id,
    entry_date desc,
    created_at desc
  );

alter table public.custody_accounts enable row level security;
alter table public.custody_entries enable row level security;

revoke all on public.custody_accounts, public.custody_entries from anon;
grant select, insert, update, delete
  on public.custody_accounts, public.custody_entries to authenticated;

drop policy if exists "custody_accounts_select_own"
  on public.custody_accounts;
create policy "custody_accounts_select_own"
  on public.custody_accounts for select to authenticated
  using ((select auth.uid()) = user_id);
drop policy if exists "custody_accounts_insert_own"
  on public.custody_accounts;
create policy "custody_accounts_insert_own"
  on public.custody_accounts for insert to authenticated
  with check ((select auth.uid()) = user_id);
drop policy if exists "custody_accounts_update_own"
  on public.custody_accounts;
create policy "custody_accounts_update_own"
  on public.custody_accounts for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
drop policy if exists "custody_accounts_delete_own"
  on public.custody_accounts;
create policy "custody_accounts_delete_own"
  on public.custody_accounts for delete to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "custody_entries_select_own"
  on public.custody_entries;
create policy "custody_entries_select_own"
  on public.custody_entries for select to authenticated
  using ((select auth.uid()) = user_id);
drop policy if exists "custody_entries_insert_own"
  on public.custody_entries;
create policy "custody_entries_insert_own"
  on public.custody_entries for insert to authenticated
  with check ((select auth.uid()) = user_id);
drop policy if exists "custody_entries_update_own"
  on public.custody_entries;
create policy "custody_entries_update_own"
  on public.custody_entries for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
drop policy if exists "custody_entries_delete_own"
  on public.custody_entries;
create policy "custody_entries_delete_own"
  on public.custody_entries for delete to authenticated
  using ((select auth.uid()) = user_id);
