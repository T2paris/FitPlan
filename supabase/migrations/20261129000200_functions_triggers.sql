-- =====================================================================
-- FitPlan · 02 · Funções e triggers
-- =====================================================================

-- updated_at automático --------------------------------------------------
create or replace function private.set_updated_at()
returns trigger language plpgsql set search_path = '' as $$
begin
  new.updated_at := now();
  return new;
end $$;

create trigger profiles_updated_at before update on public.profiles
  for each row execute function private.set_updated_at();
create trigger training_preferences_updated_at before update on public.training_preferences
  for each row execute function private.set_updated_at();
create trigger training_plans_updated_at before update on public.training_plans
  for each row execute function private.set_updated_at();
create trigger runs_updated_at before update on public.runs
  for each row execute function private.set_updated_at();
create trigger chat_conversations_updated_at before update on public.chat_conversations
  for each row execute function private.set_updated_at();

-- Administrador = claim app_metadata.role = 'admin' (só o servidor o pode definir)
create or replace function private.is_admin()
returns boolean language sql stable set search_path = '' as $$
  select coalesce((auth.jwt() -> 'app_metadata' ->> 'role') = 'admin', false)
$$;
grant usage on schema private to authenticated, anon;
grant execute on function private.is_admin() to authenticated, anon;

-- Criação automática do perfil após o registo ----------------------------
create or replace function private.handle_new_user()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  v_name text := nullif(btrim(coalesce(new.raw_user_meta_data ->> 'display_name', '')), '');
begin
  insert into public.profiles (id, display_name)
  values (new.id, left(coalesce(v_name, split_part(new.email, '@', 1), 'Atleta'), 40));
  insert into public.training_preferences (user_id) values (new.id);
  insert into public.user_scores (user_id) values (new.id);
  return new;
end $$;
revoke all on function private.handle_new_user() from public, anon, authenticated;

create trigger on_auth_user_created after insert on auth.users
  for each row execute function private.handle_new_user();

-- Ranking: recálculo controlado no servidor -------------------------------
-- Critérios: 5 pts por exercício concluído; 10 pts por km completo de
-- corridas reais (is_simulated = false). Sequência = dias consecutivos
-- (fuso Europe/Lisbon) com pelo menos uma atividade, até hoje ou ontem.
create or replace function private.recalc_user_score(p_user uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare
  v_completed  integer;
  v_runs       integer;
  v_dist       numeric;
  v_run_pts    integer;
  v_last       date;
  v_streak     integer := 0;
  v_today      date := (now() at time zone 'Europe/Lisbon')::date;
begin
  -- durante a eliminação em cascata de uma conta o perfil já não existe
  if not exists (select 1 from public.profiles where id = p_user) then return; end if;

  select count(*) into v_completed from public.training_completions where user_id = p_user;

  select count(*), coalesce(sum(distance_m), 0), coalesce(sum(floor(distance_m / 1000)), 0)::int * 10
    into v_runs, v_dist, v_run_pts
    from public.runs where user_id = p_user and not is_simulated;

  with days as (
    select distinct (completed_at at time zone 'Europe/Lisbon')::date d
      from public.training_completions where user_id = p_user
    union
    select distinct (started_at at time zone 'Europe/Lisbon')::date
      from public.runs where user_id = p_user and not is_simulated
  ), islands as (
    select d, d - (row_number() over (order by d))::int as grp from days
  ), last_island as (
    select max(d) as last_d, count(*) as len from islands
     group by grp order by max(d) desc limit 1
  )
  select last_d, case when last_d >= v_today - 1 then len else 0 end
    into v_last, v_streak from last_island;

  insert into public.user_scores as s
    (user_id, total_points, completed_exercises, real_runs, real_distance_m, current_streak_days, last_activity_on, updated_at)
  values
    (p_user, v_completed * 5 + v_run_pts, v_completed, v_runs, v_dist, coalesce(v_streak, 0), v_last, now())
  on conflict (user_id) do update set
    total_points = excluded.total_points,
    completed_exercises = excluded.completed_exercises,
    real_runs = excluded.real_runs,
    real_distance_m = excluded.real_distance_m,
    current_streak_days = excluded.current_streak_days,
    last_activity_on = excluded.last_activity_on,
    updated_at = now();
end $$;
revoke all on function private.recalc_user_score(uuid) from public, anon, authenticated;

create or replace function private.trg_recalc_score()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if tg_op in ('INSERT','UPDATE') then perform private.recalc_user_score(new.user_id); end if;
  if tg_op in ('DELETE','UPDATE') and (tg_op = 'DELETE' or old.user_id <> new.user_id) then
    perform private.recalc_user_score(old.user_id);
  end if;
  return null;
end $$;
revoke all on function private.trg_recalc_score() from public, anon, authenticated;

create trigger training_completions_score after insert or update or delete on public.training_completions
  for each row execute function private.trg_recalc_score();
create trigger runs_score after insert or update or delete on public.runs
  for each row execute function private.trg_recalc_score();

-- RPC: criar plano a partir de um modelo (preserva o histórico) -----------
-- Corre com os privilégios do utilizador (security invoker): o RLS garante
-- que só lê modelos públicos e só escreve nos seus próprios planos.
create or replace function public.create_plan_from_template(p_sport_id smallint)
returns uuid language plpgsql security invoker set search_path = '' as $$
declare
  v_user     uuid := auth.uid();
  v_template public.training_plans%rowtype;
  v_plan     uuid;
  v_day      record;
  v_new_day  uuid;
begin
  if v_user is null then raise exception 'not authenticated' using errcode = '42501'; end if;

  -- modelo da modalidade; se não existir, usa o modelo multidesporto (Basquetebol),
  -- tal como a aplicação já fazia para Futebol e Voleibol
  select * into v_template from public.training_plans
   where is_template and sport_id = p_sport_id order by created_at limit 1;
  if not found then
    select tp.* into v_template from public.training_plans tp
      join public.sports s on s.id = tp.sport_id
     where tp.is_template and s.slug = 'basquetebol' order by tp.created_at limit 1;
  end if;
  if not found then raise exception 'no template available' using errcode = 'P0002'; end if;

  update public.training_plans set status = 'archived', archived_at = now()
   where user_id = v_user and status = 'active' and not is_template;

  insert into public.training_plans (user_id, sport_id, template_id, is_template, title, weeks)
  values (v_user, p_sport_id, v_template.id, false, v_template.title, v_template.weeks)
  returning id into v_plan;

  for v_day in select * from public.training_days where plan_id = v_template.id order by position loop
    insert into public.training_days (plan_id, position, day_label, day_name, title, is_rest, planned_tasks)
    values (v_plan, v_day.position, v_day.day_label, v_day.day_name, v_day.title, v_day.is_rest, v_day.planned_tasks)
    returning id into v_new_day;

    insert into public.training_day_exercises (day_id, exercise_id, position, prescription, attribute_tag)
    select v_new_day, exercise_id, position, prescription, attribute_tag
      from public.training_day_exercises where day_id = v_day.id;
  end loop;

  return v_plan;
end $$;
revoke all on function public.create_plan_from_template(smallint) from public, anon;
grant execute on function public.create_plan_from_template(smallint) to authenticated;

-- RPC: classificação (só nome e pontuação; nunca expõe GPS nem dados privados)
create or replace function public.get_leaderboard(p_limit integer default 20)
returns table (rank bigint, display_name text, total_points integer, current_streak_days integer, is_me boolean)
language sql stable security definer set search_path = '' as $$
  select rank() over (order by s.total_points desc) as rank,
         p.display_name, s.total_points, s.current_streak_days,
         p.id = auth.uid() as is_me
    from public.user_scores s
    join public.profiles p on p.id = s.user_id
   where auth.uid() is not null
     and (p.show_in_ranking or p.id = auth.uid())
     and (s.total_points > 0 or p.id = auth.uid())
   order by s.total_points desc, p.display_name
   limit least(greatest(coalesce(p_limit, 20), 1), 100)
$$;
revoke all on function public.get_leaderboard(integer) from public, anon;
grant execute on function public.get_leaderboard(integer) to authenticated;
