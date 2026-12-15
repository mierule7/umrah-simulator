create table progress (
  user_id text primary key default auth.user_id(),
  step  int not null default 0 check (step between 0 and 6),
  tawaf int not null default 0 check (tawaf between 0 and 7),
  saie  int not null default 0 check (saie between 0 and 7)
);
alter table progress enable row level security;
create policy own_progress on progress for all to authenticated
  using (auth.user_id() = user_id) with check (auth.user_id() = user_id);
revoke all on progress from anonymous;
grant select, insert, update, delete on progress to authenticated;
