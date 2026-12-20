-- Agencies, staff, groups. Run once per Neon branch, after 001_progress.sql.
-- It first removes the earlier draft group tables (no real data in them yet).
drop policy if exists mutawif_sees_progress on progress;
drop trigger if exists progress_touch on progress;
drop function if exists join_group(text);
drop function if exists touch_progress();
drop table if exists group_members, groups, mutawifs cascade;

create table agencies (
  id            uuid primary key default gen_random_uuid(),
  name          text not null check (length(name) between 1 and 120),
  license_no    text,
  contact_phone text,
  status        text not null default 'active' check (status in ('active', 'suspended')),
  created_at    timestamptz not null default now()
);
create table agency_staff (
  user_id   text primary key,
  agency_id uuid not null references agencies(id) on delete cascade,
  role      text not null check (role in ('admin', 'mutawif')),
  name      text not null
);

-- Who am I? Read with definer rights so the policies do not loop. Suspended agencies get nothing.
create function my_agency_id() returns uuid language sql stable security definer set search_path = public as $$
  select s.agency_id from agency_staff s join agencies a on a.id = s.agency_id
  where s.user_id = auth.user_id() and a.status = 'active' $$;
create function my_role() returns text language sql stable security definer set search_path = public as $$
  select s.role from agency_staff s join agencies a on a.id = s.agency_id
  where s.user_id = auth.user_id() and a.status = 'active' $$;
revoke execute on function my_agency_id(), my_role() from public, anonymous;
grant execute on function my_agency_id(), my_role() to authenticated;

create table groups (
  id         uuid primary key default gen_random_uuid(),
  agency_id  uuid not null default my_agency_id() references agencies(id) on delete cascade,
  name       text not null check (length(name) between 1 and 80),
  code       text not null unique default upper(substr(md5(random()::text), 1, 6)),
  mutawif_id text not null default auth.user_id() references agency_staff(user_id),
  created_at timestamptz not null default now()
);
create table group_members (
  user_id     text primary key,               -- one group per pilgrim
  group_id    uuid not null references groups(id) on delete cascade,
  group_name  text not null,
  agency_name text not null,
  name        text,
  email       text,
  joined_at   timestamptz not null default now()
);

alter table progress add column if not exists updated_at timestamptz not null default now();
create function touch_progress() returns trigger language plpgsql as $$
begin new.updated_at = now(); return new; end $$;
create trigger progress_touch before update on progress
  for each row execute function touch_progress();

alter table agencies      enable row level security;
alter table agency_staff  enable row level security;
alter table groups        enable row level security;
alter table group_members enable row level security;

create policy own_agency on agencies for select to authenticated using (id = my_agency_id());
create policy colleagues on agency_staff for select to authenticated using (agency_id = my_agency_id());
create policy admin_removes_staff on agency_staff for delete to authenticated
  using (agency_id = my_agency_id() and my_role() = 'admin' and user_id <> auth.user_id());

-- Admins see every group of their agency. A mutawif sees only their own groups.
create policy staff_groups on groups for all to authenticated
  using (agency_id = my_agency_id() and (my_role() = 'admin' or mutawif_id = auth.user_id()))
  with check (agency_id = my_agency_id()
    and (my_role() = 'admin' or mutawif_id = auth.user_id())
    and exists (select 1 from agency_staff s where s.user_id = mutawif_id and s.agency_id = my_agency_id()));

-- Members: a pilgrim sees their own row. Staff see members of the groups they can see.
create policy member_self on group_members for select to authenticated using (user_id = auth.user_id());
create policy member_leave on group_members for delete to authenticated using (user_id = auth.user_id());
create policy member_of_visible_group on group_members for select to authenticated
  using (exists (select 1 from groups g where g.id = group_members.group_id));
create policy staff_sees_progress on progress for select to authenticated
  using (exists (select 1 from group_members gm where gm.user_id = progress.user_id));

revoke all on agencies, agency_staff, groups, group_members from anonymous;
grant select on agencies, agency_staff to authenticated;
grant delete on agency_staff to authenticated;
grant select, insert, update, delete on groups to authenticated;
grant select, delete on group_members to authenticated;

-- An agency admin adds a registered user as staff, by email.
create function add_staff(p_email text, p_role text default 'mutawif') returns void
language plpgsql security definer set search_path = public, neon_auth as $$
declare u record;
begin
  if my_role() is distinct from 'admin' then raise exception 'not_allowed'; end if;
  if p_role not in ('admin', 'mutawif') then raise exception 'bad_role'; end if;
  select "user".id::text as id, "user".name as name into u from neon_auth."user"
    where lower("user".email) = lower(trim(p_email));
  if not found then raise exception 'no_such_user'; end if;
  insert into agency_staff (user_id, agency_id, role, name) values (u.id, my_agency_id(), p_role, u.name);
end $$;
revoke execute on function add_staff(text, text) from public, anonymous;
grant execute on function add_staff(text, text) to authenticated;

-- A pilgrim joins with a code. Only this function can add members.
create function join_group(code text) returns text
language plpgsql security definer set search_path = public, neon_auth as $$
declare g groups; ag agencies; u record;
begin
  select * into g from groups where groups.code = upper(trim(join_group.code));
  if not found then raise exception 'invalid_code'; end if;
  select * into ag from agencies where agencies.id = g.agency_id and agencies.status = 'active';
  if not found then raise exception 'invalid_code'; end if;
  select "user".name, "user".email into u from neon_auth."user" where "user".id::text = auth.user_id();
  insert into group_members (user_id, group_id, group_name, agency_name, name, email)
    values (auth.user_id(), g.id, g.name, ag.name, u.name, u.email)
  on conflict (user_id) do update
    set group_id = excluded.group_id, group_name = excluded.group_name,
        agency_name = excluded.agency_name, joined_at = now();
  return g.name || ' · ' || ag.name;
end $$;
revoke execute on function join_group(text) from public, anonymous;
grant execute on function join_group(text) to authenticated;

-- Platform admin only (you, in the SQL Editor): create an agency and its first admin.
-- with a as (insert into agencies (name, license_no) values ('Agensi Contoh', 'KPK/LN 0000') returning id)
-- insert into agency_staff (user_id, agency_id, role, name)
--   select u.id::text, a.id, 'admin', u.name from a, neon_auth."user" u where u.email = 'admin@agensi.my';
-- Suspend an agency:  update agencies set status = 'suspended' where name = 'Agensi Contoh';
