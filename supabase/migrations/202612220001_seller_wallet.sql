create table if not exists public.seller_transactions (
  id uuid primary key default gen_random_uuid(),
  seller_id uuid not null references auth.users(id) on delete cascade,
  amount numeric(12, 2) not null check (amount > 0),
  type text not null check (type in ('credit', 'debit', 'withdrawal')),
  status text not null default 'pending'
    check (status in ('pending', 'cleared', 'failed', 'reversed')),
  description text not null default '' check (char_length(description) <= 240),
  created_at timestamptz not null default now()
);

create index if not exists seller_transactions_owner_created_idx
  on public.seller_transactions (seller_id, created_at desc);

alter table public.seller_transactions enable row level security;
revoke all on public.seller_transactions from public, anon, authenticated;
grant select, insert on public.seller_transactions to service_role;

create or replace function public.get_seller_wallet_summary(p_seller_id uuid)
returns table (
  total_earnings numeric,
  available_balance numeric,
  pending_clearance numeric
)
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select
    coalesce(
      sum(amount) filter (
        where type = 'credit' and status in ('pending', 'cleared')
      ),
      0
    ),
    coalesce(
      sum(
        case
          when type = 'credit' and status = 'cleared' then amount
          when type in ('debit', 'withdrawal') and status in ('pending', 'cleared')
            then -amount
          else 0
        end
      ),
      0
    ),
    coalesce(
      sum(amount) filter (where type = 'credit' and status = 'pending'),
      0
    )
  from public.seller_transactions
  where seller_id = p_seller_id;
$$;

revoke all on function public.get_seller_wallet_summary(uuid)
  from public, anon, authenticated;
grant execute on function public.get_seller_wallet_summary(uuid)
  to service_role;
