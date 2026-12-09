-- Jalankan seluruh berkas ini sekali melalui Supabase Dashboard > SQL Editor.

create table if not exists public.wallets (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  name text not null,
  currency text not null default 'IDR',
  initial_balance numeric not null default 0 check (initial_balance >= 0),
  monthly_budget numeric not null default 0 check (monthly_budget >= 0),
  cycle_start_day integer not null default 1 check (cycle_start_day between 1 and 31),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (user_id),
  unique (id, user_id)
);

create table if not exists public.categories (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  name text not null,
  transaction_type text not null check (transaction_type in ('income', 'expense')),
  icon_key text not null default 'other',
  color_hex text not null default '#7A8B84',
  is_default boolean not null default false,
  created_at timestamptz not null default now(),
  unique (user_id, name, transaction_type),
  unique (id, user_id)
);

create table if not exists public.transactions (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  wallet_id text not null,
  category_id text not null,
  transaction_type text not null check (transaction_type in ('income', 'expense')),
  amount numeric not null check (amount > 0),
  transaction_date date not null,
  note text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (wallet_id, user_id)
    references public.wallets(id, user_id) on delete restrict,
  foreign key (category_id, user_id)
    references public.categories(id, user_id) on delete restrict
);

create index if not exists wallets_user_id_idx on public.wallets(user_id);
create index if not exists categories_user_id_idx on public.categories(user_id);
create index if not exists transactions_user_id_idx on public.transactions(user_id);
create index if not exists transactions_user_date_idx
  on public.transactions(user_id, transaction_date desc, created_at desc);

alter table public.wallets enable row level security;
alter table public.categories enable row level security;
alter table public.transactions enable row level security;

revoke all on public.wallets, public.categories, public.transactions from anon;
grant select, insert, update, delete
  on public.wallets, public.categories, public.transactions to authenticated;

drop policy if exists "wallets_select_own" on public.wallets;
create policy "wallets_select_own" on public.wallets for select to authenticated
  using ((select auth.uid()) = user_id);
drop policy if exists "wallets_insert_own" on public.wallets;
create policy "wallets_insert_own" on public.wallets for insert to authenticated
  with check ((select auth.uid()) = user_id);
drop policy if exists "wallets_update_own" on public.wallets;
create policy "wallets_update_own" on public.wallets for update to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
drop policy if exists "wallets_delete_own" on public.wallets;
create policy "wallets_delete_own" on public.wallets for delete to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "categories_select_own" on public.categories;
create policy "categories_select_own" on public.categories for select to authenticated
  using ((select auth.uid()) = user_id);
drop policy if exists "categories_insert_own" on public.categories;
create policy "categories_insert_own" on public.categories for insert to authenticated
  with check ((select auth.uid()) = user_id);
drop policy if exists "categories_update_own" on public.categories;
create policy "categories_update_own" on public.categories for update to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
drop policy if exists "categories_delete_own" on public.categories;
create policy "categories_delete_own" on public.categories for delete to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "transactions_select_own" on public.transactions;
create policy "transactions_select_own" on public.transactions for select to authenticated
  using ((select auth.uid()) = user_id);
drop policy if exists "transactions_insert_own" on public.transactions;
create policy "transactions_insert_own" on public.transactions for insert to authenticated
  with check ((select auth.uid()) = user_id);
drop policy if exists "transactions_update_own" on public.transactions;
create policy "transactions_update_own" on public.transactions for update to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
drop policy if exists "transactions_delete_own" on public.transactions;
create policy "transactions_delete_own" on public.transactions for delete to authenticated
  using ((select auth.uid()) = user_id);

-- Uang titipan disimpan sebagai ledger terpisah dan tidak pernah masuk ke
-- wallets/categories/transactions utama.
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

-- Tabungan emas fisik disimpan terpisah dan tidak pernah masuk ke saldo,
-- anggaran, kategori, atau transaksi utama.
create table if not exists public.gold_purchases (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  product_type text not null check (product_type in ('antam', 'jewelry')),
  weight_grams numeric(16, 4) not null check (weight_grams > 0),
  total_price numeric(20, 2) not null check (total_price > 0),
  purchase_date date not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists gold_purchases_user_date_idx
  on public.gold_purchases(user_id, purchase_date desc, created_at desc);

alter table public.gold_purchases enable row level security;

revoke all on public.gold_purchases from anon;
grant select, insert, update, delete
  on public.gold_purchases to authenticated;

drop policy if exists "gold_purchases_select_own"
  on public.gold_purchases;
create policy "gold_purchases_select_own"
  on public.gold_purchases for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "gold_purchases_insert_own"
  on public.gold_purchases;
create policy "gold_purchases_insert_own"
  on public.gold_purchases for insert to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "gold_purchases_update_own"
  on public.gold_purchases;
create policy "gold_purchases_update_own"
  on public.gold_purchases for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "gold_purchases_delete_own"
  on public.gold_purchases;
create policy "gold_purchases_delete_own"
  on public.gold_purchases for delete to authenticated
  using ((select auth.uid()) = user_id);
