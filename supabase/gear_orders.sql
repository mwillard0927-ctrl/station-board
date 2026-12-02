-- Gear (coat) orders from the Station Board "Gear Order" button.
-- Run once in Supabase → SQL Editor. Uses the same dispatch password as the driver list (roster_secret).

create table if not exists gear_orders (
  id bigint generated always as identity primary key,
  created_at timestamptz not null default now(),
  name text not null,
  items jsonb not null,          -- [{item, size, qty, price}]
  total numeric(8,2) not null,
  device text
);
alter table gear_orders enable row level security;   -- no policies: only the two functions below touch it

create or replace function submit_gear_order(n text, its jsonb, tot numeric, dev text)
returns bigint language plpgsql security definer set search_path = public as $$
declare new_id bigint;
begin
  if coalesce(trim(n),'') = '' or jsonb_typeof(its) <> 'array' or jsonb_array_length(its) = 0
     or jsonb_array_length(its) > 30 or tot <= 0 or tot > 5000 then
    raise exception 'bad order';
  end if;
  insert into gear_orders(name, items, total, device) values (left(trim(n),60), its, tot, left(dev,40))
  returning id into new_id;
  return new_id;
end $$;

create or replace function read_gear_orders(pw text)
returns setof gear_orders language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from roster_secret where pw_hash = encode(sha256(convert_to(pw, 'UTF8')), 'hex')) then
    raise exception 'denied';
  end if;
  return query select * from gear_orders order by created_at;
end $$;

grant execute on function submit_gear_order(text, jsonb, numeric, text) to anon;
grant execute on function read_gear_orders(text) to anon;
