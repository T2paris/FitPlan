-- =====================================================================
-- FitPlan · Testes de RLS e regras de negócio (executar no SQL Editor)
-- Cria 2 utilizadores de teste, simula pedidos de cada um (role
-- authenticated + JWT), verifica isolamento e apaga tudo no fim.
-- Resultado: uma linha por teste com ok = true/false.
-- =====================================================================
create or replace function pg_temp.fitplan_tests()
returns table (test text, ok boolean, detail text)
language plpgsql as $$
declare
  a uuid := gen_random_uuid();
  b uuid := gen_random_uuid();
  v_corrida smallint; v_basq smallint;
  v_plan_a uuid; v_plan_b1 uuid; v_plan_b2 uuid;
  v_tde_a uuid; v_tde_b1 uuid; v_run_a uuid := gen_random_uuid();
  v_conv uuid; n bigint; v_txt text; v_err text;
begin
  select id into v_corrida from public.sports where slug = 'corrida';
  select id into v_basq from public.sports where slug = 'basquetebol';

  -- 1. Registo → trigger cria perfil, preferências e pontuação
  insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
  values ('00000000-0000-0000-0000-000000000000', a, 'authenticated', 'authenticated', 'teste.a@fitplan.test', '', now(), '{}', '{"display_name":"Teste A"}', now(), now()),
         ('00000000-0000-0000-0000-000000000000', b, 'authenticated', 'authenticated', 'teste.b@fitplan.test', '', now(), '{}', '{"display_name":"Teste B"}', now(), now());
  select count(*) into n from public.profiles p join public.training_preferences t on t.user_id = p.id join public.user_scores s on s.user_id = p.id where p.id in (a, b);
  test := 'registo cria perfil+preferências+pontuação'; ok := n = 2; detail := n || ' de 2'; return next;

  -- ================= Utilizador A =================
  perform set_config('role', 'authenticated', true);
  perform set_config('request.jwt.claims', json_build_object('sub', a, 'role', 'authenticated')::text, true);

  update public.profiles set display_name = 'Atleta A', age = 22, weight_kg = 70, height_cm = 178, onboarded = true where id = a;
  get diagnostics n = row_count;
  test := 'A atualiza o próprio perfil'; ok := n = 1; detail := n || ' linha(s)'; return next;

  update public.training_preferences set level = 2, goal = 'Mais resistência', days_per_week = 5, limitations = array['Joelho'] where user_id = a;
  get diagnostics n = row_count;
  test := 'A grava preferências'; ok := n = 1; detail := n || ' linha(s)'; return next;

  insert into public.user_sports (user_id, sport_id, is_primary) values (a, v_corrida, true), (a, v_basq, false);
  insert into public.user_improvements (user_id, sport_id, area) values (a, v_corrida, 'Resistência'), (a, v_corrida, 'Cadência');
  select count(*) into n from public.user_improvements where user_id = a;
  test := 'A grava modalidades e melhorias'; ok := n = 2; detail := n || ' melhorias'; return next;

  begin
    insert into public.user_improvements (user_id, sport_id, area) values (a, (select id from public.sports where slug = 'voleibol'), 'Bloco');
    test := 'melhoria só em modalidade praticada'; ok := false; detail := 'inseriu'; return next;
  exception when others then
    test := 'melhoria só em modalidade praticada'; ok := true; detail := sqlerrm; return next;
  end;

  v_plan_a := public.create_plan_from_template(v_corrida);
  select count(*) into n from public.training_day_exercises tde join public.training_days td on td.id = tde.day_id where td.plan_id = v_plan_a;
  test := 'A cria plano a partir do modelo'; ok := n = 22; detail := n || ' exercícios'; return next;

  select tde.id into v_tde_a from public.training_day_exercises tde join public.training_days td on td.id = tde.day_id
   where td.plan_id = v_plan_a order by td.position, tde.position limit 1;
  insert into public.training_completions (user_id, day_exercise_id, week_number) values (a, v_tde_a, 1);
  select total_points into n from public.user_scores where user_id = a;
  test := 'A marca exercício concluído (+5 pts)'; ok := n = 5; detail := n || ' pts'; return next;

  insert into public.runs (id, user_id, title, started_at, ended_at, distance_m, moving_seconds, elevation_gain_m, kcal_estimated, is_simulated)
  values (v_run_a, a, 'Corrida real', now() - interval '30 min', now(), 5140, 1542, 38, 334, false);
  insert into public.run_points (run_id, seq, recorded_at, latitude, longitude, altitude_m, accuracy_m)
  values (v_run_a, 0, now() - interval '30 min', 41.1579, -8.6291, 80, 5), (v_run_a, 1, now() - interval '29 min', 41.1585, -8.6280, 82, 4);
  insert into public.run_splits (run_id, km, duration_seconds, elevation_gain_m)
  values (v_run_a, 1, 301, 8), (v_run_a, 2, 298, 7), (v_run_a, 3, 305, 9), (v_run_a, 4, 300, 6), (v_run_a, 5, 299, 8);
  select count(*) into n from public.run_points where run_id = v_run_a;
  test := 'A grava corrida + pontos GPS'; ok := n = 2; detail := n || ' pontos'; return next;
  select count(*) into n from public.run_splits where run_id = v_run_a;
  test := 'A grava splits'; ok := n = 5; detail := n || ' splits'; return next;
  select avg_pace_sec_per_km::int into n from public.runs where id = v_run_a;
  test := 'ritmo médio calculado na BD'; ok := n = 300; detail := n || ' s/km'; return next;

  select total_points into n from public.user_scores where user_id = a;
  test := 'corrida real conta para ranking (+50)'; ok := n = 55; detail := n || ' pts'; return next;

  insert into public.runs (user_id, title, started_at, distance_m, moving_seconds, is_simulated)
  values (a, 'Demo', now(), 8000, 2400, true);
  select total_points into n from public.user_scores where user_id = a;
  test := 'corrida simulada não conta'; ok := n = 55; detail := n || ' pts'; return next;

  select count(*) into n from public.runs where user_id = a;
  test := 'A consulta histórico de corridas'; ok := n = 2; detail := n || ' corridas'; return next;

  begin
    insert into public.runs (user_id, title, started_at, distance_m, moving_seconds) values (a, 'Batota', now(), 10000, 600);
    test := 'corrida impossível (1:00/km) é rejeitada'; ok := false; detail := 'inseriu'; return next;
  exception when check_violation then
    test := 'corrida impossível (1:00/km) é rejeitada'; ok := true; detail := sqlerrm; return next;
  end;

  begin
    update public.user_scores set total_points = 99999 where user_id = a;
    test := 'frontend não altera pontuação'; ok := false; detail := 'alterou'; return next;
  exception when insufficient_privilege then
    test := 'frontend não altera pontuação'; ok := true; detail := sqlerrm; return next;
  end;

  begin
    insert into public.exercises (category_id, name) values (1, 'Exercício pirata');
    test := 'não-admin não altera catálogo'; ok := false; detail := 'inseriu'; return next;
  exception when insufficient_privilege then
    test := 'não-admin não altera catálogo'; ok := true; detail := sqlerrm; return next;
  end;

  insert into public.chat_conversations (user_id) values (a) returning id into v_conv;
  insert into public.chat_messages (conversation_id, role, content) values (v_conv, 'user', 'Como aquecer?'), (v_conv, 'coach', 'Resposta predefinida');
  select count(*) into n from public.chat_messages where conversation_id = v_conv;
  test := 'A grava mensagens do coach'; ok := n = 2; detail := n || ' mensagens'; return next;

  insert into storage.objects (bucket_id, name, owner_id) values ('avatars', a::text || '/avatar.png', a::text);
  test := 'A carrega avatar na própria pasta'; ok := true; detail := a::text || '/avatar.png'; return next;

  -- ================= Utilizador B =================
  perform set_config('request.jwt.claims', json_build_object('sub', b, 'role', 'authenticated')::text, true);

  select count(*) into n from public.profiles;
  test := 'B só vê o próprio perfil'; ok := n = 1; detail := n || ' perfil(is)'; return next;
  select count(*) into n from public.runs where user_id = a;
  test := 'B não vê corridas de A'; ok := n = 0; detail := n || ' corridas'; return next;
  select count(*) into n from public.run_points where run_id = v_run_a;
  test := 'B não vê pontos GPS de A'; ok := n = 0; detail := n || ' pontos'; return next;
  select count(*) into n from public.run_splits where run_id = v_run_a;
  test := 'B não vê splits de A'; ok := n = 0; detail := n || ' splits'; return next;
  select count(*) into n from public.chat_messages;
  test := 'B não vê mensagens de A'; ok := n = 0; detail := n || ' mensagens'; return next;
  select count(*) into n from public.training_plans where not is_template;
  test := 'B não vê planos de A'; ok := n = 0; detail := n || ' planos'; return next;
  select count(*) into n from public.user_scores;
  test := 'B não lê pontuação detalhada de A'; ok := n = 1; detail := n || ' linha(s) (só a própria)'; return next;
  select count(*) into n from public.training_preferences;
  test := 'B não vê preferências de A'; ok := n = 1; detail := n || ' linha(s)'; return next;

  update public.profiles set display_name = 'Hackeado' where id = a;
  get diagnostics n = row_count;
  test := 'B não altera perfil de A'; ok := n = 0; detail := n || ' linhas alteradas'; return next;
  delete from public.runs where id = v_run_a;
  get diagnostics n = row_count;
  test := 'B não apaga corrida de A'; ok := n = 0; detail := n || ' linhas apagadas'; return next;

  begin
    insert into public.runs (user_id, title, started_at) values (a, 'Falsa', now());
    test := 'B não cria corrida em nome de A'; ok := false; detail := 'inseriu'; return next;
  exception when insufficient_privilege then
    test := 'B não cria corrida em nome de A'; ok := true; detail := sqlerrm; return next;
  end;
  begin
    insert into public.run_points (run_id, seq, recorded_at, latitude, longitude) values (v_run_a, 99, now(), 0, 0);
    test := 'B não injeta pontos GPS na corrida de A'; ok := false; detail := 'inseriu'; return next;
  exception when insufficient_privilege then
    test := 'B não injeta pontos GPS na corrida de A'; ok := true; detail := sqlerrm; return next;
  end;
  begin
    insert into public.training_completions (user_id, day_exercise_id, week_number) values (b, v_tde_a, 1);
    test := 'B não conclui exercícios do plano de A'; ok := false; detail := 'inseriu'; return next;
  exception when insufficient_privilege then
    test := 'B não conclui exercícios do plano de A'; ok := true; detail := sqlerrm; return next;
  end;
  begin
    insert into public.chat_messages (conversation_id, role, content) values (v_conv, 'user', 'intrusão');
    test := 'B não escreve na conversa de A'; ok := false; detail := 'inseriu'; return next;
  exception when insufficient_privilege then
    test := 'B não escreve na conversa de A'; ok := true; detail := sqlerrm; return next;
  end;
  begin
    insert into storage.objects (bucket_id, name, owner_id) values ('avatars', a::text || '/b.png', b::text);
    test := 'B não carrega ficheiros na pasta de A'; ok := false; detail := 'inseriu'; return next;
  exception when insufficient_privilege then
    test := 'B não carrega ficheiros na pasta de A'; ok := true; detail := sqlerrm; return next;
  end;
  select count(*) into n from storage.objects where bucket_id = 'avatars' and name like a::text || '/%';
  test := 'B não vê o avatar de A'; ok := n = 0; detail := n || ' ficheiros'; return next;

  select string_agg(display_name || '=' || total_points, ', ' order by rank) into v_txt from public.get_leaderboard(10);
  test := 'ranking mostra só nome+pontos reais'; ok := v_txt like '%Atleta A=55%'; detail := v_txt; return next;

  -- Histórico de planos
  v_plan_b1 := public.create_plan_from_template(v_basq);
  select tde.id into v_tde_b1 from public.training_day_exercises tde join public.training_days td on td.id = tde.day_id
   where td.plan_id = v_plan_b1 limit 1;
  v_plan_b2 := public.create_plan_from_template(v_corrida);
  select count(*) into n from public.training_plans where user_id = b;
  select status into v_txt from public.training_plans where id = v_plan_b1;
  test := 'mudar de plano preserva histórico'; ok := n = 2 and v_txt = 'archived'; detail := n || ' planos, antigo=' || v_txt; return next;
  begin
    insert into public.training_completions (user_id, day_exercise_id, week_number) values (b, v_tde_b1, 1);
    test := 'plano arquivado fica congelado'; ok := false; detail := 'inseriu'; return next;
  exception when insufficient_privilege then
    test := 'plano arquivado fica congelado'; ok := true; detail := sqlerrm; return next;
  end;

  -- ================= Visitante anónimo =================
  perform set_config('role', 'anon', true);
  perform set_config('request.jwt.claims', '{"role":"anon"}', true);
  select count(*) into n from public.sports;
  test := 'anónimo lê catálogo de modalidades'; ok := n = 4; detail := n || ' modalidades'; return next;
  begin
    select count(*) into n from public.profiles;
    test := 'anónimo não lê perfis'; ok := false; detail := n || ' perfis'; return next;
  exception when insufficient_privilege then
    test := 'anónimo não lê perfis'; ok := true; detail := sqlerrm; return next;
  end;
  begin
    select count(*) into n from public.run_points;
    test := 'anónimo não lê GPS'; ok := false; detail := n || ' pontos'; return next;
  exception when insufficient_privilege then
    test := 'anónimo não lê GPS'; ok := true; detail := sqlerrm; return next;
  end;
  begin
    perform public.get_leaderboard(10);
    test := 'anónimo não chama ranking'; ok := false; detail := 'executou'; return next;
  exception when insufficient_privilege then
    test := 'anónimo não chama ranking'; ok := true; detail := sqlerrm; return next;
  end;

  -- ================= Limpeza =================
  perform set_config('role', 'none', true);
  perform set_config('request.jwt.claims', '', true);
  perform set_config('storage.allow_delete_query', 'true', true);
  delete from storage.objects where bucket_id = 'avatars' and name like a::text || '/%';
  delete from auth.users where id in (a, b);
  select count(*) into n from public.profiles where id in (a, b);
  test := 'apagar conta apaga dados (cascade)'; ok := n = 0; detail := n || ' perfis restantes'; return next;
end $$;

select * from pg_temp.fitplan_tests();
