-- Aviso só para quem está numa aula (turma + dia) e avaliação com a data da aula.
alter table public.avisos add column if not exists class_id uuid references public.classes(id) on delete cascade;
alter table public.avisos add column if not exists aula_date date;
alter table public.avisos drop constraint if exists avisos_turma_ck;
alter table public.avisos add constraint avisos_turma_ck check ((class_id is null) = (aula_date is null));
create table if not exists public.aviso_destinos (
  aviso_id uuid not null references public.avisos(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  primary key (aviso_id, user_id)
);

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
revoke execute on function public.salvar_avaliacao(uuid, text, jsonb, date) from public, anon;
grant execute on function public.salvar_avaliacao(uuid, text, jsonb, date) to authenticated;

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
revoke execute on function public.trg_notifica_aviso() from public, anon, authenticated;
