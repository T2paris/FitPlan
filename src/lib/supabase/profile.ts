// Serviço de perfil e preferências de treino.
import type { FitPlanClient } from './client';
import type { Tables, TablesUpdate } from './database.types';

export type Profile = Tables<'profiles'>;
export type Preferences = Tables<'training_preferences'>;

export async function getProfile(sb: FitPlanClient, userId: string) {
  const { data, error } = await sb.from('profiles').select('*').eq('id', userId).single();
  if (error) throw error;
  return data;
}

export async function updateProfile(sb: FitPlanClient, userId: string, patch: TablesUpdate<'profiles'>) {
  const { error } = await sb.from('profiles').update(patch).eq('id', userId);
  if (error) throw error;
}

export async function getPreferences(sb: FitPlanClient, userId: string) {
  const { data, error } = await sb.from('training_preferences').select('*').eq('user_id', userId).single();
  if (error) throw error;
  return data;
}

export async function updatePreferences(sb: FitPlanClient, userId: string, patch: TablesUpdate<'training_preferences'>) {
  const { error } = await sb.from('training_preferences').update(patch).eq('user_id', userId);
  if (error) throw error;
}
