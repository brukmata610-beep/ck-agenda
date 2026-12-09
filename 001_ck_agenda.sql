-- CK AGENDA: schema inicial para Supabase
-- Execute no SQL Editor do projeto Supabase.
-- Crie primeiro os usuários em Authentication > Users e confirme os e-mails.
-- Depois substitua os e-mails abaixo pelos e-mails reais de cada proprietário.

create table if not exists public.ck_profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username text unique not null check (username in ('bruno','claudio')),
  full_name text not null,
  role text not null default 'admin' check (role = 'admin'),
  created_at timestamptz not null default now()
);

create table if not exists public.ck_clients (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  phone text,
  address text,
  notes text,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now()
);

create table if not exists public.ck_services (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  client_name text not null,
  scheduled_at timestamptz,
  status text not null default 'Agendado'
    check (status in ('Agendado','Pendente','Em andamento','Concluído')),
  notes text,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now()
);

create table if not exists public.ck_payments (
  id uuid primary key default gen_random_uuid(),
  description text not null,
  amount_cents bigint not null default 0 check (amount_cents >= 0),
  paid_at date,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now()
);

create table if not exists public.ck_quotes (
  id uuid primary key default gen_random_uuid(),
  client_name text not null,
  description text not null,
  total_cents bigint not null default 0 check (total_cents >= 0),
  labor_only boolean not null default false,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now()
);

alter table public.ck_profiles enable row level security;
alter table public.ck_clients enable row level security;
alter table public.ck_services enable row level security;
alter table public.ck_payments enable row level security;
alter table public.ck_quotes enable row level security;

-- Perfil só pode ser lido por usuários autenticados. Os registros da CK
-- ficam compartilhados entre os dois administradores autorizados.
create policy "profiles_read_authenticated" on public.ck_profiles
for select to authenticated using (true);

create policy "clients_admin_all" on public.ck_clients
for all to authenticated
using (exists (select 1 from public.ck_profiles p where p.id = auth.uid() and p.role = 'admin'))
with check (exists (select 1 from public.ck_profiles p where p.id = auth.uid() and p.role = 'admin'));

create policy "services_admin_all" on public.ck_services
for all to authenticated
using (exists (select 1 from public.ck_profiles p where p.id = auth.uid() and p.role = 'admin'))
with check (exists (select 1 from public.ck_profiles p where p.id = auth.uid() and p.role = 'admin'));

create policy "payments_admin_all" on public.ck_payments
for all to authenticated
using (exists (select 1 from public.ck_profiles p where p.id = auth.uid() and p.role = 'admin'))
with check (exists (select 1 from public.ck_profiles p where p.id = auth.uid() and p.role = 'admin'));

create policy "quotes_admin_all" on public.ck_quotes
for all to authenticated
using (exists (select 1 from public.ck_profiles p where p.id = auth.uid() and p.role = 'admin'))
with check (exists (select 1 from public.ck_profiles p where p.id = auth.uid() and p.role = 'admin'));

-- Login com nome de usuário: o app consulta esta função antes do signInWithPassword.
-- Troque os dois e-mails pelos e-mails usados ao criar os usuários no Supabase.
create or replace function public.ck_login_email(p_username text)
returns text
language sql
security definer
set search_path = ''
as $$
  select u.email::text
  from auth.users u
  join public.ck_profiles p on p.id = u.id
  where p.username = lower(trim(p_username))
    and p.username in ('bruno','claudio')
  limit 1;
$$;

revoke all on function public.ck_login_email(text) from public;
grant execute on function public.ck_login_email(text) to anon, authenticated;

-- IMPORTANTE: vincule os usuários reais depois de criá-los em Authentication > Users.
-- Exemplo (substitua os e-mails):
-- insert into public.ck_profiles (id, username, full_name, role)
-- select id, 'bruno', 'Bruno Henrique', 'admin' from auth.users where email = 'EMAIL_REAL_DO_BRUNO';
-- insert into public.ck_profiles (id, username, full_name, role)
-- select id, 'claudio', 'Cláudio Kowalski', 'admin' from auth.users where email = 'EMAIL_REAL_DO_CLAUDIO';