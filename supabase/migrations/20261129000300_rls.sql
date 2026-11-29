-- =====================================================================
-- FitPlan · 03 · Row Level Security
-- Regra geral: dados privados só são visíveis/alteráveis pelo dono.
-- auth.uid() é envolvido em (select ...) para ser avaliado uma vez por query.
-- =====================================================================

alter table public.sports                  enable row level security;
alter table public.training_categories     enable row level security;
alter table public.exercises               enable row level security;
alter table public.profiles                enable row level security;
alter table public.user_sports             enable row level security;
alter table public.user_improvements       enable row level security;
alter table public.training_preferences    enable row level security;
alter table public.training_plans          enable row level security;
alter table public.training_days           enable row level security;
alter table public.training_day_exercises  enable row level security;
alter table public.training_completions    enable row level security;
alter table public.runs                    enable row level security;
alter table public.run_points              enable row level security;
alter table public.run_splits              enable row level security;
alter table public.chat_conversations      enable row level security;
alter table public.chat_messages           enable row level security;
alter table public.user_scores             enable row level security;

-- Visitantes não autenticados não acedem a dados de utilizadores.
revoke all on public.profiles, public.user_sports, public.user_improvements,
  public.training_preferences, public.training_completions, public.runs,
  public.run_points, public.run_splits, public.chat_conversations,
  public.chat_messages, public.user_scores from anon;

-- O frontend nunca escreve pontuações.
revoke insert, update, delete, truncate on public.user_scores from authenticated;
-- O perfil é criado pelo trigger de registo; o utilizador não o cria nem apaga.
revoke insert, delete on public.profiles from authenticated;
revoke insert, delete on public.training_preferences from authenticated;

-- ---------------------------------------------------------------------
-- Catálogos: leitura pública, escrita só administradores
-- ---------------------------------------------------------------------
create policy "sports: leitura pública" on public.sports for select to anon, authenticated using (true);
create policy "sports: admin insere" on public.sports for insert to authenticated with check ((select private.is_admin()));
create policy "sports: admin altera" on public.sports for update to authenticated using ((select private.is_admin())) with check ((select private.is_admin()));
create policy "sports: admin apaga" on public.sports for delete to authenticated using ((select private.is_admin()));

create policy "categories: leitura pública" on public.training_categories for select to anon, authenticated using (true);
create policy "categories: admin insere" on public.training_categories for insert to authenticated with check ((select private.is_admin()));
create policy "categories: admin altera" on public.training_categories for update to authenticated using ((select private.is_admin())) with check ((select private.is_admin()));
create policy "categories: admin apaga" on public.training_categories for delete to authenticated using ((select private.is_admin()));

create policy "exercises: leitura pública" on public.exercises for select to anon, authenticated using (true);
create policy "exercises: admin insere" on public.exercises for insert to authenticated with check ((select private.is_admin()));
create policy "exercises: admin altera" on public.exercises for update to authenticated using ((select private.is_admin())) with check ((select private.is_admin()));
create policy "exercises: admin apaga" on public.exercises for delete to authenticated using ((select private.is_admin()));

-- ---------------------------------------------------------------------
-- Perfil e preferências
-- ---------------------------------------------------------------------
create policy "profiles: ver o próprio" on public.profiles for select to authenticated
  using (id = (select auth.uid()));
create policy "profiles: alterar o próprio" on public.profiles for update to authenticated
  using (id = (select auth.uid())) with check (id = (select auth.uid()));

create policy "preferences: ver as próprias" on public.training_preferences for select to authenticated
  using (user_id = (select auth.uid()));
create policy "preferences: alterar as próprias" on public.training_preferences for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

create policy "user_sports: ver as próprias" on public.user_sports for select to authenticated
  using (user_id = (select auth.uid()));
create policy "user_sports: inserir as próprias" on public.user_sports for insert to authenticated
  with check (user_id = (select auth.uid()));
create policy "user_sports: alterar as próprias" on public.user_sports for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "user_sports: apagar as próprias" on public.user_sports for delete to authenticated
  using (user_id = (select auth.uid()));

create policy "improvements: ver as próprias" on public.user_improvements for select to authenticated
  using (user_id = (select auth.uid()));
create policy "improvements: inserir as próprias" on public.user_improvements for insert to authenticated
  with check (user_id = (select auth.uid()));
create policy "improvements: apagar as próprias" on public.user_improvements for delete to authenticated
  using (user_id = (select auth.uid()));

-- ---------------------------------------------------------------------
-- Planos: modelos visíveis a todos os autenticados; planos pessoais só ao dono
-- ---------------------------------------------------------------------
create policy "plans: ver modelos e os próprios" on public.training_plans for select to authenticated
  using (is_template or user_id = (select auth.uid()));
create policy "plans: inserir os próprios" on public.training_plans for insert to authenticated
  with check ((not is_template and user_id = (select auth.uid())) or (is_template and (select private.is_admin())));
create policy "plans: alterar os próprios" on public.training_plans for update to authenticated
  using ((not is_template and user_id = (select auth.uid())) or (is_template and (select private.is_admin())))
  with check ((not is_template and user_id = (select auth.uid())) or (is_template and (select private.is_admin())));
create policy "plans: apagar (só admin)" on public.training_plans for delete to authenticated
  using ((select private.is_admin()));

-- Função auxiliar: o plano é visível/editável pelo utilizador atual?
create or replace function private.can_read_plan(p_plan uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.training_plans tp
                  where tp.id = p_plan and (tp.is_template or tp.user_id = (select auth.uid())))
$$;
create or replace function private.can_write_plan(p_plan uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.training_plans tp
                  where tp.id = p_plan
                    and ((not tp.is_template and tp.user_id = (select auth.uid()))
                         or (tp.is_template and private.is_admin())))
$$;
create or replace function private.plan_of_day(p_day uuid)
returns uuid language sql stable security definer set search_path = '' as $$
  select plan_id from public.training_days where id = p_day
$$;
revoke all on function private.can_read_plan(uuid), private.can_write_plan(uuid), private.plan_of_day(uuid) from public;
grant execute on function private.can_read_plan(uuid), private.can_write_plan(uuid), private.plan_of_day(uuid) to authenticated;

create policy "days: ler" on public.training_days for select to authenticated using ((select private.can_read_plan(plan_id)));
create policy "days: inserir" on public.training_days for insert to authenticated with check ((select private.can_write_plan(plan_id)));
create policy "days: alterar" on public.training_days for update to authenticated
  using ((select private.can_write_plan(plan_id))) with check ((select private.can_write_plan(plan_id)));
create policy "days: apagar" on public.training_days for delete to authenticated using ((select private.can_write_plan(plan_id)));

create policy "day_exercises: ler" on public.training_day_exercises for select to authenticated
  using ((select private.can_read_plan(private.plan_of_day(day_id))));
create policy "day_exercises: inserir" on public.training_day_exercises for insert to authenticated
  with check ((select private.can_write_plan(private.plan_of_day(day_id))));
create policy "day_exercises: alterar" on public.training_day_exercises for update to authenticated
  using ((select private.can_write_plan(private.plan_of_day(day_id))))
  with check ((select private.can_write_plan(private.plan_of_day(day_id))));
create policy "day_exercises: apagar" on public.training_day_exercises for delete to authenticated
  using ((select private.can_write_plan(private.plan_of_day(day_id))));

-- Conclusões: pertencem ao utilizador e só podem apontar para exercícios do seu plano ativo
-- (planos arquivados ficam congelados como histórico)
create or replace function private.owns_day_exercise(p_day_exercise uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.training_day_exercises tde
                   join public.training_days td on td.id = tde.day_id
                   join public.training_plans tp on tp.id = td.plan_id
                  where tde.id = p_day_exercise and not tp.is_template and tp.status = 'active'
                    and tp.user_id = (select auth.uid()))
$$;
revoke all on function private.owns_day_exercise(uuid) from public;
grant execute on function private.owns_day_exercise(uuid) to authenticated;

create policy "completions: ver as próprias" on public.training_completions for select to authenticated
  using (user_id = (select auth.uid()));
create policy "completions: inserir as próprias" on public.training_completions for insert to authenticated
  with check (user_id = (select auth.uid()) and (select private.owns_day_exercise(day_exercise_id)));
create policy "completions: apagar as próprias" on public.training_completions for delete to authenticated
  using (user_id = (select auth.uid()));

-- ---------------------------------------------------------------------
-- Corridas e GPS (estritamente privados)
-- ---------------------------------------------------------------------
create policy "runs: ver as próprias" on public.runs for select to authenticated using (user_id = (select auth.uid()));
create policy "runs: inserir as próprias" on public.runs for insert to authenticated with check (user_id = (select auth.uid()));
create policy "runs: alterar as próprias" on public.runs for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "runs: apagar as próprias" on public.runs for delete to authenticated using (user_id = (select auth.uid()));

create or replace function private.owns_run(p_run uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.runs r where r.id = p_run and r.user_id = (select auth.uid()))
$$;
revoke all on function private.owns_run(uuid) from public;
grant execute on function private.owns_run(uuid) to authenticated;

create policy "run_points: ver os próprios" on public.run_points for select to authenticated using ((select private.owns_run(run_id)));
create policy "run_points: inserir os próprios" on public.run_points for insert to authenticated with check ((select private.owns_run(run_id)));
create policy "run_points: apagar os próprios" on public.run_points for delete to authenticated using ((select private.owns_run(run_id)));

create policy "run_splits: ver os próprios" on public.run_splits for select to authenticated using ((select private.owns_run(run_id)));
create policy "run_splits: inserir os próprios" on public.run_splits for insert to authenticated with check ((select private.owns_run(run_id)));
create policy "run_splits: apagar os próprios" on public.run_splits for delete to authenticated using ((select private.owns_run(run_id)));

-- ---------------------------------------------------------------------
-- Coach (mensagens privadas)
-- ---------------------------------------------------------------------
create policy "conversations: ver as próprias" on public.chat_conversations for select to authenticated using (user_id = (select auth.uid()));
create policy "conversations: inserir as próprias" on public.chat_conversations for insert to authenticated with check (user_id = (select auth.uid()));
create policy "conversations: alterar as próprias" on public.chat_conversations for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "conversations: apagar as próprias" on public.chat_conversations for delete to authenticated using (user_id = (select auth.uid()));

create or replace function private.owns_conversation(p_conv uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.chat_conversations c where c.id = p_conv and c.user_id = (select auth.uid()))
$$;
revoke all on function private.owns_conversation(uuid) from public;
grant execute on function private.owns_conversation(uuid) to authenticated;

create policy "messages: ver as próprias" on public.chat_messages for select to authenticated using ((select private.owns_conversation(conversation_id)));
create policy "messages: inserir as próprias" on public.chat_messages for insert to authenticated with check ((select private.owns_conversation(conversation_id)));
create policy "messages: apagar as próprias" on public.chat_messages for delete to authenticated using ((select private.owns_conversation(conversation_id)));

-- ---------------------------------------------------------------------
-- Ranking: cada um lê a sua pontuação; a classificação pública é dada
-- pela função get_leaderboard() (apenas nome + pontos + sequência).
-- ---------------------------------------------------------------------
create policy "scores: ver a própria" on public.user_scores for select to authenticated using (user_id = (select auth.uid()));
