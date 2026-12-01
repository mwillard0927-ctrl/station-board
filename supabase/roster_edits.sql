-- Live driver-list edits for the Station Board (dispatch "Edit driver list").
-- Run once in Supabase → SQL Editor. Change YOUR-DISPATCH-PASSWORD on the last line first.

create table if not exists roster_edits (
  day date not null,
  wave text not null check (wave in ('reg','c0')),
  rows text not null,
  updated_at timestamptz not null default now(),
  primary key (day, wave)
);
alter table roster_edits enable row level security;
drop policy if exists "anyone can read roster edits" on roster_edits;
create policy "anyone can read roster edits" on roster_edits for select using (true);
-- no insert/update/delete policies: writes only go through save_roster() below

create table if not exists roster_secret (id int primary key default 1 check (id = 1), pw_hash text not null);
alter table roster_secret enable row level security;   -- no policies = nobody can read it from the app

create or replace function save_roster(pw text, d date, w text, r text)
returns text language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from roster_secret where pw_hash = encode(sha256(convert_to(pw, 'UTF8')), 'hex')) then
    return 'denied';
  end if;
  if r is null then
    delete from roster_edits where day = d and wave = w;          -- "Reset to sheet"
  else
    insert into roster_edits(day, wave, rows, updated_at) values (d, w, r, now())
    on conflict (day, wave) do update set rows = excluded.rows, updated_at = now();
  end if;
  delete from roster_edits where day < current_date - 30;        -- housekeeping
  return 'ok';
end $$;
revoke all on function save_roster(text, date, text, text) from public;
grant execute on function save_roster(text, date, text, text) to anon, authenticated;

-- Same password dispatch already uses in the app:
insert into roster_secret(id, pw_hash) values (1, encode(sha256(convert_to('YOUR-DISPATCH-PASSWORD', 'UTF8')), 'hex'))
on conflict (id) do update set pw_hash = excluded.pw_hash;
