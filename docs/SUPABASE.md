# FitPlan · Backend Supabase

Documentação técnica da integração do FitPlan com o Supabase (Auth, PostgreSQL, RLS e Storage).

> Para uma explicação simples, sem termos técnicos, vê o documento partilhado com o grupo.

---

## 1. Arquitetura implementada

```
┌────────────────────── App (Expo / React Native / Web) ──────────────────────┐
│ src/app/index.tsx  → lê EXPO_PUBLIC_SUPABASE_* e passa ao componente DOM     │
│ src/components/fitplan-mobile.tsx  (UI, sem alterações de design)            │
│        │ chama                                                               │
│        ▼                                                                     │
│ src/lib/supabase/   serviços (auth, profile, sports, plans, exercises,       │
│                     progress, runs, ranking, chat, storage, sync)            │
│ src/lib/runs.ts     modelo da corrida + cálculos (distância, ritmo, kcal)    │
│ src/lib/local-store.ts  cache local (localStorage) + UUID                    │
└────────────┬─────────────────────────────────────────────────────────────────┘
             │ HTTPS + chave PUBLICÁVEL (nunca a service_role)
             ▼
┌──────────────────────────────── Supabase ────────────────────────────────────┐
│ Auth (email + palavra-passe)  → trigger cria profile/preferências/pontuação  │
│ PostgreSQL + RLS (17 tabelas) → cada utilizador só vê/altera os seus dados   │
│ Funções: create_plan_from_template, get_leaderboard, recálculo de pontuação  │
│ Storage: bucket privado "avatars/<user_id>/..."                              │
└──────────────────────────────────────────────────────────────────────────────┘
```

**Decisões de arquitetura**

| Decisão | Porquê |
|---|---|
| O cliente Supabase corre dentro do componente DOM (`'use dom'`) | Toda a UI vive lá; assim o mesmo código funciona na Web e na WebView do telemóvel. A sessão fica no `localStorage` da WebView (persistente). |
| A config (URL + chave) é passada como *props* pelo `index.tsx` | Garante que as variáveis `EXPO_PUBLIC_*` são lidas no lado nativo e chegam ao componente. |
| **Offline-first** com fila (`sync.ts`) | Cada alteração é guardada no dispositivo e posta numa fila; é enviada quando há rede (ao entrar, quando a ligação volta, a cada minuto ou no botão “Sincronizar agora”). Os ids das corridas e mensagens são gerados no dispositivo, por isso reenviar não duplica. |
| Corrida em curso gravada a cada 10 s no dispositivo | Se a app fechar a meio, a corrida é recuperada em pausa. |
| Modelos de plano = linhas de `training_plans` com `is_template = true` | Evita tabelas duplicadas; o plano do utilizador é uma cópia (RPC) e o antigo fica `archived` (histórico). |
| Pontuação calculada **só** na base de dados (triggers) | O frontend não tem permissão para escrever em `user_scores`. |
| Sem Supabase configurado → **modo local** | A app continua a funcionar como antes (dados só no dispositivo). |

---

## 2. Diagrama das relações

```mermaid
erDiagram
  auth_users ||--|| profiles : "1:1 (trigger)"
  profiles ||--|| training_preferences : tem
  profiles ||--|| user_scores : tem
  profiles ||--o{ user_sports : pratica
  sports ||--o{ user_sports : ""
  user_sports ||--o{ user_improvements : "quer melhorar"
  sports ||--o{ training_plans : ""
  profiles ||--o{ training_plans : "planos (ativo + histórico)"
  training_plans ||--o{ training_plans : "template_id (cópia de)"
  training_plans ||--o{ training_days : tem
  training_days ||--o{ training_day_exercises : tem
  exercises ||--o{ training_day_exercises : "reutilizado em"
  training_categories ||--o{ exercises : agrupa
  training_day_exercises ||--o{ training_completions : "concluído em"
  profiles ||--o{ training_completions : faz
  profiles ||--o{ runs : corre
  runs ||--o{ run_points : "pontos GPS"
  runs ||--o{ run_splits : "parciais/km"
  profiles ||--o{ chat_conversations : tem
  chat_conversations ||--o{ chat_messages : contém
```

---

## 3. Tabelas e campos

Todas têm chave primária, chaves estrangeiras com `on delete cascade` (apagar a conta apaga tudo), `check constraints` e `created_at` / `updated_at` quando faz sentido.

| Tabela | Campos principais | Notas |
|---|---|---|
| `sports` | id, slug, name | Catálogo: Corrida, Basquetebol, Futebol, Voleibol |
| `training_categories` | id, name, color_token, attribute | Ex.: “Musculação” → atributo “Força” |
| `exercises` | id, category_id, name, protects_tendon | Reutilizáveis (`unique(category_id, name)`) |
| `profiles` | id (= auth.users.id), display_name, age, weight_kg, height_cm, avatar_path, onboarded, show_in_ranking | Criado pelo trigger no registo |
| `training_preferences` | user_id, level (0–2), equipment (0–2), goal, days_per_week, session_minutes, limitations[] | 1:1 com o perfil |
| `user_sports` | user_id, sport_id, is_primary | N:M; só 1 principal (índice parcial único) |
| `user_improvements` | user_id, sport_id, area | FK composta → só para modalidades praticadas |
| `training_plans` | id, user_id, sport_id, template_id, is_template, title, weeks, status (active/archived), started_on, archived_at | 1 plano ativo por utilizador (índice parcial) |
| `training_days` | id, plan_id, position, day_label, day_name, title, is_rest, planned_tasks | |
| `training_day_exercises` | id, day_id, exercise_id, position, prescription, attribute_tag | Liga dia ↔ exercício com séries/reps |
| `training_completions` | id, user_id, day_exercise_id, week_number, completed_at | `unique(user, exercício, semana)` |
| `runs` | id (UUID do dispositivo), user_id, title, started_at, ended_at, distance_m, moving_seconds, elevation_gain_m, kcal_estimated, avg_pace_sec_per_km (calculado), is_simulated | Rejeita ritmos < 2:00/km |
| `run_points` | id, run_id, seq, recorded_at, latitude, longitude, altitude_m, accuracy_m | `unique(run_id, seq)` |
| `run_splits` | run_id, km, duration_seconds, elevation_gain_m | PK (run_id, km) |
| `chat_conversations` | id, user_id, title | |
| `chat_messages` | id, conversation_id, role (user/coach), content | |
| `user_scores` | user_id, total_points, completed_exercises, real_runs, real_distance_m, current_streak_days, last_activity_on | Só escrita por triggers |

**Funções**

| Função | Tipo | O que faz |
|---|---|---|
| `private.handle_new_user()` | trigger em `auth.users` (security definer) | Cria profile + preferências + pontuação no registo |
| `private.recalc_user_score(uid)` | interna (security definer) | 5 pts por exercício concluído + 10 pts por km completo de corridas **reais**; sequência de dias consecutivos (fuso Europe/Lisbon) |
| `public.create_plan_from_template(p_sport_id)` | RPC (security invoker) | Arquiva o plano ativo e copia o modelo da modalidade (Futebol/Voleibol usam o modelo multidesporto, como a app já fazia) |
| `public.get_leaderboard(p_limit)` | RPC (security definer) | Devolve só nome, pontos e sequência dos utilizadores com `show_in_ranking` |
| `private.is_admin()` | helper | `app_metadata.role = 'admin'` (só definível no servidor) |

---

## 4. Políticas RLS

RLS ativo nas 17 tabelas. `anon` não tem acesso a nenhuma tabela de utilizador.

| Tabelas | Ler | Escrever |
|---|---|---|
| `sports`, `training_categories`, `exercises` | todos (incl. anónimos) | só administradores |
| `profiles`, `training_preferences` | só o próprio | só UPDATE do próprio (criação pelo trigger) |
| `user_sports`, `user_improvements` | só o próprio | só o próprio |
| `training_plans` | modelos + os próprios | os próprios (modelos só admin; apagar só admin) |
| `training_days`, `training_day_exercises` | se o plano for legível | se o plano for do próprio |
| `training_completions` | só o próprio | só o próprio e só em exercícios do **seu plano ativo** (planos arquivados ficam congelados) |
| `runs` | só o próprio | só o próprio |
| `run_points`, `run_splits` | só o dono da corrida | só o dono da corrida |
| `chat_conversations`, `chat_messages` | só o dono | só o dono |
| `user_scores` | só a própria linha | **ninguém** pelo frontend (sem permissão) |

---

## 5. Storage

- Bucket **`avatars`**, **privado**, máx. 2 MB, `image/jpeg | png | webp`.
- Estrutura: `avatars/<user_id>/avatar.<ext>`.
- Políticas: cada utilizador só lê, carrega, substitui e apaga ficheiros na própria pasta.
- Serviço pronto em `src/lib/supabase/storage.ts` (`uploadAvatar`, `getAvatarUrl` com URL temporária, `removeAvatar`). **Ainda não há botão na interface** (decisão do grupo).

---

## 6. Ficheiros criados e modificados

**Criados**
- `supabase/migrations/20261129000100_schema.sql` · `…200_functions_triggers.sql` · `…300_rls.sql` · `…400_storage.sql` · `…500_seed_catalog.sql`
- `supabase/tests/rls_tests.sql`, `RESULTADOS.md`, `e2e_cloud_mock.py`, `e2e_local_mode.py`, `plan_data.json`
- `src/lib/supabase/` → `client.ts`, `auth.ts`, `profile.ts`, `sports.ts`, `exercises.ts`, `plans.ts`, `progress.ts`, `runs.ts`, `ranking.ts`, `chat.ts`, `storage.ts`, `sync.ts`, `index.ts`, `database.types.ts`
- `src/lib/local-store.ts`, `.env.example`, `.gitignore`, `docs/SUPABASE.md`

**Modificados**
- `src/components/fitplan-mobile.tsx` — ecrã de login/registo/recuperação; ligação aos serviços; tracker GPS grava pontos, splits e elevação; dados fictícios removidos; botões “Terminar sessão” e estado de sincronização nas Definições.
- `src/lib/runs.ts` — passou a ser o modelo único da corrida (antes não era usado por nenhum ecrã).
- `src/app/index.tsx` — passa a URL e a chave do Supabase ao componente.
- `package.json` / `package-lock.json` — `@supabase/supabase-js`.

**Mudanças visíveis para o utilizador (sem redesenho)**
- Novo ecrã de entrada (mesmo estilo do onboarding).
- Liga, OVR, atributos, nível, sequência e recorde passam a vir de dados reais (antes eram fixos ou fictícios).
- O progresso dos exercícios é guardado **por semana** (S1…S8).
- Corridas: “Demo” vs “GPS” bem identificadas; o modo só muda com a corrida parada.
- O antigo “Sair” passou a “Recomeçar e criar plano novo” (mantém o histórico na conta) e há “Terminar sessão”.
- O cabeçalho do Coach diz “respostas predefinidas” (não existe IA ligada).

---

## 7. Variáveis de ambiente

`.env.local` (não vai para o Git):

```env
EXPO_PUBLIC_SUPABASE_URL=https://<project-ref>.supabase.co
EXPO_PUBLIC_SUPABASE_PUBLISHABLE_KEY=sb_publishable_...
EXPO_PUBLIC_GOOGLE_MAPS_API_KEY=        # opcional
```

A chave publicável pode estar na app porque o RLS protege os dados. **Nunca** usar a `service_role` / secret key no frontend.

---

## 8. Configurar o projeto Supabase (do zero)

1. Criar um projeto em <https://supabase.com/dashboard> (região UE, p.ex. `eu-west-1`).
2. Aplicar as migrations **por ordem**:
   - **Opção A (CLI):** `npx supabase link --project-ref <ref>` e `npx supabase db push`.
   - **Opção B (SQL Editor):** colar e executar cada ficheiro de `supabase/migrations/` pela ordem do nome.
3. **Authentication → URL Configuration:** definir o *Site URL* (ex.: `http://localhost:8081` em desenvolvimento) e acrescentar os endereços usados em *Redirect URLs*. É para aqui que apontam as ligações de confirmação e de recuperação de palavra-passe.
4. **Authentication → Providers → Email:** para demonstrações em aula pode desligar-se *Confirm email*. Com ele ligado, o SMTP grátis do Supabase envia poucos emails por hora; para uso real configurar SMTP próprio.
5. **Project Settings → API:** copiar *Project URL* e a *publishable key* para o `.env.local`.
6. (Opcional) Tornar alguém administrador dos catálogos: no SQL Editor  
   `update auth.users set raw_app_meta_data = raw_app_meta_data || '{"role":"admin"}' where email = '...';`
7. Testar a segurança: colar `supabase/tests/rls_tests.sql` no SQL Editor — deve devolver 42 linhas com `ok = true` (cria e apaga utilizadores de teste).
8. Regenerar tipos depois de mudar o esquema:  
   `npx supabase gen types typescript --project-id <ref> > src/lib/supabase/database.types.ts`

Correr a app: `npm install`, `cp .env.example .env.local` (preencher), `npx expo start`.

---

## 9. Limitações conhecidas e trabalho futuro

| Tipo | Descrição |
|---|---|
| Limitação | A veracidade do GPS não pode ser garantida pelo servidor (um cliente modificado pode enviar pontos falsos). Mitigação: corridas simuladas não contam e ritmos impossíveis (< 2:00/km) são rejeitados. |
| Limitação | O GPS usa a Geolocation API dentro da WebView; **não** grava com o ecrã bloqueado (já era assim). Para isso seria preciso `expo-location` + `expo-task-manager` no lado nativo. |
| Limitação | A recuperação de palavra-passe termina na versão Web (a ligação do email abre o browser). |
| Limitação | Corridas antigas guardadas no formato anterior (`ft_run_history`) não são migradas. |
| Limitação | Aviso React #418 na Web (diferença entre HTML do servidor e do browser) — já existia antes. |
| Já existente | Todos os dias do plano mostram os exercícios de segunda-feira; Futebol e Voleibol usam o plano multidesporto. Mantido para não inventar planos. |
| Futuro | Botão de avatar, planos próprios por dia/modalidade, coach com IA, painel de administração dos catálogos. |
