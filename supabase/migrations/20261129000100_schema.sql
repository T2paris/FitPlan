-- =====================================================================
-- FitPlan · 01 · Esquema relacional
-- Tabelas, chaves, constraints, índices e timestamps.
-- =====================================================================

create extension if not exists pgcrypto with schema extensions;

-- Esquema privado para funções internas (não exposto pela API REST).
create schema if not exists private;
revoke all on schema private from public, anon, authenticated;

-- ---------------------------------------------------------------------
-- CATÁLOGOS PÚBLICOS (leitura para todos, escrita só administradores)
-- ---------------------------------------------------------------------
create table public.sports (
  id          smallint generated always as identity primary key,
  slug        text not null unique check (slug ~ '^[a-z0-9-]{2,40}$'),
  name        text not null unique check (char_length(name) between 2 and 60),
  created_at  timestamptz not null default now()
);
comment on table public.sports is 'Catálogo de modalidades (Corrida, Basquetebol, ...).';

create table public.training_categories (
  id          smallint generated always as identity primary key,
  name        text not null unique check (char_length(name) between 2 and 60),
  color_token text not null default 'var(--lime)' check (color_token ~ '^var\(--[a-z]+\)$'),
  attribute   text not null check (char_length(attribute) between 2 and 40),
  created_at  timestamptz not null default now()
);
comment on table public.training_categories is 'Categorias de treino (Musculação, Recuperação, ...) e o atributo que treinam.';

create table public.exercises (
  id              integer generated always as identity primary key,
  category_id     smallint not null references public.training_categories(id) on delete restrict,
  name            text not null check (char_length(name) between 2 and 120),
  protects_tendon boolean not null default false,
  created_at      timestamptz not null default now(),
  unique (category_id, name)
);
comment on table public.exercises is 'Catálogo de exercícios reutilizáveis entre dias e planos.';
create index exercises_category_id_idx on public.exercises (category_id);

-- ---------------------------------------------------------------------
-- UTILIZADORES
-- ---------------------------------------------------------------------
create table public.profiles (
  id                uuid primary key references auth.users(id) on delete cascade,
  display_name      text not null default 'Atleta' check (char_length(display_name) between 1 and 40),
  age               smallint check (age between 10 and 100),
  weight_kg         numeric(5,2) check (weight_kg between 20 and 300),
  height_cm         smallint check (height_cm between 100 and 250),
  avatar_path       text check (avatar_path is null or char_length(avatar_path) <= 255),
  onboarded         boolean not null default false,
  show_in_ranking   boolean not null default true,
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now()
);
comment on table public.profiles is 'Perfil 1:1 com auth.users. Criado automaticamente no registo.';

create table public.user_sports (
  user_id     uuid not null references public.profiles(id) on delete cascade,
  sport_id    smallint not null references public.sports(id) on delete restrict,
  is_primary  boolean not null default false,
  created_at  timestamptz not null default now(),
  primary key (user_id, sport_id)
);
comment on table public.user_sports is 'Modalidades praticadas (N:M). Só uma pode ser a principal.';
create unique index user_sports_one_primary_idx on public.user_sports (user_id) where is_primary;
create index user_sports_sport_id_idx on public.user_sports (sport_id);

create table public.user_improvements (
  id          bigint generated always as identity primary key,
  user_id     uuid not null,
  sport_id    smallint not null,
  area        text not null check (char_length(area) between 2 and 60),
  created_at  timestamptz not null default now(),
  unique (user_id, sport_id, area),
  -- só se pode escolher melhorias para modalidades que o utilizador pratica
  foreign key (user_id, sport_id) references public.user_sports(user_id, sport_id) on delete cascade
);
comment on table public.user_improvements is 'Áreas que o utilizador quer melhorar em cada modalidade.';

create table public.training_preferences (
  user_id          uuid primary key references public.profiles(id) on delete cascade,
  level            smallint not null default 1 check (level between 0 and 2),      -- 0 Iniciante · 1 Intermédio · 2 Avançado
  equipment        smallint not null default 0 check (equipment between 0 and 2),  -- 0 Mínimo · 1 Casa · 2 Ginásio
  goal             text check (goal is null or char_length(goal) <= 60),
  days_per_week    smallint not null default 4 check (days_per_week between 1 and 7),
  session_minutes  smallint not null default 60 check (session_minutes between 10 and 240),
  limitations      text[] not null default '{}' check (cardinality(limitations) <= 10),
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now()
);
comment on table public.training_preferences is 'Preferências de treino recolhidas no onboarding e nas Definições.';

-- ---------------------------------------------------------------------
-- PLANOS DE TREINO
-- Modelos (is_template = true, user_id null) são catálogo público.
-- Planos de utilizador são cópias de um modelo e nunca são apagados
-- ao mudar de plano: ficam com status 'archived' (histórico).
-- ---------------------------------------------------------------------
create table public.training_plans (
  id            uuid primary key default gen_random_uuid(),
  user_id       uuid references public.profiles(id) on delete cascade,
  sport_id      smallint not null references public.sports(id) on delete restrict,
  template_id   uuid references public.training_plans(id) on delete set null,
  is_template   boolean not null default false,
  title         text not null check (char_length(title) between 2 and 120),
  weeks         smallint not null default 8 check (weeks between 1 and 52),
  status        text not null default 'active' check (status in ('active','archived')),
  started_on    date not null default current_date,
  archived_at   timestamptz,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  check ((is_template and user_id is null) or (not is_template and user_id is not null))
);
comment on table public.training_plans is 'Modelos de plano (catálogo) e planos de cada utilizador, com histórico.';
create unique index training_plans_one_active_idx on public.training_plans (user_id) where status = 'active' and not is_template;
create index training_plans_user_id_idx on public.training_plans (user_id, created_at desc);
create index training_plans_sport_template_idx on public.training_plans (sport_id) where is_template;
create index training_plans_template_id_idx on public.training_plans (template_id);

create table public.training_days (
  id              uuid primary key default gen_random_uuid(),
  plan_id         uuid not null references public.training_plans(id) on delete cascade,
  position        smallint not null check (position between 0 and 13),
  day_label       text not null check (char_length(day_label) between 1 and 6),   -- '2ª'
  day_name        text not null check (char_length(day_name) between 2 and 30),   -- 'Segunda-feira'
  title           text not null check (char_length(title) between 2 and 120),
  is_rest         boolean not null default false,
  planned_tasks   smallint check (planned_tasks is null or planned_tasks between 0 and 99),
  created_at      timestamptz not null default now(),
  unique (plan_id, position)
);
comment on table public.training_days is 'Dias de um plano.';

create table public.training_day_exercises (
  id              uuid primary key default gen_random_uuid(),
  day_id          uuid not null references public.training_days(id) on delete cascade,
  exercise_id     integer not null references public.exercises(id) on delete restrict,
  position        smallint not null check (position between 0 and 99),
  prescription    text not null check (char_length(prescription) between 1 and 200),
  attribute_tag   text check (attribute_tag is null or char_length(attribute_tag) <= 40),
  created_at      timestamptz not null default now(),
  unique (day_id, exercise_id),
  unique (day_id, position)
);
comment on table public.training_day_exercises is 'Ligação dia ↔ exercício com a prescrição (séries, reps, tempo).';
create index training_day_exercises_exercise_id_idx on public.training_day_exercises (exercise_id);

create table public.training_completions (
  id                uuid primary key default gen_random_uuid(),
  user_id           uuid not null references public.profiles(id) on delete cascade,
  day_exercise_id   uuid not null references public.training_day_exercises(id) on delete cascade,
  week_number       smallint not null check (week_number between 1 and 52),
  completed_at      timestamptz not null default now(),
  unique (user_id, day_exercise_id, week_number)
);
comment on table public.training_completions is 'Exercícios marcados como concluídos por semana.';
create index training_completions_user_idx on public.training_completions (user_id, completed_at desc);
create index training_completions_day_exercise_idx on public.training_completions (day_exercise_id);

-- ---------------------------------------------------------------------
-- CORRIDAS
-- O id é gerado no dispositivo (UUID) para permitir gravação offline
-- e sincronização idempotente.
-- ---------------------------------------------------------------------
create table public.runs (
  id                   uuid primary key default gen_random_uuid(),
  user_id              uuid not null references public.profiles(id) on delete cascade,
  title                text not null default 'Corrida' check (char_length(title) between 1 and 120),
  started_at           timestamptz not null,
  ended_at             timestamptz,
  distance_m           numeric(9,1) not null default 0 check (distance_m between 0 and 300000),
  moving_seconds       integer not null default 0 check (moving_seconds between 0 and 172800),
  elevation_gain_m     numeric(7,1) not null default 0 check (elevation_gain_m between 0 and 10000),
  kcal_estimated       integer not null default 0 check (kcal_estimated between 0 and 20000),
  avg_pace_sec_per_km  numeric(7,1) generated always as (
                          case when distance_m >= 20 then round(moving_seconds / (distance_m / 1000.0), 1) end
                        ) stored,
  is_simulated         boolean not null default false,
  created_at           timestamptz not null default now(),
  updated_at           timestamptz not null default now(),
  check (ended_at is null or ended_at >= started_at),
  -- critério de plausibilidade: ninguém corre mais rápido que 2:00/km de média
  check (distance_m < 100 or moving_seconds >= (distance_m / 1000.0) * 120)
);
comment on table public.runs is 'Corridas gravadas. is_simulated distingue o modo Demo do GPS real.';
create index runs_user_started_idx on public.runs (user_id, started_at desc);

create table public.run_points (
  id            bigint generated always as identity primary key,
  run_id        uuid not null references public.runs(id) on delete cascade,
  seq           integer not null check (seq >= 0),
  recorded_at   timestamptz not null,
  latitude      double precision not null check (latitude between -90 and 90),
  longitude     double precision not null check (longitude between -180 and 180),
  altitude_m    real,
  accuracy_m    real check (accuracy_m is null or accuracy_m >= 0),
  unique (run_id, seq)
);
comment on table public.run_points is 'Pontos GPS de uma corrida (dados sensíveis: só o dono os vê).';

create table public.run_splits (
  run_id            uuid not null references public.runs(id) on delete cascade,
  km                smallint not null check (km between 1 and 300),
  duration_seconds  integer not null check (duration_seconds between 1 and 7200),
  elevation_gain_m  numeric(6,1) not null default 0 check (elevation_gain_m between 0 and 5000),
  primary key (run_id, km)
);
comment on table public.run_splits is 'Parciais por quilómetro.';

-- ---------------------------------------------------------------------
-- COACH
-- ---------------------------------------------------------------------
create table public.chat_conversations (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references public.profiles(id) on delete cascade,
  title       text not null default 'Coach FitPlan' check (char_length(title) between 1 and 120),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);
create index chat_conversations_user_idx on public.chat_conversations (user_id, updated_at desc);

create table public.chat_messages (
  id               uuid primary key default gen_random_uuid(),
  conversation_id  uuid not null references public.chat_conversations(id) on delete cascade,
  role             text not null check (role in ('user','coach')),
  content          text not null check (char_length(content) between 1 and 4000),
  created_at       timestamptz not null default now()
);
comment on table public.chat_messages is 'Mensagens privadas do Coach. As respostas do coach são predefinidas (não há IA).';
create index chat_messages_conversation_idx on public.chat_messages (conversation_id, created_at);

-- ---------------------------------------------------------------------
-- RANKING (escrito apenas por funções da base de dados)
-- ---------------------------------------------------------------------
create table public.user_scores (
  user_id              uuid primary key references public.profiles(id) on delete cascade,
  total_points         integer not null default 0 check (total_points >= 0),
  completed_exercises  integer not null default 0 check (completed_exercises >= 0),
  real_runs            integer not null default 0 check (real_runs >= 0),
  real_distance_m      numeric(10,1) not null default 0 check (real_distance_m >= 0),
  current_streak_days  integer not null default 0 check (current_streak_days >= 0),
  last_activity_on     date,
  updated_at           timestamptz not null default now()
);
comment on table public.user_scores is 'Pontuação calculada no servidor: 5 pts por exercício concluído + 10 pts por km real (corridas simuladas não contam).';
create index user_scores_points_idx on public.user_scores (total_points desc);
