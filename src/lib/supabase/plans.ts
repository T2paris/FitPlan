// Serviço de planos de treino.
// Converte o plano guardado na base de dados para o formato que a interface
// já usava (D = categorias com exercícios, DAYS = dias da semana).
import type { FitPlanClient } from './client';
import { sportIdByName } from './sports';

/** [nome, prescrição, etiqueta de atributo, protege tendão (0/1)] — formato original da UI. */
export type UiExercise = [string, string, (string | 0)?, (0 | 1)?];
export type UiCategory = { n: string; c: string; g: string; it: UiExercise[]; ids: string[] };
/** [rótulo curto, nome do dia, título, nº de tarefas | -1 descanso] */
export type UiDay = [string, string, string, number?];

export type ActivePlan = {
  planId: string;
  sportId: number;
  sportName: string;
  title: string;
  weeks: number;
  D: UiCategory[];
  DAYS: UiDay[];
  /** chave da UI "categoria-índice" -> id de training_day_exercises */
  keyToId: Record<string, string>;
  idToKey: Record<string, string>;
};

const PLAN_SELECT = `id, sport_id, title, weeks, sports ( name ),
  training_days ( id, position, day_label, day_name, title, is_rest, planned_tasks,
    training_day_exercises ( id, position, prescription, attribute_tag,
      exercises ( name, protects_tendon, training_categories ( name, color_token, attribute ) ) ) )`;

type RawPlan = {
  id: string; sport_id: number; title: string; weeks: number; sports: { name: string } | null;
  training_days: {
    id: string; position: number; day_label: string; day_name: string; title: string; is_rest: boolean; planned_tasks: number | null;
    training_day_exercises: {
      id: string; position: number; prescription: string; attribute_tag: string | null;
      exercises: { name: string; protects_tendon: boolean; training_categories: { name: string; color_token: string; attribute: string } | null } | null;
    }[];
  }[];
};

export function toUiPlan(raw: RawPlan): ActivePlan {
  const days = [...raw.training_days].sort((a, b) => a.position - b.position);
  const DAYS: UiDay[] = days.map((d) => [d.day_label, d.day_name, d.title, d.is_rest ? -1 : d.planned_tasks ?? undefined]);
  // Na versão atual todos os dias mostram os exercícios do 1.º dia (como na app original).
  const first = days[0];
  const D: UiCategory[] = [];
  const keyToId: Record<string, string> = {};
  const idToKey: Record<string, string> = {};
  const tdes = [...(first?.training_day_exercises ?? [])].sort((a, b) => a.position - b.position);
  for (const t of tdes) {
    const cat = t.exercises?.training_categories;
    if (!t.exercises || !cat) continue;
    let ci = D.findIndex((c) => c.n === cat.name);
    if (ci === -1) {
      D.push({ n: cat.name, c: cat.color_token, g: cat.attribute, it: [], ids: [] });
      ci = D.length - 1;
    }
    const j = D[ci].it.length;
    D[ci].it.push([t.exercises.name, t.prescription, t.attribute_tag || 0, t.exercises.protects_tendon ? 1 : 0]);
    D[ci].ids.push(t.id);
    keyToId[`${ci}-${j}`] = t.id;
    idToKey[t.id] = `${ci}-${j}`;
  }
  return { planId: raw.id, sportId: raw.sport_id, sportName: raw.sports?.name ?? '', title: raw.title, weeks: raw.weeks, D, DAYS, keyToId, idToKey };
}

export async function getActivePlan(sb: FitPlanClient, userId: string): Promise<ActivePlan | null> {
  const { data, error } = await sb
    .from('training_plans')
    .select(PLAN_SELECT)
    .eq('user_id', userId)
    .eq('status', 'active')
    .eq('is_template', false)
    .maybeSingle();
  if (error) throw error;
  return data ? toUiPlan(data as unknown as RawPlan) : null;
}

/** Cria um plano novo a partir do modelo da modalidade. O plano anterior fica arquivado. */
export async function createPlanFromTemplate(sb: FitPlanClient, sportName: string) {
  const sportId = await sportIdByName(sb, sportName);
  if (!sportId) throw new Error(`Modalidade desconhecida: ${sportName}`);
  const { data, error } = await sb.rpc('create_plan_from_template', { p_sport_id: sportId });
  if (error) throw error;
  return data as string;
}

/** Histórico de planos (ativos e arquivados). */
export async function listPlanHistory(sb: FitPlanClient, userId: string) {
  const { data, error } = await sb
    .from('training_plans')
    .select('id, title, status, started_on, archived_at, sport_id')
    .eq('user_id', userId)
    .order('created_at', { ascending: false });
  if (error) throw error;
  return data;
}
