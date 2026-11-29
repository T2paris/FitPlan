// Serviço de exercícios (catálogo reutilizável, só leitura para utilizadores).
import type { FitPlanClient } from './client';

export async function listExercises(sb: FitPlanClient) {
  const { data, error } = await sb
    .from('exercises')
    .select('id, name, protects_tendon, training_categories(name, color_token, attribute)')
    .order('id');
  if (error) throw error;
  return data;
}

export async function listCategories(sb: FitPlanClient) {
  const { data, error } = await sb.from('training_categories').select('*').order('id');
  if (error) throw error;
  return data;
}
