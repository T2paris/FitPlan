-- =====================================================================
-- FitPlan · 05 · Dados iniciais dos catálogos (gerados a partir dos dados
-- que já existiam em src/components/fitplan-mobile.tsx — nada inventado)
-- Apenas catálogos: modalidades, categorias, exercícios e 2 modelos de plano.
-- Não são criados utilizadores, corridas, pontuações nem atletas fictícios.
-- =====================================================================

insert into public.sports (slug, name) values
  ('corrida','Corrida'), ('basquetebol','Basquetebol'), ('futebol','Futebol'), ('voleibol','Voleibol')
on conflict (slug) do nothing;

insert into public.training_categories (name, color_token, attribute) values
  ('Musculação', 'var(--lime)', 'Força'),
  ('Treino técnico', 'var(--coral)', 'Drible'),
  ('Salto e pliometria', 'var(--ice)', 'Salto'),
  ('Recuperação', 'var(--lime)', 'Resistência'),
  ('Nutrição', 'var(--coral)', 'Resistência'),
  ('Suplementos', 'var(--ice)', 'Resistência'),
  ('Corrida e ritmo', 'var(--strava)', 'Pace'),
  ('Fortalecimento de pernas', 'var(--lime)', 'Força Pernas'),
  ('Técnica e cadência', 'var(--ice)', 'Cadência'),
  ('Recuperação do corredor', 'var(--lime)', 'Recuperação'),
  ('Nutrição & Eletrólitos', 'var(--coral)', 'Resistência'),
  ('Suplementos de endurance', 'var(--ice)', 'Resistência')
on conflict (name) do nothing;

insert into public.exercises (category_id, name, protects_tendon)
select c.id, v.name, v.protects from (values
  ('Musculação', 'Supino plano com barra ou halteres', false),
  ('Musculação', 'Press de ombros com halteres', false),
  ('Musculação', 'Extensões de tríceps na polia', false),
  ('Musculação', 'Aberturas com halteres', false),
  ('Musculação', 'Elevações laterais ligeiras', false),
  ('Musculação', 'Prancha abdominal isométrica', false),
  ('Treino técnico', 'Drills de drible estático a 2 bolas', false),
  ('Treino técnico', 'Form shooting a 1–2 m do cesto', false),
  ('Treino técnico', 'Mobilidade e ativação dinâmica', false),
  ('Salto e pliometria', 'Spanish squat isométrico', true),
  ('Salto e pliometria', 'Box step-downs controlados', true),
  ('Salto e pliometria', 'Pogo hops em solo macio', false),
  ('Salto e pliometria', 'Wall sit isométrico com calcanhar alto', false),
  ('Recuperação', 'Libertação miofascial com rolo', false),
  ('Recuperação', 'Alongamentos estáticos e mobilidade', false),
  ('Recuperação', 'Banho de contraste frio/quente', false),
  ('Nutrição', 'Pequeno-almoço de alta energia', false),
  ('Nutrição', 'Almoço de performance', false),
  ('Nutrição', 'Lanche pré-treino (60–90 min antes)', false),
  ('Nutrição', 'Jantar de reparação', false),
  ('Suplementos', 'Creatina monohidratada (5 g)', true),
  ('Suplementos', 'Whey isolada (30 g)', false),
  ('Suplementos', 'Colagénio + vitamina C (15 g)', true),
  ('Suplementos', 'Magnésio bisglicinato (300 mg)', false),
  ('Corrida e ritmo', 'Aquecimento dinâmico e trote suave', false),
  ('Corrida e ritmo', 'Treino de Ritmo / Fartlek Strava (5 km)', false),
  ('Corrida e ritmo', 'Tiros de velocidade (6 × 150m)', false),
  ('Corrida e ritmo', 'Arrefecimento e volta à calma', false),
  ('Fortalecimento de pernas', 'Agachamento búlgaro unilateral', false),
  ('Fortalecimento de pernas', 'Elevação excêntrica de gémeos e sóleo', true),
  ('Fortalecimento de pernas', 'Ponte de glúteos e posterior', false),
  ('Fortalecimento de pernas', 'Prancha e core anti-rotação', false),
  ('Técnica e cadência', 'Drills de cadência 180 spm', false),
  ('Técnica e cadência', 'A-Skips e skipping dinâmico', true),
  ('Técnica e cadência', 'Mobilidade de anca e flexores', false),
  ('Recuperação do corredor', 'Libertação miofascial com rolo', false),
  ('Recuperação do corredor', 'Alongamentos estáticos profundos', false),
  ('Recuperação do corredor', 'Banho de contraste ou imersão fria', false),
  ('Nutrição & Eletrólitos', 'Pré-corrida: Hidratos de rápida absorção', false),
  ('Nutrição & Eletrólitos', 'Hidratação com sais minerais', false),
  ('Nutrição & Eletrólitos', 'Pós-corrida: Janela anabólica', false),
  ('Nutrição & Eletrólitos', 'Jantar reparador', false),
  ('Suplementos de endurance', 'Eletrólitos e sais minerais', false),
  ('Suplementos de endurance', 'Beta-Alanina (3 g)', false),
  ('Suplementos de endurance', 'Colagénio hidrolisado + Vitamina C (15 g)', true),
  ('Suplementos de endurance', 'Magnésio bisglicinato (300 mg)', false)
) as v(cat, name, protects)
join public.training_categories c on c.name = v.cat
on conflict (category_id, name) do nothing;

-- Modelo: Plano multidesporto · Força, técnica e salto
with plan as (
  insert into public.training_plans (sport_id, is_template, title, weeks)
  select id, true, 'Plano multidesporto · Força, técnica e salto', 8 from public.sports where slug = 'basquetebol'
  returning id
), days as (
  insert into public.training_days (plan_id, position, day_label, day_name, title, is_rest, planned_tasks)
  select plan.id, v.pos, v.lbl, v.nm, v.ttl, v.rest, v.tasks from plan, (values
    (0, '2ª', 'Segunda-feira', 'Força superior e fundações', false, null::smallint),
    (1, '3ª', 'Terça-feira', 'Habilidades técnicas', false, 3::smallint),
    (2, '4ª', 'Quarta-feira', 'Pernas pesadas e impulsão', false, 9::smallint),
    (3, '5ª', 'Quinta-feira', 'Recuperação ativa e regeneração', true, null::smallint),
    (4, '6ª', 'Sexta-feira', 'Puxadas, costas e potência', false, 12::smallint)
  ) as v(pos, lbl, nm, ttl, rest, tasks)
  returning id, position
)
insert into public.training_day_exercises (day_id, exercise_id, position, prescription, attribute_tag)
select days.id, e.id, v.pos, v.presc, v.tag
from days, (values
    (0, 'Musculação', 'Supino plano com barra ou halteres', '4 séries × 10–12 reps · sobrecarga máxima', null),
    (1, 'Musculação', 'Press de ombros com halteres', '3 × 10–12 · amplitude total', null),
    (2, 'Musculação', 'Extensões de tríceps na polia', '3 × 12–15 · contração máxima', null),
    (3, 'Musculação', 'Aberturas com halteres', '3 × 12 · estiramento controlado', null),
    (4, 'Musculação', 'Elevações laterais ligeiras', '3 × 15 · sem balanço do tronco', null),
    (5, 'Musculação', 'Prancha abdominal isométrica', '3 × 45 s · core ativo', null),
    (6, 'Treino técnico', 'Drills de drible estático a 2 bolas', '15 min · precisão motora', null),
    (7, 'Treino técnico', 'Form shooting a 1–2 m do cesto', '20 min · repetição consistente', 'Lançamento +0.8'),
    (8, 'Treino técnico', 'Mobilidade e ativação dinâmica', '10 min · flexibilidade funcional', 'Drible +0.5'),
    (9, 'Salto e pliometria', 'Spanish squat isométrico', '4 × 45 s · banda grossa atrás do joelho', null),
    (10, 'Salto e pliometria', 'Box step-downs controlados', '3 × 10 por perna · descida de 3 s, sem impacto', null),
    (11, 'Salto e pliometria', 'Pogo hops em solo macio', '3 × 15 · baixa amplitude, sem dor no tendão', null),
    (12, 'Salto e pliometria', 'Wall sit isométrico com calcanhar alto', '3 × 45 s · fortalece o tendão', null),
    (13, 'Recuperação', 'Libertação miofascial com rolo', '10 min · gémeos, quadríceps, banda iliotibial e glúteos', null),
    (14, 'Recuperação', 'Alongamentos estáticos e mobilidade', '10 min · respiração diafragmática profunda', null),
    (15, 'Recuperação', 'Banho de contraste frio/quente', '6 min · reduz a inflamação', null),
    (16, 'Nutrição', 'Pequeno-almoço de alta energia', 'Omelete (3 claras + 1 ovo), espinafres, chá verde', null),
    (17, 'Nutrição', 'Almoço de performance', '160 g de peixe grelhado, batata-doce, salada', null),
    (18, 'Nutrição', 'Lanche pré-treino (60–90 min antes)', 'Iogurte grego, nozes, banana', null),
    (19, 'Nutrição', 'Jantar de reparação', 'Salmão ou carne magra, legumes salteados, abacate', null),
    (20, 'Suplementos', 'Creatina monohidratada (5 g)', 'Diário · potência neuromuscular', null),
    (21, 'Suplementos', 'Whey isolada (30 g)', 'Logo após o treino', null),
    (22, 'Suplementos', 'Colagénio + vitamina C (15 g)', '45 min antes dos saltos · reforça o tendão', null),
    (23, 'Suplementos', 'Magnésio bisglicinato (300 mg)', 'Antes de deitar · sono profundo', null)
) as v(pos, cat, name, presc, tag)
join public.training_categories c on c.name = v.cat
join public.exercises e on e.category_id = c.id and e.name = v.name
where days.position = 0;

-- Modelo: Plano de corrida · Ritmo e resistência
with plan as (
  insert into public.training_plans (sport_id, is_template, title, weeks)
  select id, true, 'Plano de corrida · Ritmo e resistência', 8 from public.sports where slug = 'corrida'
  returning id
), days as (
  insert into public.training_days (plan_id, position, day_label, day_name, title, is_rest, planned_tasks)
  select plan.id, v.pos, v.lbl, v.nm, v.ttl, v.rest, v.tasks from plan, (values
    (0, '2ª', 'Segunda-feira', 'Sessão Strava: 5 km ritmo e velocidade', false, null::smallint),
    (1, '3ª', 'Terça-feira', 'Fortalecimento de pernas e core', false, 4::smallint),
    (2, '4ª', 'Quarta-feira', 'Tiros de cadência e aceleração', false, 3::smallint),
    (3, '5ª', 'Quinta-feira', 'Recuperação ativa e regeneração', true, null::smallint),
    (4, '6ª', 'Sexta-feira', 'Longão de fim de semana (8 km)', false, 5::smallint)
  ) as v(pos, lbl, nm, ttl, rest, tasks)
  returning id, position
)
insert into public.training_day_exercises (day_id, exercise_id, position, prescription, attribute_tag)
select days.id, e.id, v.pos, v.presc, v.tag
from days, (values
    (0, 'Corrida e ritmo', 'Aquecimento dinâmico e trote suave', '10 min · ativação de passadas e mobilidade', null),
    (1, 'Corrida e ritmo', 'Treino de Ritmo / Fartlek Strava (5 km)', 'Alternar 500m ritmo 4:50/km com 200m trote', 'Pace +1.2'),
    (2, 'Corrida e ritmo', 'Tiros de velocidade (6 × 150m)', 'Máxima aceleração e impulsão dos pés', 'Pace +0.9'),
    (3, 'Corrida e ritmo', 'Arrefecimento e volta à calma', '8 min · trote de regeneração e respiração', null),
    (4, 'Fortalecimento de pernas', 'Agachamento búlgaro unilateral', '3 séries × 10 reps/perna · equilíbrio e força', null),
    (5, 'Fortalecimento de pernas', 'Elevação excêntrica de gémeos e sóleo', '4 × 15 reps · descida de 4s, protege tendão', null),
    (6, 'Fortalecimento de pernas', 'Ponte de glúteos e posterior', '3 × 12 reps · propulsão mecânica da passada', null),
    (7, 'Fortalecimento de pernas', 'Prancha e core anti-rotação', '3 × 45 s · estabilidade e postura de corrida', null),
    (8, 'Técnica e cadência', 'Drills de cadência 180 spm', '3 × 45 s · contacto no médio-pé, sem aterragem no calcanhar', null),
    (9, 'Técnica e cadência', 'A-Skips e skipping dinâmico', '12 min · reatividade elástica do tornozelo', null),
    (10, 'Técnica e cadência', 'Mobilidade de anca e flexores', '10 min · amplitude e soltura de passada', null),
    (11, 'Recuperação do corredor', 'Libertação miofascial com rolo', '12 min · gémeos, banda iliotibial e fáscia plantar', null),
    (12, 'Recuperação do corredor', 'Alongamentos estáticos profundos', '10 min · isquiotibiais e quadríceps', null),
    (13, 'Recuperação do corredor', 'Banho de contraste ou imersão fria', '6 min · redução de microlesões por impacto', null),
    (14, 'Nutrição & Eletrólitos', 'Pré-corrida: Hidratos de rápida absorção', 'Banana com mel ou torrada com compota (60m antes)', null),
    (15, 'Nutrição & Eletrólitos', 'Hidratação com sais minerais', '500 ml de água com eletrólitos antes da saída', null),
    (16, 'Nutrição & Eletrólitos', 'Pós-corrida: Janela anabólica', 'Iogurte grego com fruta ou batido de proteína', null),
    (17, 'Nutrição & Eletrólitos', 'Jantar reparador', 'Salmão fresco, batata-doce e vegetais ricos em magnésio', null),
    (18, 'Suplementos de endurance', 'Eletrólitos e sais minerais', 'Durante e após corridas superiores a 40 minutos', null),
    (19, 'Suplementos de endurance', 'Beta-Alanina (3 g)', 'Tampão do ácido lático e resistência à fadiga', null),
    (20, 'Suplementos de endurance', 'Colagénio hidrolisado + Vitamina C (15 g)', '45 min antes da corrida · proteção articular', null),
    (21, 'Suplementos de endurance', 'Magnésio bisglicinato (300 mg)', 'Antes de deitar · prevenção de cãibras noturnas', null)
) as v(pos, cat, name, presc, tag)
join public.training_categories c on c.name = v.cat
join public.exercises e on e.category_id = c.id and e.name = v.name
where days.position = 0;
