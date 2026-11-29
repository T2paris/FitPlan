// Fila de sincronização offline ("outbox").
// Cada alteração é primeiro guardada localmente e colocada nesta fila.
// Quando há ligação e sessão, a fila é enviada para o Supabase por ordem.
// Erros de rede → a operação fica na fila e é repetida mais tarde.
// Erros de dados (constraint/RLS) → a operação é descartada para não bloquear a fila.
import { readJSON, writeJSON, uuid } from '../local-store';
import type { Run } from '../runs';
import { addMessage, getOrCreateConversation, type ChatRole } from './chat';
import { isNetworkError, type FitPlanClient } from './client';
import { createPlanFromTemplate, getActivePlan, type ActivePlan } from './plans';
import { updatePreferences, updateProfile } from './profile';
import { setCompletion } from './progress';
import { uploadRun } from './runs';
import { setUserSports, type UserSportsBundle } from './sports';

export type ProfilePayload = {
  display_name: string;
  age: number | null;
  weight_kg: number | null;
  height_cm: number | null;
  onboarded: boolean;
  level: number;
  equipment: number;
  goal: string | null;
  days_per_week: number;
  session_minutes: number;
  limitations: string[];
};

export type Op =
  | { id: string; uid: string; type: 'profile'; data: ProfilePayload }
  | { id: string; uid: string; type: 'sports'; data: UserSportsBundle }
  | { id: string; uid: string; type: 'createPlan'; sport: string }
  | { id: string; uid: string; type: 'completion'; key: string; week: number; done: boolean; planId: string | null }
  | { id: string; uid: string; type: 'run'; run: Run }
  | { id: string; uid: string; type: 'chat'; msgId: string; role: ChatRole; content: string; at?: number };

type NewOp = Op extends infer O ? (O extends Op ? Omit<O, 'id' | 'uid'> : never) : never;

const KEY = 'ft_outbox_v1';
let lastChatAt = 0;

export function pendingOps(uid?: string): Op[] {
  const all = readJSON<Op[]>(KEY, []);
  return uid ? all.filter((o) => o.uid === uid) : all;
}

function save(ops: Op[]) {
  writeJSON(KEY, ops);
}

/** Acrescenta uma operação. Perfil e modalidades são "último valor vence" (substitui pendentes). */
export function enqueue(uid: string, op: NewOp) {
  let ops = readJSON<Op[]>(KEY, []);
  if (op.type === 'profile' || op.type === 'sports') {
    ops = ops.filter((o) => !(o.uid === uid && o.type === op.type));
  }
  if (op.type === 'completion') {
    // alternar duas vezes o mesmo exercício anula-se
    ops = ops.filter((o) => !(o.uid === uid && o.type === 'completion' && o.key === op.key && o.week === op.week && o.planId === op.planId));
  }
  const entry = { ...(op as object), id: uuid(), uid } as Op;
  if (entry.type === 'chat') {
    // carimbo temporal estritamente crescente: mantém a ordem pergunta → resposta
    const last = ops.reduce((m, o) => (o.type === 'chat' && o.at ? Math.max(m, o.at) : m), lastChatAt);
    entry.at = Math.max(Date.now(), last + 1);
    lastChatAt = entry.at;
  }
  ops.push(entry);
  save(ops);
}

export function dropUserOps(uid: string) {
  save(readJSON<Op[]>(KEY, []).filter((o) => o.uid !== uid));
}

let flushing: Promise<FlushResult> | null = null;

export type FlushResult = { sent: number; pending: number; dropped: number; planChanged: boolean; offline: boolean };

export function flush(sb: FitPlanClient, uid: string): Promise<FlushResult> {
  if (flushing) return flushing;
  flushing = doFlush(sb, uid).finally(() => { flushing = null; });
  return flushing;
}

async function doFlush(sb: FitPlanClient, uid: string): Promise<FlushResult> {
  const res: FlushResult = { sent: 0, pending: 0, dropped: 0, planChanged: false, offline: false };
  let plan: ActivePlan | null | undefined;
  let conversationId: string | null = null;

  const mine = () => readJSON<Op[]>(KEY, []).filter((o) => o.uid === uid);
  const remove = (id: string) => save(readJSON<Op[]>(KEY, []).filter((o) => o.id !== id));

  // Lê a fila a cada passo: operações acrescentadas durante o envio também seguem.
  const waiting = new Set<string>();
  for (;;) {
    const op = mine().find((o) => !waiting.has(o.id));
    if (!op) break;
    try {
      switch (op.type) {
        case 'profile': {
          const d = op.data;
          await updateProfile(sb, uid, {
            display_name: (d.display_name || 'Atleta').slice(0, 40),
            age: d.age, weight_kg: d.weight_kg, height_cm: d.height_cm, onboarded: d.onboarded,
          });
          await updatePreferences(sb, uid, {
            level: d.level, equipment: d.equipment, goal: d.goal, days_per_week: d.days_per_week,
            session_minutes: d.session_minutes, limitations: d.limitations,
          });
          break;
        }
        case 'sports':
          await setUserSports(sb, uid, op.data);
          break;
        case 'createPlan':
          await createPlanFromTemplate(sb, op.sport);
          plan = undefined;
          res.planChanged = true;
          break;
        case 'completion': {
          if (plan === undefined) plan = await getActivePlan(sb, uid);
          if (!plan) { waiting.add(op.id); continue; } // o plano ainda não existe no servidor
          if (op.planId && op.planId !== plan.planId) break; // pertence a um plano antigo
          const tdeId = plan.keyToId[op.key];
          if (tdeId) await setCompletion(sb, uid, tdeId, op.week, op.done);
          break;
        }
        case 'run':
          await uploadRun(sb, uid, op.run);
          break;
        case 'chat':
          if (!conversationId) conversationId = await getOrCreateConversation(sb, uid);
          await addMessage(sb, conversationId, op.msgId, op.role, op.content, op.at);
          break;
      }
      remove(op.id);
      res.sent++;
    } catch (err) {
      if (isNetworkError(err)) {
        res.offline = true;
        res.pending = mine().length;
        return res;
      }
      console.warn('[FitPlan sync] operação descartada', op.type, err);
      remove(op.id);
      res.dropped++;
    }
  }
  res.pending = mine().length;
  return res;
}
