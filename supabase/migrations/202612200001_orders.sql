create table if not exists public.orders (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  order_number text not null,
  subtotal numeric(12, 2) not null check (subtotal >= 0),
  delivery_fee numeric(12, 2) not null default 0 check (delivery_fee >= 0),
  discount numeric(12, 2) not null default 0 check (discount >= 0),
  total numeric(12, 2) not null check (total >= 0),
  payment_method text not null default 'cod',
  payment_status text not null default 'pending',
  shipping_address jsonb not null,
  contact_email text not null default '',
  sms_updates_enabled boolean not null default false,
  estimated_delivery timestamptz not null,
  tracking_code text not null,
  status text not null default 'confirmed'
    check (status in (
      'confirmed', 'processing', 'packed', 'shipped',
      'out_for_delivery', 'delivered', 'cancelled'
    )),
  status_history jsonb not null default '[]'::jsonb,
  notifications jsonb not null default '[]'::jsonb,
  notes text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.order_items (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  product_id text not null,
  product_name text not null,
  product_image text not null default '',
  unit_price numeric(12, 2) not null check (unit_price >= 0),
  quantity integer not null check (quantity between 1 and 99),
  variant text not null default 'Default',
  seller text not null default 'Filnera Store',
  seller_id text not null default '',
  created_at timestamptz not null default now()
);

alter table public.orders
  add column if not exists seller_id text,
  add column if not exists order_number text,
  add column if not exists subtotal numeric(12, 2),
  add column if not exists delivery_fee numeric(12, 2),
  add column if not exists discount numeric(12, 2),
  add column if not exists total numeric(12, 2),
  add column if not exists total_amount numeric(12, 2),
  add column if not exists payment_method text,
  add column if not exists payment_status text,
  add column if not exists contact_email text,
  add column if not exists sms_updates_enabled boolean,
  add column if not exists estimated_delivery timestamptz,
  add column if not exists tracking_code text,
  add column if not exists status_history jsonb,
  add column if not exists notifications jsonb,
  add column if not exists notes text,
  add column if not exists created_at timestamptz,
  add column if not exists updated_at timestamptz;

alter table public.order_items
  add column if not exists product_name text,
  add column if not exists product_image text,
  add column if not exists unit_price numeric(12, 2),
  add column if not exists price_at_purchase numeric(12, 2),
  add column if not exists variant text,
  add column if not exists seller text,
  add column if not exists seller_id text,
  add column if not exists created_at timestamptz;

do $$
declare
  foreign_key record;
  status_check record;
begin
  for foreign_key in
    select constraint_row.conname
    from pg_constraint as constraint_row
    join pg_attribute as column_row
      on column_row.attrelid = constraint_row.conrelid
      and column_row.attnum = any(constraint_row.conkey)
    where constraint_row.conrelid = 'public.order_items'::regclass
      and constraint_row.contype = 'f'
      and column_row.attname = 'product_id'
  loop
    execute format(
      'alter table public.order_items drop constraint %I',
      foreign_key.conname
    );
  end loop;

  for foreign_key in
    select constraint_row.conname
    from pg_constraint as constraint_row
    join pg_attribute as column_row
      on column_row.attrelid = constraint_row.conrelid
      and column_row.attnum = any(constraint_row.conkey)
    where constraint_row.conrelid = 'public.orders'::regclass
      and constraint_row.contype = 'f'
      and column_row.attname = 'seller_id'
  loop
    execute format(
      'alter table public.orders drop constraint %I',
      foreign_key.conname
    );
  end loop;

  for status_check in
    select conname
    from pg_constraint
    where conrelid = 'public.orders'::regclass
      and contype = 'c'
      and pg_get_constraintdef(oid) ilike '%status%'
  loop
    execute format(
      'alter table public.orders drop constraint %I',
      status_check.conname
    );
  end loop;
end;
$$;

alter table public.order_items
  alter column product_id drop default,
  alter column product_id type text using product_id::text;
alter table public.orders
  alter column seller_id drop default,
  alter column seller_id type text using seller_id::text;

do $$
begin
  if to_regclass('public.products') is not null then
    update public.order_items as order_item
    set product_name = product.name
    from public.products as product
    where product.id::text = order_item.product_id
      and (order_item.product_name is null or btrim(order_item.product_name) = '');
  end if;
end;
$$;

update public.orders
set
  status = case
    when coalesce(status, 'confirmed') = 'pending' then 'confirmed'
    else coalesce(status, 'confirmed')
  end,
  order_number = coalesce(
    nullif(btrim(order_number), ''),
    'FLN-MIG-' || replace(id::text, '-', '')
  ),
  subtotal = coalesce(subtotal, total_amount, total, 0),
  total = coalesce(total, total_amount, subtotal, 0),
  total_amount = coalesce(total_amount, total, subtotal, 0),
  delivery_fee = coalesce(delivery_fee, 0),
  discount = coalesce(discount, 0),
  payment_method = coalesce(payment_method, 'cod'),
  payment_status = coalesce(payment_status, 'pending'),
  contact_email = coalesce(contact_email, ''),
  sms_updates_enabled = coalesce(sms_updates_enabled, false),
  estimated_delivery = coalesce(
    estimated_delivery,
    created_at + interval '5 days',
    now() + interval '5 days'
  ),
  tracking_code = coalesce(
    nullif(btrim(tracking_code), ''),
    'TRK-' || replace(id::text, '-', '')
  ),
  status_history = coalesce(status_history, '[]'::jsonb),
  notifications = coalesce(notifications, '[]'::jsonb),
  notes = coalesce(notes, ''),
  created_at = coalesce(created_at, now()),
  updated_at = coalesce(updated_at, now());

update public.order_items
set
  product_name = coalesce(nullif(btrim(product_name), ''), 'Product'),
  product_image = coalesce(product_image, ''),
  unit_price = coalesce(unit_price, price_at_purchase, 0),
  price_at_purchase = coalesce(price_at_purchase, unit_price, 0),
  variant = coalesce(variant, 'Default'),
  seller = coalesce(seller, 'Filnera Store'),
  seller_id = coalesce(seller_id, ''),
  created_at = coalesce(created_at, now());

alter table public.orders
  alter column order_number set not null,
  alter column subtotal set default 0,
  alter column subtotal set not null,
  alter column delivery_fee set default 0,
  alter column delivery_fee set not null,
  alter column discount set default 0,
  alter column discount set not null,
  alter column total set not null,
  alter column total_amount set not null,
  alter column payment_method set default 'cod',
  alter column payment_method set not null,
  alter column payment_status set default 'pending',
  alter column payment_status set not null,
  alter column contact_email set default '',
  alter column contact_email set not null,
  alter column sms_updates_enabled set default false,
  alter column sms_updates_enabled set not null,
  alter column estimated_delivery set not null,
  alter column tracking_code set not null,
  alter column status set default 'confirmed',
  alter column status set not null,
  alter column status_history set default '[]'::jsonb,
  alter column status_history set not null,
  alter column notifications set default '[]'::jsonb,
  alter column notifications set not null,
  alter column notes set default '',
  alter column notes set not null,
  alter column created_at set default now(),
  alter column created_at set not null,
  alter column updated_at set default now(),
  alter column updated_at set not null;

alter table public.order_items
  alter column product_id type text using product_id::text,
  alter column product_name set default 'Product',
  alter column product_name set not null,
  alter column product_image set default '',
  alter column product_image set not null,
  alter column unit_price set not null,
  alter column price_at_purchase set not null,
  alter column variant set default 'Default',
  alter column variant set not null,
  alter column seller set default 'Filnera Store',
  alter column seller set not null,
  alter column seller_id set default '',
  alter column seller_id set not null,
  alter column created_at set default now(),
  alter column created_at set not null;

create unique index if not exists orders_order_number_idx
  on public.orders (order_number);
create unique index if not exists orders_tracking_code_idx
  on public.orders (tracking_code);

alter table public.orders
  add constraint orders_status_check
  check (status in (
    'confirmed', 'processing', 'packed', 'shipped',
    'out_for_delivery', 'delivered', 'cancelled'
  ));

create index if not exists orders_user_created_idx
  on public.orders (user_id, created_at desc);
create index if not exists orders_status_created_idx
  on public.orders (status, created_at desc);
create index if not exists order_items_seller_order_idx
  on public.order_items (seller_id, order_id);

alter table public.orders enable row level security;
alter table public.order_items enable row level security;

drop policy if exists "Users can view own orders" on public.orders;
create policy "Users can view own orders"
  on public.orders for select to authenticated
  using (auth.uid() = user_id);

drop policy if exists "Users can view own order items" on public.order_items;
create policy "Users can view own order items"
  on public.order_items for select to authenticated
  using (
    exists (
      select 1
      from public.orders
      where orders.id = order_items.order_id
        and orders.user_id = auth.uid()
    )
  );

revoke all on public.orders, public.order_items from anon, authenticated;
grant select on public.orders, public.order_items to authenticated;
grant all on public.orders, public.order_items to service_role;

drop function if exists public.create_order_with_items(jsonb, jsonb);
create function public.create_order_with_items(
  order_data jsonb,
  item_data jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  created_order_id uuid;
begin
  if auth.role() is distinct from 'service_role' then
    raise exception 'service role required' using errcode = '42501';
  end if;

  if jsonb_typeof(item_data) is distinct from 'array'
     or jsonb_array_length(item_data) = 0 then
    raise exception 'order must contain items' using errcode = '22023';
  end if;

  insert into public.orders (
    user_id, seller_id, order_number, subtotal, delivery_fee, discount,
    total, total_amount,
    payment_method, payment_status, shipping_address, contact_email,
    sms_updates_enabled, estimated_delivery, tracking_code, status,
    status_history, notifications, notes, created_at, updated_at
  )
  values (
    (order_data->>'user_id')::uuid,
    coalesce(order_data->>'seller_id', ''),
    order_data->>'order_number',
    (order_data->>'subtotal')::numeric,
    coalesce((order_data->>'delivery_fee')::numeric, 0),
    coalesce((order_data->>'discount')::numeric, 0),
    (order_data->>'total')::numeric,
    (order_data->>'total')::numeric,
    coalesce(order_data->>'payment_method', 'cod'),
    coalesce(order_data->>'payment_status', 'pending'),
    order_data->'shipping_address',
    coalesce(order_data->>'contact_email', ''),
    coalesce((order_data->>'sms_updates_enabled')::boolean, false),
    (order_data->>'estimated_delivery')::timestamptz,
    order_data->>'tracking_code',
    coalesce(order_data->>'status', 'confirmed'),
    coalesce(order_data->'status_history', '[]'::jsonb),
    coalesce(order_data->'notifications', '[]'::jsonb),
    coalesce(order_data->>'notes', ''),
    coalesce((order_data->>'created_at')::timestamptz, now()),
    coalesce((order_data->>'updated_at')::timestamptz, now())
  )
  returning id into created_order_id;

  insert into public.order_items (
    order_id, product_id, product_name, product_image, unit_price,
    price_at_purchase,
    quantity, variant, seller, seller_id
  )
  select
    created_order_id,
    item->>'product_id',
    item->>'product_name',
    coalesce(item->>'product_image', ''),
    (item->>'unit_price')::numeric,
    (item->>'unit_price')::numeric,
    (item->>'quantity')::integer,
    coalesce(item->>'variant', 'Default'),
    coalesce(item->>'seller', 'Filnera Store'),
    coalesce(item->>'seller_id', '')
  from jsonb_array_elements(item_data) as line_items(item);

  return (
    select to_jsonb(order_row) || jsonb_build_object(
      'order_items',
      coalesce(
        jsonb_agg(to_jsonb(item_row) order by item_row.created_at)
          filter (where item_row.id is not null),
        '[]'::jsonb
      )
    )
    from public.orders as order_row
    left join public.order_items as item_row
      on item_row.order_id = order_row.id
    where order_row.id = created_order_id
    group by order_row.id
  );
end;
$$;

revoke all on function public.create_order_with_items(jsonb, jsonb)
  from public, anon, authenticated;
grant execute on function public.create_order_with_items(jsonb, jsonb)
  to service_role;
