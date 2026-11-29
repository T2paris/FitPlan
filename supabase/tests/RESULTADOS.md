# Resultados dos testes de RLS — 29/11/2026

Executado `supabase/tests/rls_tests.sql` no projeto Supabase FitPlan (`ppkozsmksjejvprtsyfu`).
Os utilizadores de teste foram criados e apagados dentro do próprio teste.

**42 / 42 testes passaram.**

| # | Teste | Resultado | Detalhe |
|---|-------|-----------|---------|
| 1 | registo cria perfil+preferências+pontuação | ✅ | 2 de 2 |
| 2 | A atualiza o próprio perfil | ✅ | 1 linha |
| 3 | A grava preferências | ✅ | 1 linha |
| 4 | A grava modalidades e melhorias | ✅ | 2 melhorias |
| 5 | melhoria só em modalidade praticada | ✅ | violação de FK |
| 6 | A cria plano a partir do modelo | ✅ | 22 exercícios |
| 7 | A marca exercício concluído (+5 pts) | ✅ | 5 pts |
| 8 | A grava corrida + pontos GPS | ✅ | 2 pontos |
| 9 | A grava splits | ✅ | 5 splits |
| 10 | ritmo médio calculado na BD | ✅ | 300 s/km |
| 11 | corrida real conta para ranking (+50) | ✅ | 55 pts |
| 12 | corrida simulada não conta | ✅ | 55 pts |
| 13 | A consulta histórico de corridas | ✅ | 2 corridas |
| 14 | corrida impossível (1:00/km) é rejeitada | ✅ | check constraint |
| 15 | frontend não altera pontuação | ✅ | permission denied |
| 16 | não-admin não altera catálogo | ✅ | RLS |
| 17 | A grava mensagens do coach | ✅ | 2 mensagens |
| 18 | A carrega avatar na própria pasta | ✅ | `<uid>/avatar.png` |
| 19 | B só vê o próprio perfil | ✅ | 1 perfil |
| 20 | B não vê corridas de A | ✅ | 0 |
| 21 | B não vê pontos GPS de A | ✅ | 0 |
| 22 | B não vê splits de A | ✅ | 0 |
| 23 | B não vê mensagens de A | ✅ | 0 |
| 24 | B não vê planos de A | ✅ | 0 |
| 25 | B não lê pontuação detalhada de A | ✅ | só a própria |
| 26 | B não vê preferências de A | ✅ | só as próprias |
| 27 | B não altera perfil de A | ✅ | 0 linhas |
| 28 | B não apaga corrida de A | ✅ | 0 linhas |
| 29 | B não cria corrida em nome de A | ✅ | RLS |
| 30 | B não injeta pontos GPS na corrida de A | ✅ | RLS |
| 31 | B não conclui exercícios do plano de A | ✅ | RLS |
| 32 | B não escreve na conversa de A | ✅ | RLS |
| 33 | B não carrega ficheiros na pasta de A | ✅ | RLS storage |
| 34 | B não vê o avatar de A | ✅ | 0 |
| 35 | ranking mostra só nome+pontos reais | ✅ | `Atleta A=55, Teste B=0` |
| 36 | mudar de plano preserva histórico | ✅ | 2 planos, antigo = archived |
| 37 | plano arquivado fica congelado | ✅ | RLS |
| 38 | anónimo lê catálogo de modalidades | ✅ | 4 |
| 39 | anónimo não lê perfis | ✅ | permission denied |
| 40 | anónimo não lê GPS | ✅ | permission denied |
| 41 | anónimo não chama ranking | ✅ | permission denied |
| 42 | apagar conta apaga dados (cascade) | ✅ | 0 restantes |

Supabase Security Advisor: 1 aviso esperado — `get_leaderboard` é `SECURITY DEFINER` e pode ser chamada por
utilizadores autenticados. É intencional: é a única forma de ver a classificação e devolve só nome, pontos e sequência.

---

# Testes do frontend (browser) — 29/11/2026

O ambiente de testes não tem acesso de rede ao `supabase.co`, por isso os testes da interface
foram feitos num Chrome headless com o Supabase **simulado** (`e2e_cloud_mock.py`): a app corre
de verdade (build Web de produção) e o teste confirma que pedidos ela faz à API e com que dados.
A segurança da base de dados foi testada à parte, no Supabase real (tabela acima).

Como correr: `npx expo export -p web && npx expo serve --port 8092` e depois
`python3 supabase/tests/e2e_cloud_mock.py http://localhost:8092/` (precisa de `pip install playwright`).

## `e2e_cloud_mock.py` — 29 / 29 ✅
Login (validação, registo, recuperação de palavra-passe) · onboarding grava perfil, preferências,
modalidades e melhorias · plano criado pela RPC · conclusão de exercício com o id certo e semana ·
progresso separado por semana · corrida simulada marcada `is_simulated` · corrida com GPS
(geolocalização simulada pelo browser, ~1,3 km): 27 pontos GPS + split do km 1 · histórico com
etiquetas GPS/Demo · mensagens do coach · ranking de `get_leaderboard` · offline → fila → sincronizar ·
sessão persiste ao recarregar · dados reidratados do servidor · logout limpa a cache local.

## `e2e_local_mode.py` (sem Supabase configurado) — 13 / 14
Tudo funciona em modo local. A única falha é o aviso React #418 (diferença entre o HTML do
servidor e o do browser) que **já existia antes** destas alterações — confirmado com o código original.

## Outros
- `npx tsc --noEmit`: 0 erros novos (1 erro pré-existente em `app-tabs.web.tsx`, ficheiro do template não usado).
- `npx expo lint`: 0 erros novos (1 erro pré-existente em `use-color-scheme.web.ts`).
- `npx expo export -p web` e `-p android`: compilam sem erros.
- **Não testado aqui (precisa de telemóvel):** Expo Go / development build no iOS e Android, GPS real na rua,
  envio real de emails de confirmação/recuperação.
