-- Gestão de Aulas: cole tudo no SQL Editor do Supabase e clique em Run.
-- Pode ser rodado de novo sem perder dados (usa "if not exists" / "or replace").

-- ============ TABELAS ============
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  nome text not null default '',
  tel text,
  role text not null default 'aluno' check (role in ('aluno','gestor')),
  ativo boolean not null default true,
  mensalidade numeric(10,2) not null default 0,
  experimental_usada boolean not null default false,
  created_at timestamptz not null default now()
);

create table if not exists public.classes (
  id uuid primary key default gen_random_uuid(),
  nome text not null,
  instrutor text,
  quadra text,
  dia smallint not null check (dia between 0 and 6),   -- 0 = domingo (igual ao getDay do JS)
  ini time not null,
  fim time not null,
  cap int not null default 6 check (cap > 0),
  ativa boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists public.bookings (
  id uuid primary key default gen_random_uuid(),
  class_id uuid not null references public.classes(id) on delete cascade,
  aula_date date not null,
  user_id uuid not null references public.profiles(id) on delete cascade,
  status text not null default 'confirmado' check (status in ('confirmado','espera','cancelado')),
  tipo text not null default 'regular' check (tipo in ('regular','experimental')),
  presente boolean,
  created_at timestamptz not null default now(),
  unique (class_id, aula_date, user_id)
);
create index if not exists bookings_aula_idx on public.bookings (class_id, aula_date, status);
create index if not exists bookings_user_idx on public.bookings (user_id, aula_date);

create table if not exists public.payments (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  ref_mes date not null,                       -- sempre o dia 1 do mês
  valor numeric(10,2) not null default 0,
  status text not null default 'pendente' check (status in ('pendente','pago')),
  pago_em timestamptz,
  created_at timestamptz not null default now(),
  unique (user_id, ref_mes)
);

create table if not exists public.avisos (
  id uuid primary key default gen_random_uuid(),
  titulo text not null,
  texto text not null,
  created_at timestamptz not null default now()
);

-- ============ FUNÇÕES AUXILIARES ============
create or replace function public.is_gestor() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from profiles where id = auth.uid() and role = 'gestor');
$$;

-- Data/hora local (Brasília), para "hoje" não virar amanhã depois das 21h.
create or replace function public.agora_local() returns timestamp
language sql stable as $$ select now() at time zone 'America/Sao_Paulo' $$;

-- Cria o perfil automaticamente quando alguém cria conta.
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into profiles (id, nome, tel)
  values (new.id,
          coalesce(nullif(new.raw_user_meta_data->>'nome',''), split_part(new.email,'@',1)),
          nullif(new.raw_user_meta_data->>'tel',''))
  on conflict (id) do nothing;
  return new;
end $$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- Perfis de contas que já existiam antes deste script.
insert into public.profiles (id, nome, tel)
select id, coalesce(nullif(raw_user_meta_data->>'nome',''), split_part(email,'@',1)), nullif(raw_user_meta_data->>'tel','')
from auth.users on conflict (id) do nothing;

-- Aluno não pode mudar o próprio papel, mensalidade etc. (só nome e telefone).
create or replace function public.protege_perfil() returns trigger
language plpgsql set search_path = public as $$
begin
  -- current_user é 'authenticated' só em chamadas diretas do app; dentro das funções do sistema não.
  if current_user in ('authenticated','anon') and not is_gestor() then
    new.role := old.role; new.ativo := old.ativo; new.mensalidade := old.mensalidade;
    new.experimental_usada := old.experimental_usada; new.id := old.id;
  end if;
  return new;
end $$;
drop trigger if exists protege_perfil on public.profiles;
create trigger protege_perfil before update on public.profiles
  for each row execute function public.protege_perfil();

-- ============ REGRAS DE AULA ============
-- Ocupação de cada aula no período (aluno não vê reservas dos outros, então é security definer).
create or replace function public.ocupacao(p_from date, p_to date)
returns table (class_id uuid, aula_date date, confirmados int, espera int)
language sql stable security definer set search_path = public as $$
  select b.class_id, b.aula_date,
         count(*) filter (where b.status = 'confirmado')::int,
         count(*) filter (where b.status = 'espera')::int
  from bookings b
  where b.aula_date between p_from and p_to and b.status <> 'cancelado'
  group by b.class_id, b.aula_date;
$$;

-- Aluno reserva (ou entra na espera). Retorna 'confirmado' ou 'espera'.
create or replace function public.reservar(p_class uuid, p_date date) returns text
language plpgsql security definer set search_path = public as $$
declare
  u uuid := auth.uid();
  p profiles; c classes; ex bookings;
  ocupadas int; v_status text; v_tipo text := 'regular'; em_dia boolean;
begin
  if u is null then raise exception 'Faça login novamente.'; end if;
  select * into p from profiles where id = u;
  if not found then raise exception 'Perfil não encontrado.'; end if;
  if not p.ativo then raise exception 'Sua conta está inativa. Fale com a gestão.'; end if;

  select * into c from classes where id = p_class for update;   -- trava a aula: evita overbooking
  if not found or not c.ativa then raise exception 'Aula indisponível.'; end if;
  if extract(dow from p_date)::int <> c.dia then raise exception 'Essa aula não acontece nesse dia.'; end if;
  if p_date < agora_local()::date or (p_date = agora_local()::date and c.ini <= agora_local()::time) then
    raise exception 'Essa aula já começou ou já passou.';
  end if;
  if p_date > agora_local()::date + 30 then raise exception 'Reservas abrem com até 30 dias de antecedência.'; end if;

  select * into ex from bookings where class_id = p_class and aula_date = p_date and user_id = u;
  if found and ex.status <> 'cancelado' then raise exception 'Você já está nessa aula.'; end if;

  -- Mensalidade: paga no mês da aula ou no mês atual. Senão, usa a aula experimental (1 vez).
  select exists (select 1 from payments where user_id = u and status = 'pago'
                 and ref_mes in (date_trunc('month', p_date)::date, date_trunc('month', agora_local())::date))
    into em_dia;
  if not em_dia then
    if p.experimental_usada then
      raise exception 'Mensalidade pendente: regularize com a gestão para reservar.';
    end if;
    v_tipo := 'experimental';
    update profiles set experimental_usada = true where id = u;
  end if;

  select count(*) into ocupadas from bookings
   where class_id = p_class and aula_date = p_date and status = 'confirmado';
  v_status := case when ocupadas < c.cap then 'confirmado' else 'espera' end;

  insert into bookings (class_id, aula_date, user_id, status, tipo, presente, created_at)
  values (p_class, p_date, u, v_status, v_tipo, null, now())
  on conflict (class_id, aula_date, user_id)
  do update set status = excluded.status, tipo = excluded.tipo, presente = null, created_at = now();

  return v_status;
end $$;

-- Aluno cancela a própria reserva (ou sai da espera).
create or replace function public.cancelar(p_booking uuid) returns void
language plpgsql security definer set search_path = public as $$
declare b bookings;
begin
  select * into b from bookings where id = p_booking and user_id = auth.uid();
  if not found then raise exception 'Reserva não encontrada.'; end if;
  if b.status = 'cancelado' then return; end if;
  if b.aula_date < agora_local()::date then raise exception 'Essa aula já passou.'; end if;
  update bookings set status = 'cancelado' where id = b.id;
end $$;

-- Quando uma vaga confirmada é liberada (por aluno ou gestor), promove o primeiro da espera.
-- Se a reserva cancelada era a experimental, o aluno ganha a experimental de volta.
create or replace function public.promove_espera() returns trigger
language plpgsql security definer set search_path = public as $$
declare cap_ int; ocupadas int; prox uuid;
begin
  if new.status = 'cancelado' and old.status <> 'cancelado' and new.tipo = 'experimental' then
    update profiles set experimental_usada = false where id = new.user_id;
  end if;
  if old.status = 'confirmado' and new.status <> 'confirmado' then
    select cap into cap_ from classes where id = new.class_id for update;
    select count(*) into ocupadas from bookings
     where class_id = new.class_id and aula_date = new.aula_date and status = 'confirmado';
    if ocupadas < cap_ then
      select id into prox from bookings
       where class_id = new.class_id and aula_date = new.aula_date and status = 'espera'
       order by created_at limit 1;
      if prox is not null then update bookings set status = 'confirmado' where id = prox; end if;
    end if;
  end if;
  return null;
end $$;
drop trigger if exists promove_espera on public.bookings;
create trigger promove_espera after update of status on public.bookings
  for each row execute function public.promove_espera();

-- ============ SEGURANÇA (RLS) ============
alter table public.profiles enable row level security;
alter table public.classes  enable row level security;
alter table public.bookings enable row level security;
alter table public.payments enable row level security;
alter table public.avisos   enable row level security;

drop policy if exists perfil_ler on public.profiles;
create policy perfil_ler on public.profiles for select to authenticated using (id = auth.uid() or is_gestor());
drop policy if exists perfil_editar on public.profiles;
create policy perfil_editar on public.profiles for update to authenticated using (id = auth.uid() or is_gestor());

drop policy if exists aulas_ler on public.classes;
create policy aulas_ler on public.classes for select to authenticated using (true);
drop policy if exists aulas_gestor on public.classes;
create policy aulas_gestor on public.classes for all to authenticated using (is_gestor()) with check (is_gestor());

-- Aluno só LÊ as próprias reservas; reserva/cancela pelas funções reservar/cancelar.
drop policy if exists reservas_ler on public.bookings;
create policy reservas_ler on public.bookings for select to authenticated using (user_id = auth.uid() or is_gestor());
drop policy if exists reservas_gestor on public.bookings;
create policy reservas_gestor on public.bookings for all to authenticated using (is_gestor()) with check (is_gestor());

drop policy if exists pag_ler on public.payments;
create policy pag_ler on public.payments for select to authenticated using (user_id = auth.uid() or is_gestor());
drop policy if exists pag_gestor on public.payments;
create policy pag_gestor on public.payments for all to authenticated using (is_gestor()) with check (is_gestor());

drop policy if exists avisos_ler on public.avisos;
create policy avisos_ler on public.avisos for select to authenticated using (true);
drop policy if exists avisos_gestor on public.avisos;
create policy avisos_gestor on public.avisos for all to authenticated using (is_gestor()) with check (is_gestor());

revoke execute on function public.reservar(uuid, date), public.cancelar(uuid), public.ocupacao(date, date) from public, anon;
grant execute on function public.reservar(uuid, date), public.cancelar(uuid), public.ocupacao(date, date) to authenticated;
