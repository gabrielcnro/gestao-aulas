-- Reposição desmarcada fora do prazo perde o crédito de vez (fecha a brecha de marcar e desmarcar de novo).
alter table public.creditos add column if not exists perdido_em timestamptz;

create or replace function public.credito_livre(c public.creditos) returns boolean
language sql stable security definer set search_path = public as $$
  select c.perdido_em is null and c.expira_em >= agora_local()::date and (c.usado_booking is null or exists (
    select 1 from bookings b where b.id = c.usado_booking and b.status = 'espera' and b.aula_date < agora_local()::date));
$$;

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
