create table if not exists public.admins (
  user_id uuid primary key references auth.users(id) on delete cascade,
  email text not null unique,
  criado_em timestamptz not null default now()
);

create table if not exists public.produtos (
  id uuid primary key default gen_random_uuid(),
  nome text not null,
  descricao text not null default '',
  preco numeric(10,2) not null check (preco >= 0),
  categoria text not null,
  foto_url text,
  ativo boolean not null default true,
  ponto_carne boolean not null default false,
  criado_em timestamptz not null default now(),
  atualizado_em timestamptz not null default now()
);

create or replace function public.atualizar_timestamp_produto()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.atualizado_em = now();
  return new;
end;
$$;

drop trigger if exists produtos_atualizar_timestamp on public.produtos;
create trigger produtos_atualizar_timestamp
before update on public.produtos
for each row execute function public.atualizar_timestamp_produto();

create or replace function public.criar_admin_por_email()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.email = 'emy.silva1404@gmail.com' then
    insert into public.admins (user_id, email)
    values (new.id, new.email)
    on conflict (user_id) do update set email = excluded.email;
  end if;
  return new;
end;
$$;

drop trigger if exists auth_criar_admin_por_email on auth.users;
create trigger auth_criar_admin_por_email
after insert on auth.users
for each row execute function public.criar_admin_por_email();

alter table public.admins enable row level security;
alter table public.produtos enable row level security;

drop policy if exists "Admins podem ler proprio registro" on public.admins;
create policy "Admins podem ler proprio registro"
on public.admins for select
to authenticated
using (user_id = auth.uid());

drop policy if exists "Publico pode ler produtos ativos" on public.produtos;
create policy "Publico pode ler produtos ativos"
on public.produtos for select
to anon, authenticated
using (ativo = true);

drop policy if exists "Admins gerenciam produtos" on public.produtos;
create policy "Admins gerenciam produtos"
on public.produtos for all
to authenticated
using (exists (select 1 from public.admins where user_id = auth.uid()))
with check (exists (select 1 from public.admins where user_id = auth.uid()));

insert into storage.buckets (id, name, public)
values ('produtos', 'produtos', true)
on conflict (id) do update set public = true;

drop policy if exists "Publico pode ver fotos dos produtos" on storage.objects;
create policy "Publico pode ver fotos dos produtos"
on storage.objects for select
to public
using (bucket_id = 'produtos');

drop policy if exists "Admins enviam fotos dos produtos" on storage.objects;
create policy "Admins enviam fotos dos produtos"
on storage.objects for insert
to authenticated
with check (
  bucket_id = 'produtos'
  and exists (select 1 from public.admins where user_id = auth.uid())
);

drop policy if exists "Admins atualizam fotos dos produtos" on storage.objects;
create policy "Admins atualizam fotos dos produtos"
on storage.objects for update
to authenticated
using (
  bucket_id = 'produtos'
  and exists (select 1 from public.admins where user_id = auth.uid())
)
with check (
  bucket_id = 'produtos'
  and exists (select 1 from public.admins where user_id = auth.uid())
);

drop policy if exists "Admins excluem fotos dos produtos" on storage.objects;
create policy "Admins excluem fotos dos produtos"
on storage.objects for delete
to authenticated
using (
  bucket_id = 'produtos'
  and exists (select 1 from public.admins where user_id = auth.uid())
);
