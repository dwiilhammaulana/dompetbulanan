-- Jalankan berkas ini sekali melalui Supabase Dashboard > SQL Editor.
-- Tabungan Emas sepenuhnya terpisah dari transaksi dan saldo utama.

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
