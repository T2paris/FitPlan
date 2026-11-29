// Serviço de progresso: exercícios concluídos por semana.
import type { FitPlanClient } from './client';
import type { ActivePlan } from './plans';

/** Devolve { semana: { "categoria-índice": true } } para o plano ativo. */
export async function getCompletions(sb: FitPlanClient, plan: ActivePlan) {
  const ids = Object.keys(plan.idToKey);
  const out: Record<number, Record<string, boolean>> = {};
  if (!ids.length) return out;
  const { data, error } = await sb
    .from('training_completions')
    .select('day_exercise_id, week_number')
    .in('day_exercise_id', ids);
  if (error) throw error;
  (data ?? []).forEach((r) => {
    const k = plan.idToKey[r.day_exercise_id];
    if (k) (out[r.week_number] ||= {})[k] = true;
  });
  return out;
}

export async function setCompletion(sb: FitPlanClient, userId: string, dayExerciseId: string, week: number, done: boolean) {
  if (done) {
    const { error } = await sb
      .from('training_completions')
      .upsert({ user_id: userId, day_exercise_id: dayExerciseId, week_number: week }, {
        onConflict: 'user_id,day_exercise_id,week_number',
        ignoreDuplicates: true,
      });
    if (error) throw error;
  } else {
    const { error } = await sb
      .from('training_completions')
      .delete()
      .eq('user_id', userId)
      .eq('day_exercise_id', dayExerciseId)
      .eq('week_number', week);
    if (error) throw error;
  }
}
