-- Gestão de Aulas (Beach Tennis): cole tudo no SQL Editor do Supabase e clique em Run.
-- Pode ser rodado de novo sem perder dados: também atualiza bancos da versão anterior.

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
alter table public.profiles add column if not exists nivel text not null default 'D';
alter table public.profiles add column if not exists email text;
alter table public.profiles add column if not exists trocar_senha boolean not null default false;  -- obriga a criar senha no 1º acesso
alter table public.profiles add column if not exists aceite_versao text;        -- versão dos Termos/Política aceita (LGPD)
alter table public.profiles add column if not exists aceite_em timestamptz;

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
alter table public.classes add column if not exists nivel text not null default 'D';

do $$ begin
  alter table public.profiles add constraint profiles_nivel_chk check (nivel in ('A','B','C','D'));
exception when duplicate_object then null; end $$;
do $$ begin
  alter table public.classes add constraint classes_nivel_chk check (nivel in ('A','B','C','D'));
exception when duplicate_object then null; end $$;

-- Uma linha por aluno por aula (data). Alunos de turma fixa só ganham linha quando
-- desmarcam ou quando o gestor faz a chamada; sem linha, estão confirmados.
create table if not exists public.bookings (
  id uuid primary key default gen_random_uuid(),
  class_id uuid not null references public.classes(id) on delete cascade,
  aula_date date not null,
  user_id uuid not null references public.profiles(id) on delete cascade,
  status text not null default 'confirmado' check (status in ('confirmado','espera','cancelado')),
  tipo text not null default 'regular',
  presente boolean,
  created_at timestamptz not null default now(),
  unique (class_id, aula_date, user_id)
);
alter table public.bookings drop constraint if exists bookings_tipo_check;
alter table public.bookings add constraint bookings_tipo_check
  check (tipo in ('fixo','reposicao','experimental','regular'));
create index if not exists bookings_aula_idx on public.bookings (class_id, aula_date, status);
create index if not exists bookings_user_idx on public.bookings (user_id, aula_date);

-- Turmas fixas de cada aluno.
create table if not exists public.matriculas (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  class_id uuid not null references public.classes(id) on delete cascade,
  desde date not null default ((now() at time zone 'America/Sao_Paulo')::date),
  created_at timestamptz not null default now(),
  unique (user_id, class_id)
);

-- Aulas canceladas pelo gestor numa data (chuva, feriado...).
create table if not exists public.aulas_canceladas (
  class_id uuid not null references public.classes(id) on delete cascade,
  aula_date date not null,
  motivo text,
  created_at timestamptz not null default now(),
  primary key (class_id, aula_date)
);

-- Créditos de reposição.
create table if not exists public.creditos (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  origem text not null check (origem in ('desmarcou','aula_cancelada','gestor')),
  origem_booking uuid references public.bookings(id) on delete set null,   -- a aula desmarcada que gerou o crédito
  usado_booking uuid references public.bookings(id) on delete set null,    -- a reposição em que foi usado
  obs text,
  expira_em date not null,
  created_at timestamptz not null default now()
);
create index if not exists creditos_user_idx on public.creditos (user_id, expira_em);
-- crédito perdido (reposição desmarcada fora do prazo): nunca volta a ficar disponível
alter table public.creditos add column if not exists perdido_em timestamptz;

-- Configurações do gestor (uma linha só).
create table if not exists public.ajustes (
  id int primary key default 1 check (id = 1),
  prazo_horas numeric(4,1) not null default 2 check (prazo_horas >= 0),
  credito_dias int not null default 30 check (credito_dias > 0)
);
insert into public.ajustes (id) values (1) on conflict do nothing;

-- Avaliação: golpes e táticas.
create table if not exists public.habilidades (
  id uuid primary key default gen_random_uuid(),
  nome text not null,
  categoria text not null check (categoria in ('Golpes','Táticas')),
  ordem int not null default 0,
  ativa boolean not null default true
);
insert into public.habilidades (nome, categoria, ordem)
select v.nome, v.cat, v.ordem from (values
  ('Saque','Golpes',1),('Recepção de saque','Golpes',2),('Forehand','Golpes',3),('Backhand','Golpes',4),
  ('Voleio','Golpes',5),('Smash','Golpes',6),('Lob','Golpes',7),('Curtinha (drop shot)','Golpes',8),('Bate-pronto','Golpes',9),
  ('Posicionamento em quadra','Táticas',1),('Movimentação e deslocamento','Táticas',2),('Comunicação com a dupla','Táticas',3),
  ('Subida à rede','Táticas',4),('Leitura de jogo','Táticas',5),('Variação de jogadas','Táticas',6),('Consistência (poucos erros)','Táticas',7)
) v(nome, cat, ordem)
where not exists (select 1 from public.habilidades);

create table if not exists public.avaliacoes (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  data date not null default ((now() at time zone 'America/Sao_Paulo')::date),
  comentario text,
  created_at timestamptz not null default now()
);
create table if not exists public.avaliacao_itens (
  avaliacao_id uuid not null references public.avaliacoes(id) on delete cascade,
  habilidade_id uuid not null references public.habilidades(id) on delete cascade,
  nota smallint not null check (nota between 1 and 5),
  comentario text,
  foco boolean not null default false,
  primary key (avaliacao_id, habilidade_id)
);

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

-- Registros financeiros ficam (anônimos) quando a conta do aluno é excluída: obrigação fiscal.
alter table public.payments alter column user_id drop not null;
alter table public.payments drop constraint if exists payments_user_id_fkey;
alter table public.payments add constraint payments_user_id_fkey foreign key (user_id) references public.profiles(id) on delete set null;

-- Pedidos dos titulares (LGPD art. 18), com registro de quando foram atendidos.
create table if not exists public.solicitacoes (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references public.profiles(id) on delete set null,
  nome text,
  tipo text not null default 'exclusao' check (tipo in ('exclusao')),
  status text not null default 'aberta' check (status in ('aberta','concluida')),
  created_at timestamptz not null default now(),
  concluida_em timestamptz
);

create table if not exists public.avisos (
  id uuid primary key default gen_random_uuid(),
  titulo text not null,
  texto text not null,
  created_at timestamptz not null default now()
);
-- Aviso pode ser para todos (class_id nulo) ou só para quem está numa aula (turma + dia).
alter table public.avisos add column if not exists class_id uuid references public.classes(id) on delete cascade;
alter table public.avisos add column if not exists aula_date date;
alter table public.avisos drop constraint if exists avisos_turma_ck;
alter table public.avisos add constraint avisos_turma_ck check ((class_id is null) = (aula_date is null));
-- Quem recebeu um aviso de turma (preenchido automaticamente ao publicar).
create table if not exists public.aviso_destinos (
  aviso_id uuid not null references public.avisos(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  primary key (aviso_id, user_id)
);

-- ============ FUNÇÕES AUXILIARES ============
create or replace function public.is_gestor() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from profiles where id = auth.uid() and role = 'gestor');
$$;

-- Data/hora local (Brasília), para "hoje" não virar amanhã depois das 21h.
create or replace function public.agora_local() returns timestamp
language sql stable set search_path = '' as $$ select now() at time zone 'America/Sao_Paulo' $$;

-- A pode entrar em A, B, C, D; B em B, C, D; C em C, D; D só em D.
create or replace function public.nivel_ok(aluno text, turma text) returns boolean
language sql immutable set search_path = '' as $$ select position(turma in 'DCBA') <= position(aluno in 'DCBA') $$;

-- Perfil criado automaticamente quando alguém cria conta.
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into profiles (id, nome, tel, email, aceite_versao, aceite_em)
  values (new.id,
          coalesce(nullif(new.raw_user_meta_data->>'nome',''), split_part(new.email,'@',1)),
          nullif(new.raw_user_meta_data->>'tel',''), lower(new.email),
          nullif(new.raw_user_meta_data->>'aceite_versao',''),
          case when nullif(new.raw_user_meta_data->>'aceite_versao','') is not null then now() end)
  on conflict (id) do nothing;
  return new;
end $$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

insert into public.profiles (id, nome, tel)
select id, coalesce(nullif(raw_user_meta_data->>'nome',''), split_part(email,'@',1)), nullif(raw_user_meta_data->>'tel','')
from auth.users on conflict (id) do nothing;
update public.profiles p set email = lower(u.email) from auth.users u where u.id = p.id and p.email is distinct from lower(u.email);

-- Aluno não pode mudar o próprio papel, nível, mensalidade etc.
-- (sem "security definer" de propósito: current_user precisa ser quem chamou.)
create or replace function public.protege_perfil() returns trigger
language plpgsql set search_path = public as $$
begin
  if current_user in ('authenticated','anon') and not is_gestor() then
    new.role := old.role; new.ativo := old.ativo; new.mensalidade := old.mensalidade;
    new.experimental_usada := old.experimental_usada; new.nivel := old.nivel; new.id := old.id;
    new.email := old.email; new.trocar_senha := old.trocar_senha;
    new.aceite_versao := old.aceite_versao; new.aceite_em := old.aceite_em;
  end if;
  return new;
end $$;
drop trigger if exists protege_perfil on public.profiles;
create trigger protege_perfil before update on public.profiles
  for each row execute function public.protege_perfil();

-- ============ QUEM ESTÁ EM CADA AULA ============
-- Lista de uma aula numa data: alunos da turma fixa + reposições, experimentais e avulsos.
create or replace function public.lista(p_class uuid, p_date date)
returns table (user_id uuid, status text, tipo text, presente boolean, booking_id uuid, criado timestamptz)
language sql stable security definer set search_path = public as $$
  select m.user_id, coalesce(b.status,'confirmado'), coalesce(b.tipo,'fixo'), b.presente, b.id, coalesce(b.created_at, m.created_at)
  from matriculas m
  join profiles p on p.id = m.user_id and p.ativo
  left join bookings b on b.class_id = m.class_id and b.aula_date = p_date and b.user_id = m.user_id
  where m.class_id = p_class and m.desde <= p_date
  union all
  select b.user_id, b.status, b.tipo, b.presente, b.id, b.created_at
  from bookings b
  where b.class_id = p_class and b.aula_date = p_date
    and not exists (select 1 from matriculas m join profiles p on p.id = m.user_id and p.ativo
                    where m.class_id = b.class_id and m.user_id = b.user_id and m.desde <= p_date);
$$;

drop function if exists public.ocupacao(date, date);   -- formato mudou desde a 1ª versão
create or replace function public.ocupacao(p_from date, p_to date)
returns table (class_id uuid, aula_date date, confirmados int, espera int, cancelada boolean, motivo text)
language sql stable security definer set search_path = public as $$
  select c.id, d::date,
         (select count(*) from lista(c.id, d::date) l where l.status = 'confirmado')::int,
         (select count(*) from lista(c.id, d::date) l where l.status = 'espera')::int,
         ac.class_id is not null, ac.motivo
  from classes c
  cross join generate_series(p_from::timestamp, p_to::timestamp, interval '1 day') d
  left join aulas_canceladas ac on ac.class_id = c.id and ac.aula_date = d::date
  where c.ativa and extract(dow from d)::int = c.dia and p_to - p_from <= 62;
$$;

-- Aulas do aluno logado (turma fixa + reposições etc.), para a agenda e o histórico.
create or replace function public.minhas_aulas(p_from date, p_to date)
returns table (class_id uuid, aula_date date, status text, tipo text, presente boolean, cancelada boolean)
language sql stable security definer set search_path = public as $$
  select c.id, d::date, l.status, l.tipo, l.presente,
         exists (select 1 from aulas_canceladas ac where ac.class_id = c.id and ac.aula_date = d::date)
  from classes c
  cross join generate_series(p_from::timestamp, p_to::timestamp, interval '1 day') d
  cross join lateral lista(c.id, d::date) l
  where extract(dow from d)::int = c.dia and l.user_id = auth.uid()
    and (c.ativa or d::date < agora_local()::date) and p_to - p_from <= 400;
$$;

-- Chamada de uma aula (só gestor).
create or replace function public.chamada(p_class uuid, p_date date)
returns table (user_id uuid, nome text, nivel text, status text, tipo text, presente boolean, booking_id uuid, criado timestamptz)
language sql stable security definer set search_path = public as $$
  select l.user_id, p.nome, p.nivel, l.status, l.tipo, l.presente, l.booking_id, l.criado
  from lista(p_class, p_date) l join profiles p on p.id = l.user_id
  where is_gestor()
  order by l.criado;
$$;

-- ============ CRÉDITOS ============
-- Crédito disponível: não venceu e não está em uso (uma espera que nunca virou vaga devolve o crédito).
create or replace function public.credito_livre(c public.creditos) returns boolean
language sql stable security definer set search_path = public as $$
  select c.perdido_em is null and c.expira_em >= agora_local()::date and (c.usado_booking is null or exists (
    select 1 from bookings b where b.id = c.usado_booking and b.status = 'espera' and b.aula_date < agora_local()::date));
$$;

create or replace function public.creditos_v()
returns table (id uuid, user_id uuid, origem text, obs text, expira_em date, created_at timestamptz, disponivel boolean)
language sql stable security definer set search_path = public as $$
  select c.id, c.user_id, c.origem, c.obs, c.expira_em, c.created_at, credito_livre(c)
  from creditos c
  where (c.user_id = auth.uid() or is_gestor()) and c.expira_em >= agora_local()::date - 60
  order by c.expira_em;
$$;

create or replace function public.dar_credito(p_user uuid, p_obs text default null) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not is_gestor() then raise exception 'Sem permissão.'; end if;
  insert into creditos (user_id, origem, obs, expira_em)
  values (p_user, 'gestor', nullif(p_obs,''), agora_local()::date + (select credito_dias from ajustes where id = 1));
end $$;

-- ============ LISTA DE ESPERA ============
create or replace function public.promove(p_class uuid, p_date date) returns void
language plpgsql security definer set search_path = public as $$
declare c classes; prox uuid; ocup int;
begin
  select * into c from classes where id = p_class;
  if not found or agora_local() >= p_date + c.ini
     or exists (select 1 from aulas_canceladas a where a.class_id = p_class and a.aula_date = p_date) then
    return;
  end if;
  loop
    select count(*) into ocup from lista(p_class, p_date) l where l.status = 'confirmado';
    exit when ocup >= c.cap;
    select b.id into prox from bookings b
     where b.class_id = p_class and b.aula_date = p_date and b.status = 'espera'
     order by b.created_at limit 1;
    exit when prox is null;
    update bookings set status = 'confirmado' where id = prox;
  end loop;
end $$;

create or replace function public.trg_promove() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  perform promove(new.class_id, new.aula_date);
  return null;
end $$;

drop trigger if exists promove_espera on public.bookings;
drop function if exists public.promove_espera();
drop trigger if exists vaga_liberada on public.bookings;
create trigger vaga_liberada after insert or update of status on public.bookings
  for each row when (new.status = 'cancelado') execute function public.trg_promove();

-- ============ AÇÕES DO ALUNO ============
-- Marcar aula: remarcar a própria turma, aula experimental (quem não tem turma) ou reposição com crédito.
-- Retorna 'confirmado' ou 'espera'.
create or replace function public.reservar(p_class uuid, p_date date) returns text
language plpgsql security definer set search_path = public as $$
declare
  u uuid := auth.uid(); p profiles; c classes; cur record; tem boolean; gen creditos; tem_gen boolean;
  cr creditos; ocup int; v_status text; v_tipo text; bid uuid; hoje date := agora_local()::date;
begin
  if u is null then raise exception 'Faça login novamente.'; end if;
  select * into p from profiles where id = u;
  if not found then raise exception 'Perfil não encontrado.'; end if;
  if not p.ativo then raise exception 'Sua conta está inativa. Fale com a gestão.'; end if;

  select * into c from classes where id = p_class for update;   -- trava a aula: evita overbooking
  if not found or not c.ativa then raise exception 'Aula indisponível.'; end if;
  if extract(dow from p_date)::int <> c.dia then raise exception 'Essa aula não acontece nesse dia.'; end if;
  if agora_local() >= p_date + c.ini then raise exception 'Essa aula já começou ou já passou.'; end if;
  if p_date > hoje + 30 then raise exception 'Só dá para marcar com até 30 dias de antecedência.'; end if;
  if exists (select 1 from aulas_canceladas a where a.class_id = p_class and a.aula_date = p_date) then
    raise exception 'Essa aula foi cancelada.';
  end if;

  select l.* into cur from lista(p_class, p_date) l where l.user_id = u;
  tem := found;
  if tem and cur.status <> 'cancelado' then raise exception 'Você já está nessa aula.'; end if;
  select count(*) into ocup from lista(p_class, p_date) l where l.status = 'confirmado';

  -- Voltar para a própria turma depois de desmarcar: o crédito gerado (se ainda não usado) é desfeito.
  if tem and cur.tipo = 'fixo' then
    select * into gen from creditos where origem_booking = cur.booking_id;
    tem_gen := found;
    if not tem_gen or gen.usado_booking is null then
      if ocup >= c.cap then raise exception 'Sua vaga já foi ocupada por outro aluno. Use o crédito em outra aula.'; end if;
      if tem_gen then delete from creditos where id = gen.id; end if;
      update bookings set status = 'confirmado' where id = cur.booking_id;
      return 'confirmado';
    end if;
  end if;

  if not nivel_ok(p.nivel, c.nivel) then
    raise exception 'Essa turma é nível %, e o seu nível é %.', c.nivel, p.nivel;
  end if;
  v_status := case when ocup < c.cap then 'confirmado' else 'espera' end;

  if not p.experimental_usada and not exists (select 1 from matriculas m where m.user_id = u) then
    v_tipo := 'experimental';
    update profiles set experimental_usada = true where id = u;
  else
    v_tipo := 'reposicao';
    select * into cr from creditos x
     where x.user_id = u and credito_livre(x) and x.expira_em >= p_date
     order by x.expira_em limit 1 for update;
    if not found then
      raise exception 'Você não tem crédito de reposição válido para essa data.';
    end if;
  end if;

  insert into bookings (class_id, aula_date, user_id, status, tipo, presente, created_at)
  values (p_class, p_date, u, v_status, v_tipo, null, now())
  on conflict (class_id, aula_date, user_id)
  do update set status = excluded.status, tipo = excluded.tipo, presente = null, created_at = now()
  returning id into bid;
  if v_tipo = 'reposicao' then update creditos set usado_booking = bid where id = cr.id; end if;
  return v_status;
end $$;

-- Desmarcar (aluno, ou gestor em nome do aluno com p_user).
-- Até X horas antes (ajustes.prazo_horas): turma fixa gera crédito; reposição devolve o crédito.
-- Depois do prazo: libera a vaga, sem crédito.
-- Retorna: credito | credito_devolvido | experimental_devolvida | saiu_espera | sem_credito
create or replace function public.desmarcar(p_class uuid, p_date date, p_user uuid default null) returns text
language plpgsql security definer set search_path = public as $$
declare
  u uuid := coalesce(p_user, auth.uid()); g boolean := is_gestor(); c classes; cur record; aj ajustes;
  bid uuid; no_prazo boolean; inicio timestamp;
begin
  if u is null then raise exception 'Faça login novamente.'; end if;
  if u <> auth.uid() and not g then raise exception 'Sem permissão.'; end if;
  select * into c from classes where id = p_class for update;
  if not found then raise exception 'Aula não encontrada.'; end if;
  -- mesmas regras de data da marcação: só aulas reais da turma (evita gerar créditos com datas inventadas)
  if not c.ativa then raise exception 'Aula indisponível.'; end if;
  if extract(dow from p_date)::int <> c.dia then raise exception 'Essa aula não acontece nesse dia.'; end if;
  if exists (select 1 from aulas_canceladas a where a.class_id = p_class and a.aula_date = p_date) then
    raise exception 'Essa aula foi cancelada pela escola.';
  end if;
  if not g and p_date > agora_local()::date + 30 then
    raise exception 'Só dá para desmarcar aulas dos próximos 30 dias.';
  end if;
  select l.* into cur from lista(p_class, p_date) l where l.user_id = u;
  if not found or cur.status = 'cancelado' then raise exception 'Você não está nessa aula.'; end if;
  inicio := p_date + c.ini;
  if agora_local() >= inicio and not g then raise exception 'A aula já começou.'; end if;
  select * into aj from ajustes where id = 1;
  no_prazo := agora_local() <= inicio - make_interval(mins => (aj.prazo_horas * 60)::int);

  if cur.booking_id is null then
    insert into bookings (class_id, aula_date, user_id, status, tipo)
    values (p_class, p_date, u, 'cancelado', 'fixo') returning id into bid;
  else
    bid := cur.booking_id;
    update bookings set status = 'cancelado' where id = bid;
  end if;

  if cur.status = 'espera' then            -- nunca teve vaga: devolve tudo
    update creditos set usado_booking = null where usado_booking = bid;
    if cur.tipo = 'experimental' then update profiles set experimental_usada = false where id = u; end if;
    return 'saiu_espera';
  end if;
  if not no_prazo then
    -- fora do prazo a reposição perde o crédito de vez (mesmo que a aula seja marcada e desmarcada de novo)
    if cur.tipo = 'reposicao' then update creditos set perdido_em = now() where usado_booking = bid and perdido_em is null; end if;
    return 'sem_credito';
  end if;
  if cur.tipo = 'reposicao' then
    update creditos set usado_booking = null where usado_booking = bid;
    return 'credito_devolvido';
  elsif cur.tipo = 'experimental' then
    update profiles set experimental_usada = false where id = u;
    return 'experimental_devolvida';
  else
    insert into creditos (user_id, origem, origem_booking, expira_em)
    values (u, 'desmarcou', bid, agora_local()::date + aj.credito_dias);
    return 'credito';
  end if;
end $$;

-- ============ AÇÕES DO GESTOR ============
-- Cancela a aula inteira numa data: turma fixa e avulsos ganham crédito; reposições e experimentais são devolvidas.
create or replace function public.cancelar_aula(p_class uuid, p_date date, p_motivo text default null) returns int
language plpgsql security definer set search_path = public as $$
declare r record; n int := 0; aj ajustes; bid uuid;
begin
  if not is_gestor() then raise exception 'Sem permissão.'; end if;
  insert into aulas_canceladas (class_id, aula_date, motivo) values (p_class, p_date, nullif(p_motivo,''))
  on conflict do nothing;
  if not found then raise exception 'Essa aula já estava cancelada.'; end if;
  select * into aj from ajustes where id = 1;
  for r in select * from lista(p_class, p_date) l where l.status <> 'cancelado' loop
    if r.booking_id is null then
      insert into bookings (class_id, aula_date, user_id, status, tipo)
      values (p_class, p_date, r.user_id, 'cancelado', 'fixo') returning id into bid;
    else
      bid := r.booking_id;
      update bookings set status = 'cancelado' where id = bid;
    end if;
    if r.tipo = 'reposicao' then
      update creditos set usado_booking = null where usado_booking = bid;
    elsif r.tipo = 'experimental' then
      update profiles set experimental_usada = false where id = r.user_id;
    elsif r.status = 'confirmado' then
      insert into creditos (user_id, origem, origem_booking, expira_em, obs)
      values (r.user_id, 'aula_cancelada', bid, agora_local()::date + aj.credito_dias, nullif(p_motivo,''));
      n := n + 1;
    end if;
  end loop;
  return n;
end $$;

create or replace function public.marcar_presenca(p_class uuid, p_date date, p_user uuid, p_presente boolean) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not is_gestor() then raise exception 'Sem permissão.'; end if;
  insert into bookings (class_id, aula_date, user_id, status, tipo, presente)
  values (p_class, p_date, p_user, 'confirmado', 'fixo', p_presente)
  on conflict (class_id, aula_date, user_id) do update set presente = excluded.presente;
end $$;

-- p_itens: [{"h": habilidade_id, "n": nota 1-5, "c": "comentário", "f": true/false}]
drop function if exists public.salvar_avaliacao(uuid, text, jsonb);   -- ganhou a data da aula
create or replace function public.salvar_avaliacao(p_user uuid, p_comentario text, p_itens jsonb, p_data date default null) returns uuid
language plpgsql security definer set search_path = public as $$
declare aid uuid;
begin
  if not is_gestor() then raise exception 'Sem permissão.'; end if;
  if not exists (select 1 from jsonb_array_elements(p_itens) i where nullif(i->>'n','') is not null) then
    raise exception 'Dê nota a pelo menos um item.';
  end if;
  if p_data > agora_local()::date then raise exception 'Não dá para avaliar uma aula que ainda não aconteceu.'; end if;
  insert into avaliacoes (user_id, comentario, data)
  values (p_user, nullif(p_comentario,''), coalesce(p_data, agora_local()::date)) returning id into aid;
  insert into avaliacao_itens (avaliacao_id, habilidade_id, nota, comentario, foco)
  select aid, (i->>'h')::uuid, (i->>'n')::smallint, nullif(i->>'c',''), coalesce((i->>'f')::boolean, false)
  from jsonb_array_elements(p_itens) i where nullif(i->>'n','') is not null;
  return aid;
end $$;

drop function if exists public.cancelar(uuid);   -- substituída por desmarcar

-- ============ CONTAS CRIADAS PELO GESTOR ============
-- Cria o login do aluno com a senha inicial 123456. No 1º acesso o app obriga a trocar.
create or replace function public.criar_aluno(p_nome text, p_email text, p_tel text default null, p_nivel text default 'D')
returns uuid language plpgsql security definer set search_path = public, extensions as $$
declare uid uuid := gen_random_uuid(); em text := lower(trim(p_email));
begin
  if not is_gestor() then raise exception 'Sem permissão.'; end if;
  if coalesce(trim(p_nome),'') = '' then raise exception 'Informe o nome do aluno.'; end if;
  if em is null or em !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then raise exception 'E-mail inválido.'; end if;
  if exists (select 1 from auth.users where lower(email) = em) then raise exception 'Já existe uma conta com esse e-mail.'; end if;
  insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
    raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
    confirmation_token, recovery_token, email_change_token_new, email_change)
  values ('00000000-0000-0000-0000-000000000000', uid, 'authenticated', 'authenticated', em,
    crypt('123456', gen_salt('bf')), now(),
    '{"provider":"email","providers":["email"]}',
    jsonb_build_object('nome', trim(p_nome), 'tel', nullif(trim(p_tel),''), 'email_verified', true),
    now(), now(), '', '', '', '');
  insert into auth.identities (id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at)
  values (gen_random_uuid(), uid, uid::text,
    jsonb_build_object('sub', uid::text, 'email', em, 'email_verified', true, 'phone_verified', false),
    'email', now(), now(), now());
  update profiles set nivel = coalesce(nullif(p_nivel,''),'D'), trocar_senha = true where id = uid;   -- o perfil nasce pelo gatilho
  return uid;
end $$;

-- Volta a senha do aluno para 123456 (esqueceu a senha).
create or replace function public.resetar_senha(p_user uuid) returns void
language plpgsql security definer set search_path = public, extensions as $$
begin
  if not is_gestor() then raise exception 'Sem permissão.'; end if;
  if not exists (select 1 from profiles where id = p_user and role = 'aluno') then raise exception 'Só dá para redefinir a senha de alunos.'; end if;
  update auth.users set encrypted_password = crypt('123456', gen_salt('bf')), updated_at = now() where id = p_user;
  update profiles set trocar_senha = true where id = p_user;
end $$;

-- O aluno confirma que criou a própria senha (não pode continuar 123456).
create or replace function public.senha_trocada() returns void
language plpgsql security definer set search_path = public, extensions as $$
begin
  if exists (select 1 from auth.users where id = auth.uid() and encrypted_password = crypt('123456', encrypted_password)) then
    raise exception 'Escolha uma senha diferente de 123456.';
  end if;
  update profiles set trocar_senha = false where id = auth.uid();
end $$;

-- ============ PRIVACIDADE (LGPD) ============
-- Registra que o usuário aceitou a versão atual dos Termos de Uso e da Política de Privacidade.
create or replace function public.aceitar_termos(p_versao text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Faça login novamente.'; end if;
  update profiles set aceite_versao = p_versao, aceite_em = now() where id = auth.uid();
end $$;

-- O aluno pede a exclusão da conta e dos dados.
create or replace function public.pedir_exclusao() returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Faça login novamente.'; end if;
  if exists (select 1 from solicitacoes where user_id = auth.uid() and status = 'aberta') then
    raise exception 'Você já tem um pedido de exclusão em andamento.';
  end if;
  insert into solicitacoes (user_id, nome) select id, nome from profiles where id = auth.uid();
end $$;

-- Exclusão definitiva: apaga login, perfil, turmas, reservas, presença, créditos e avaliações.
-- Pagamentos ficam sem identificação (obrigação fiscal). O pedido fica registrado como concluído.
create or replace function public.excluir_aluno(p_user uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not is_gestor() then raise exception 'Sem permissão.'; end if;
  if not exists (select 1 from profiles where id = p_user and role = 'aluno') then
    raise exception 'Só dá para excluir contas de alunos.';
  end if;
  update solicitacoes set status = 'concluida', concluida_em = now() where user_id = p_user and status = 'aberta';
  update solicitacoes set nome = 'Ex-aluno' where user_id = p_user;
  delete from auth.users where id = p_user;   -- em cascata: perfil e todos os dados ligados a ele
end $$;

-- ============ SEGURANÇA (RLS) ============
alter table public.profiles         enable row level security;
alter table public.classes          enable row level security;
alter table public.bookings         enable row level security;
alter table public.payments         enable row level security;
alter table public.avisos           enable row level security;
alter table public.matriculas       enable row level security;
alter table public.aulas_canceladas enable row level security;
alter table public.creditos         enable row level security;
alter table public.ajustes          enable row level security;
alter table public.habilidades      enable row level security;
alter table public.avaliacoes       enable row level security;
alter table public.avaliacao_itens  enable row level security;
alter table public.solicitacoes     enable row level security;

drop policy if exists perfil_ler on public.profiles;
create policy perfil_ler on public.profiles for select to authenticated using (id = auth.uid() or is_gestor());
drop policy if exists perfil_editar on public.profiles;
create policy perfil_editar on public.profiles for update to authenticated using (id = auth.uid() or is_gestor());

-- Tabelas que todos leem e só o gestor altera.
do $$ declare t text; begin
  foreach t in array array['classes','aulas_canceladas','ajustes','habilidades'] loop
    execute format('drop policy if exists %1$s_ler on public.%1$s', t);
    execute format('create policy %1$s_ler on public.%1$s for select to authenticated using (true)', t);
    execute format('drop policy if exists %1$s_gestor on public.%1$s', t);
    execute format('create policy %1$s_gestor on public.%1$s for all to authenticated using (is_gestor()) with check (is_gestor())', t);
  end loop;
end $$;

-- Avisos: os gerais todos leem; os de turma só quem estava na aula.
drop policy if exists avisos_ler on public.avisos;
create policy avisos_ler on public.avisos for select to authenticated using (
  class_id is null or is_gestor()
  or exists (select 1 from aviso_destinos d where d.aviso_id = avisos.id and d.user_id = auth.uid()));
drop policy if exists avisos_gestor on public.avisos;
create policy avisos_gestor on public.avisos for all to authenticated using (is_gestor()) with check (is_gestor());
alter table public.aviso_destinos enable row level security;
drop policy if exists aviso_destinos_ler on public.aviso_destinos;
create policy aviso_destinos_ler on public.aviso_destinos for select to authenticated using (user_id = auth.uid() or is_gestor());

-- Tabelas em que o aluno só lê o que é dele e só o gestor altera.
do $$ declare t text; begin
  foreach t in array array['bookings','payments','matriculas','creditos','avaliacoes','solicitacoes'] loop
    execute format('drop policy if exists %1$s_ler on public.%1$s', t);
    execute format('create policy %1$s_ler on public.%1$s for select to authenticated using (user_id = auth.uid() or is_gestor())', t);
    execute format('drop policy if exists %1$s_gestor on public.%1$s', t);
    execute format('create policy %1$s_gestor on public.%1$s for all to authenticated using (is_gestor()) with check (is_gestor())', t);
  end loop;
end $$;
-- nomes antigos da versão anterior
drop policy if exists aulas_ler on public.classes;       drop policy if exists aulas_gestor on public.classes;
drop policy if exists reservas_ler on public.bookings;   drop policy if exists reservas_gestor on public.bookings;
drop policy if exists pag_ler on public.payments;        drop policy if exists pag_gestor on public.payments;

drop policy if exists avaliacao_itens_ler on public.avaliacao_itens;
create policy avaliacao_itens_ler on public.avaliacao_itens for select to authenticated
  using (is_gestor() or exists (select 1 from avaliacoes a where a.id = avaliacao_id and a.user_id = auth.uid()));
drop policy if exists avaliacao_itens_gestor on public.avaliacao_itens;
create policy avaliacao_itens_gestor on public.avaliacao_itens for all to authenticated using (is_gestor()) with check (is_gestor());

-- Funções: ninguém deslogado chama nada; as internas nem o app chama.
revoke execute on all functions in schema public from public, anon;
grant execute on function public.is_gestor(), public.agora_local(), public.nivel_ok(text, text),
  public.ocupacao(date, date), public.minhas_aulas(date, date), public.chamada(uuid, date),
  public.creditos_v(), public.dar_credito(uuid, text), public.reservar(uuid, date),
  public.desmarcar(uuid, date, uuid), public.cancelar_aula(uuid, date, text),
  public.marcar_presenca(uuid, date, uuid, boolean), public.salvar_avaliacao(uuid, text, jsonb, date),
  public.criar_aluno(text, text, text, text), public.resetar_senha(uuid), public.senha_trocada(),
  public.aceitar_termos(text), public.pedir_exclusao(), public.excluir_aluno(uuid)
  to authenticated;
revoke execute on function public.lista(uuid, date), public.promove(uuid, date), public.credito_livre(public.creditos),
  public.handle_new_user(), public.trg_promove(), public.protege_perfil()
  from authenticated;

-- =====================================================================
-- TORNEIOS (Rei/Rainha da praia, Super 8 e grupos + mata-mata) e RANKING
-- =====================================================================
create table if not exists public.torneios (
  id uuid primary key default gen_random_uuid(),
  nome text not null,
  data date not null,
  local text,
  categoria text not null default 'Livre' check (categoria in ('A','B','C','D','Livre')),
  formato text not null check (formato in ('rei','super8','grupos')),
  duplas text not null default 'aluno' check (duplas in ('aluno','sorteio')),   -- só vale para 'grupos'
  ranking boolean not null default true,
  vagas int check (vagas > 0),                 -- jogadores (rei/super8: sempre 8) ou duplas (grupos)
  inscricoes_ate date,
  taxa numeric(10,2) not null default 0,
  regras text,
  status text not null default 'inscricoes' check (status in ('inscricoes','andamento','encerrado')),
  created_at timestamptz not null default now()
);
-- Uma linha por jogador (rei/super8) ou por dupla (grupos). j2 vazio = dupla ainda sem parceiro.
create table if not exists public.torneio_inscricoes (
  id uuid primary key default gen_random_uuid(),
  torneio_id uuid not null references public.torneios(id) on delete cascade,
  j1 uuid not null references public.profiles(id) on delete cascade,
  j2 uuid references public.profiles(id) on delete set null,
  grupo int,
  colocacao int,
  pontos int not null default 0,
  created_at timestamptz not null default now(),
  check (j2 is null or j2 <> j1)
);
create index if not exists torneio_inscricoes_t on public.torneio_inscricoes (torneio_id);
create table if not exists public.torneio_jogos (
  id uuid primary key default gen_random_uuid(),
  torneio_id uuid not null references public.torneios(id) on delete cascade,
  fase text not null,                          -- 'grupo' ou 'mata'
  grupo int,
  rodada int not null default 1,               -- no mata-mata: 1 = 1ª fase ... última = final
  ordem int not null default 0,
  a1 uuid references public.profiles(id) on delete set null,   -- rei/super8: jogadores de cada lado
  a2 uuid references public.profiles(id) on delete set null,
  b1 uuid references public.profiles(id) on delete set null,
  b2 uuid references public.profiles(id) on delete set null,
  insc_a uuid references public.torneio_inscricoes(id) on delete set null,   -- grupos: duplas de cada lado
  insc_b uuid references public.torneio_inscricoes(id) on delete set null,
  placar_a int check (placar_a between 0 and 99),
  placar_b int check (placar_b between 0 and 99),
  created_at timestamptz not null default now()
);
create index if not exists torneio_jogos_t on public.torneio_jogos (torneio_id);

alter table public.torneios           enable row level security;
alter table public.torneio_inscricoes enable row level security;
alter table public.torneio_jogos      enable row level security;
do $$ declare t text; begin
  foreach t in array array['torneios','torneio_jogos'] loop
    execute format('drop policy if exists %1$s_ler on public.%1$s', t);
    execute format('create policy %1$s_ler on public.%1$s for select to authenticated using (true)', t);
    execute format('drop policy if exists %1$s_gestor on public.%1$s', t);
    execute format('create policy %1$s_gestor on public.%1$s for all to authenticated using (is_gestor()) with check (is_gestor())', t);
  end loop;
end $$;
drop policy if exists torneio_inscricoes_ler on public.torneio_inscricoes;
create policy torneio_inscricoes_ler on public.torneio_inscricoes for select to authenticated using (j1 = auth.uid() or j2 = auth.uid() or is_gestor());
drop policy if exists torneio_inscricoes_gestor on public.torneio_inscricoes;
create policy torneio_inscricoes_gestor on public.torneio_inscricoes for all to authenticated using (is_gestor()) with check (is_gestor());

-- Quem pode jogar uma categoria: o próprio nível ou acima dele (jogar "para cima"). Livre: todos.
create or replace function public.pode_torneio(p_nivel text, p_categoria text) returns boolean
language sql immutable set search_path = '' as $$
  select p_categoria = 'Livre' or position(p_categoria in 'DCBA') >= position(p_nivel in 'DCBA');
$$;

-- Dados de um torneio com os nomes dos jogadores (o aluno não lê o perfil dos colegas direto).
create or replace function public.torneio_dados(p_torneio uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'inscricoes', coalesce((select jsonb_agg(jsonb_build_object('id',i.id,'j1',i.j1,'j1_nome',p1.nome,'j1_nivel',p1.nivel,
        'j2',i.j2,'j2_nome',p2.nome,'j2_nivel',p2.nivel,'grupo',i.grupo,'colocacao',i.colocacao,'pontos',i.pontos) order by i.created_at)
      from torneio_inscricoes i join profiles p1 on p1.id = i.j1 left join profiles p2 on p2.id = i.j2
      where i.torneio_id = p_torneio), '[]'::jsonb),
    'jogos', coalesce((select jsonb_agg(to_jsonb(j) order by j.fase desc, j.grupo, j.rodada, j.ordem)
      from torneio_jogos j where j.torneio_id = p_torneio), '[]'::jsonb))
  where auth.uid() is not null;
$$;

-- Colegas que podem ser parceiros (ativos, da categoria e ainda não inscritos).
create or replace function public.parceiros_possiveis(p_torneio uuid) returns table (id uuid, nome text, nivel text)
language sql stable security definer set search_path = public as $$
  select p.id, p.nome, p.nivel from profiles p, torneios t
  where t.id = p_torneio and p.role = 'aluno' and p.ativo and p.id <> auth.uid()
    and pode_torneio(p.nivel, t.categoria)
    and not exists (select 1 from torneio_inscricoes i where i.torneio_id = t.id and (i.j1 = p.id or i.j2 = p.id))
  order by p.nome;
$$;

create or replace function public.inscrever_torneio(p_torneio uuid, p_parceiro uuid default null) returns text
language plpgsql security definer set search_path = public as $$
declare t torneios; eu profiles; par profiles; n int;
begin
  select * into t from torneios where id = p_torneio for update;
  if not found then raise exception 'Torneio não encontrado.'; end if;
  if t.status <> 'inscricoes' then raise exception 'As inscrições deste torneio estão encerradas.'; end if;
  if t.inscricoes_ate is not null and agora_local()::date > t.inscricoes_ate then raise exception 'O prazo de inscrição terminou.'; end if;
  select * into eu from profiles where id = auth.uid();
  if eu.role <> 'aluno' or not eu.ativo then raise exception 'Só alunos ativos podem se inscrever.'; end if;
  if not pode_torneio(eu.nivel, t.categoria) then raise exception 'Este torneio é da categoria % e seu nível é %. Você pode jogar a sua categoria ou as acima dela.', t.categoria, eu.nivel; end if;
  if exists (select 1 from torneio_inscricoes where torneio_id = t.id and (j1 = eu.id or j2 = eu.id)) then raise exception 'Você já está inscrito neste torneio.'; end if;
  select count(*) into n from torneio_inscricoes where torneio_id = t.id;
  if t.vagas is not null and n >= t.vagas then raise exception 'As vagas deste torneio acabaram.'; end if;
  if t.formato = 'super8' and n >= 8 then raise exception 'O Super 8 já tem os 8 jogadores.'; end if;
  if t.formato <> 'grupos' or t.duplas = 'sorteio' then p_parceiro := null; end if;
  if p_parceiro is not null then
    select * into par from profiles where id = p_parceiro;
    if not found or par.role <> 'aluno' or not par.ativo then raise exception 'Parceiro não encontrado.'; end if;
    if not pode_torneio(par.nivel, t.categoria) then raise exception 'Seu parceiro não pode jogar a categoria %.', t.categoria; end if;
    if exists (select 1 from torneio_inscricoes where torneio_id = t.id and (j1 = par.id or j2 = par.id)) then raise exception 'Seu parceiro já está inscrito neste torneio.'; end if;
  end if;
  insert into torneio_inscricoes (torneio_id, j1, j2) values (t.id, eu.id, p_parceiro);
  return case when p_parceiro is not null then 'dupla' when t.formato = 'grupos' then 'sem_parceiro' else 'ok' end;
end $$;

create or replace function public.sair_torneio(p_torneio uuid) returns void
language plpgsql security definer set search_path = public as $$
declare i torneio_inscricoes;
begin
  if not exists (select 1 from torneios where id = p_torneio and status = 'inscricoes') then raise exception 'O torneio já começou; fale com a organização.'; end if;
  select * into i from torneio_inscricoes where torneio_id = p_torneio and (j1 = auth.uid() or j2 = auth.uid());
  if not found then raise exception 'Você não está inscrito.'; end if;
  if i.j2 = auth.uid() then update torneio_inscricoes set j2 = null where id = i.id;          -- parceiro continua, sem dupla
  elsif i.j2 is not null then update torneio_inscricoes set j1 = i.j2, j2 = null where id = i.id;
  else delete from torneio_inscricoes where id = i.id; end if;
end $$;

-- Lista de torneios com o número de inscritos e a inscrição de quem está vendo.
create or replace function public.torneios_lista()
returns table (id uuid, nome text, data date, local text, categoria text, formato text, duplas text, ranking boolean, vagas int,
  inscricoes_ate date, taxa numeric, regras text, status text, inscritos bigint, minha jsonb)
language sql stable security definer set search_path = public as $$
  select t.id, t.nome, t.data, t.local, t.categoria, t.formato, t.duplas, t.ranking, t.vagas, t.inscricoes_ate, t.taxa, t.regras, t.status,
    (select count(*) from torneio_inscricoes i where i.torneio_id = t.id),
    (select jsonb_build_object('id', i.id, 'parceiro', case when i.j1 = auth.uid() then p2.nome else p1.nome end,
        'colocacao', i.colocacao, 'pontos', i.pontos, 'grupo', i.grupo)
       from torneio_inscricoes i join profiles p1 on p1.id = i.j1 left join profiles p2 on p2.id = i.j2
       where i.torneio_id = t.id and (i.j1 = auth.uid() or i.j2 = auth.uid()))
  from torneios t where auth.uid() is not null
  order by t.data desc, t.created_at desc;
$$;

-- Ranking do ano numa categoria: soma dos pontos dos torneios encerrados que valem ranking.
create or replace function public.ranking(p_ano int, p_categoria text)
returns table (user_id uuid, nome text, nivel text, pontos bigint, torneios bigint)
language sql stable security definer set search_path = public as $$
  select p.id, p.nome, p.nivel, sum(x.pontos), count(*)
  from (select i.j1 u, i.pontos from torneio_inscricoes i join torneios t on t.id = i.torneio_id
          where t.ranking and t.status = 'encerrado' and t.categoria = p_categoria and extract(year from t.data) = p_ano
        union all
        select i.j2, i.pontos from torneio_inscricoes i join torneios t on t.id = i.torneio_id
          where i.j2 is not null and t.ranking and t.status = 'encerrado' and t.categoria = p_categoria and extract(year from t.data) = p_ano) x
  join profiles p on p.id = x.u
  where auth.uid() is not null
  group by p.id, p.nome, p.nivel
  order by 4 desc, 2;
$$;

-- =====================================================================
-- NOTIFICAÇÕES NO CELULAR (Web Push)
-- O app guarda a "inscrição" do aparelho; os avisos entram numa fila; a cada minuto o banco
-- chama a função "push" do Supabase, que envia o que está na fila.
-- =====================================================================
create table if not exists public.push_inscricoes (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  endpoint text not null unique,
  p256dh text not null,
  auth text not null,
  created_at timestamptz not null default now()
);
create table if not exists public.notificacoes (
  id bigint generated always as identity primary key,
  user_id uuid not null references public.profiles(id) on delete cascade,
  titulo text not null,
  corpo text not null,
  url text,
  chave text unique,                           -- evita mandar o mesmo lembrete duas vezes
  created_at timestamptz not null default now(),
  enviado_em timestamptz
);
create index if not exists notificacoes_pendentes on public.notificacoes (created_at) where enviado_em is null;
alter table public.push_inscricoes enable row level security;
alter table public.notificacoes    enable row level security;
drop policy if exists push_proprio on public.push_inscricoes;
create policy push_proprio on public.push_inscricoes for all to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
drop policy if exists notificacoes_ler on public.notificacoes;
create policy notificacoes_ler on public.notificacoes for select to authenticated using (user_id = auth.uid());

-- Configuração interna (endereço da função e senha do agendador). Fora do schema público: o app não enxerga.
create schema if not exists privado;
revoke all on schema privado from public, anon, authenticated;
create table if not exists privado.config (k text primary key, v text not null);

-- Coloca uma notificação na fila só para quem ativou os lembretes.
create or replace function public.notificar(p_user uuid, p_titulo text, p_corpo text, p_url text default null, p_chave text default null)
returns void language sql security definer set search_path = public as $$
  insert into notificacoes (user_id, titulo, corpo, url, chave)
  select p_user, p_titulo, p_corpo, coalesce(p_url, 'aluno.html'), p_chave
  where exists (select 1 from push_inscricoes s where s.user_id = p_user)
  on conflict (chave) do nothing;
$$;

-- Lembretes agendados: aula de amanhã (a partir das 18h) e crédito que vence em 3 dias (a partir das 10h).
create or replace function public.gerar_lembretes() returns int
language plpgsql security definer set search_path = public as $$
declare agora timestamp := agora_local(); amanha date := agora_local()::date + 1; r record; aj ajustes; n int := 0;
begin
  select * into aj from ajustes where id = 1;
  if agora::time >= '18:00' then
    for r in
      select l.user_id, c.id cid, c.nome, c.ini from classes c cross join lateral lista(c.id, amanha) l
      where c.ativa and c.dia = extract(dow from amanha)::int and l.status = 'confirmado'
        and not exists (select 1 from aulas_canceladas ac where ac.class_id = c.id and ac.aula_date = amanha)
        and exists (select 1 from push_inscricoes s where s.user_id = l.user_id)
    loop
      perform notificar(r.user_id, '🎾 Aula amanhã às ' || to_char(r.ini, 'HH24:MI'),
        r.nome || '. Não vai poder ir? Desmarque até ' || to_char(amanha + r.ini - make_interval(mins => (aj.prazo_horas * 60)::int), 'HH24:MI "de" DD/MM')
        || ' e ganhe 1 reposição.', 'aluno.html', 'aula:' || r.cid || ':' || amanha || ':' || r.user_id);
      n := n + 1;
    end loop;
  end if;
  if agora::time >= '10:00' then
    for r in select c.id, c.user_id from creditos c
      where c.expira_em = agora::date + 3 and credito_livre(c) and exists (select 1 from push_inscricoes s where s.user_id = c.user_id)
    loop
      perform notificar(r.user_id, '⏳ Seu crédito vence em 3 dias', 'Use para repor uma aula de uma turma do seu nível antes de vencer.', 'aluno.html', 'cred:' || r.id);
      n := n + 1;
    end loop;
  end if;
  return n;
end $$;

-- Chamado pelo agendador a cada minuto: gera lembretes e, se houver fila, aciona a função de envio.
create or replace function public.disparar_notificacoes() returns void
language plpgsql security definer set search_path = public as $$
declare u text; s text;
begin
  perform gerar_lembretes();
  if not exists (select 1 from notificacoes where enviado_em is null and created_at > now() - interval '1 day') then return; end if;
  select v into u from privado.config where k = 'push_url';
  select v into s from privado.config where k = 'push_segredo';
  if u is null or s is null then return; end if;
  perform net.http_post(url := u, headers := jsonb_build_object('Content-Type','application/json','x-segredo',s), body := '{}'::jsonb);
end $$;

-- Usada só pela função de envio (chave de serviço): entrega a fila com os aparelhos e marca como enviada.
create or replace function public.pegar_fila() returns table (id bigint, titulo text, corpo text, url text, push_id uuid, endpoint text, p256dh text, auth text)
language sql security definer set search_path = public as $$
  with f as (update notificacoes n set enviado_em = now()
             where n.enviado_em is null and n.created_at > now() - interval '1 day'
             returning n.id, n.user_id, n.titulo, n.corpo, n.url)
  select f.id, f.titulo, f.corpo, f.url, s.id, s.endpoint, s.p256dh, s.auth
  from f join push_inscricoes s on s.user_id = f.user_id;
$$;

-- Avisos automáticos ligados ao que acontece no app.
create or replace function public.trg_notifica_vaga() returns trigger
language plpgsql security definer set search_path = public as $$
declare c classes;
begin
  if old.status = 'espera' and new.status = 'confirmado' then
    select * into c from classes where id = new.class_id;
    perform notificar(new.user_id, '✅ Abriu uma vaga!', 'Você saiu da lista de espera: está confirmado em ' || c.nome || ', '
      || to_char(new.aula_date, 'DD/MM') || ' às ' || to_char(c.ini, 'HH24:MI') || '.', 'aluno.html', 'vaga:' || new.id);
  end if;
  return new;
end $$;
drop trigger if exists notifica_vaga on public.bookings;
create trigger notifica_vaga after update of status on public.bookings for each row execute function public.trg_notifica_vaga();

create or replace function public.trg_notifica_cancelada() returns trigger
language plpgsql security definer set search_path = public as $$
declare c classes; r record;
begin
  select * into c from classes where id = new.class_id;
  for r in select l.user_id from lista(new.class_id, new.aula_date) l where l.status = 'confirmado' loop
    perform notificar(r.user_id, '☔ Aula cancelada', c.nome || ' de ' || to_char(new.aula_date, 'DD/MM') || ' às ' || to_char(c.ini, 'HH24:MI')
      || ' foi cancelada' || coalesce(' (' || new.motivo || ')', '') || '. Você ganhou 1 crédito de reposição.', 'aluno.html',
      'canc:' || new.class_id || ':' || new.aula_date || ':' || r.user_id);
  end loop;
  return new;
end $$;
drop trigger if exists notifica_cancelada on public.aulas_canceladas;
create trigger notifica_cancelada after insert on public.aulas_canceladas for each row execute function public.trg_notifica_cancelada();

create or replace function public.trg_notifica_aviso() returns trigger
language plpgsql security definer set search_path = public as $$
declare r record;
begin
  if new.class_id is not null then   -- aviso de turma: só quem está na aula (confirmado ou na espera)
    for r in select distinct l.user_id as id from lista(new.class_id, new.aula_date) l where l.status in ('confirmado','espera') loop
      insert into aviso_destinos (aviso_id, user_id) values (new.id, r.id) on conflict do nothing;
      perform notificar(r.id, '📢 ' || new.titulo, left(new.texto, 180), 'aluno.html', 'aviso:' || new.id || ':' || r.id);
    end loop;
    return new;
  end if;
  for r in select p.id from profiles p where p.role = 'aluno' and p.ativo loop
    perform notificar(r.id, '📢 ' || new.titulo, left(new.texto, 180), 'aluno.html', 'aviso:' || new.id || ':' || r.id);
  end loop;
  return new;
end $$;
drop trigger if exists notifica_aviso on public.avisos;
create trigger notifica_aviso after insert on public.avisos for each row execute function public.trg_notifica_aviso();

create or replace function public.trg_notifica_torneio() returns trigger
language plpgsql security definer set search_path = public as $$
declare r record; fmt text := case new.formato when 'rei' then 'Rei/Rainha da praia' when 'super8' then 'Super 8' else 'Grupos + mata-mata' end;
begin
  if tg_op = 'INSERT' and new.status = 'inscricoes' then
    for r in select p.id from profiles p where p.role = 'aluno' and p.ativo and pode_torneio(p.nivel, new.categoria) loop
      perform notificar(r.id, '🏆 Inscrições abertas: ' || new.nome, fmt || ' · categoria ' || new.categoria || ' · ' || to_char(new.data, 'DD/MM') || '. Inscreva-se pelo app.',
        'aluno.html#torneios', 'torneio:' || new.id || ':' || r.id);
    end loop;
  elsif tg_op = 'UPDATE' and new.status <> old.status and new.status in ('andamento','encerrado') then
    for r in select i.j1 u from torneio_inscricoes i where i.torneio_id = new.id union select i.j2 from torneio_inscricoes i where i.torneio_id = new.id and i.j2 is not null loop
      perform notificar(r.u, case new.status when 'andamento' then '🎾 Jogos publicados: ' else '🏁 Resultado: ' end || new.nome,
        case new.status when 'andamento' then 'Veja seu grupo e seus jogos no app.' else 'Veja a classificação final e seus pontos no ranking.' end,
        'aluno.html#torneios', 'torneio:' || new.id || ':' || new.status || ':' || r.u);
    end loop;
  end if;
  return new;
end $$;
drop trigger if exists notifica_torneio on public.torneios;
create trigger notifica_torneio after insert or update of status on public.torneios for each row execute function public.trg_notifica_torneio();

-- Agendador (só existe no Supabase; no teste local é ignorado).
do $$ begin
  create extension if not exists pg_net;
  create extension if not exists pg_cron;
  perform cron.unschedule(jobid) from cron.job where jobname = 'notificacoes';
  perform cron.schedule('notificacoes', '* * * * *', 'select public.disparar_notificacoes()');
exception when others then raise notice 'Agendador não configurado aqui: %', sqlerrm;
end $$;

-- Permissões das funções novas.
revoke execute on all functions in schema public from public, anon;
grant execute on function public.pode_torneio(text, text), public.torneio_dados(uuid), public.torneios_lista(), public.parceiros_possiveis(uuid),
  public.inscrever_torneio(uuid, uuid), public.sair_torneio(uuid), public.ranking(int, text) to authenticated;
revoke execute on function public.notificar(uuid, text, text, text, text), public.gerar_lembretes(), public.disparar_notificacoes(),
  public.pegar_fila(), public.trg_notifica_vaga(), public.trg_notifica_cancelada(), public.trg_notifica_aviso(), public.trg_notifica_torneio()
  from authenticated;
do $$ begin
  grant execute on function public.pegar_fila() to service_role;
exception when undefined_object then null; end $$;
