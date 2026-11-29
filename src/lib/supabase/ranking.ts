// Serviço de ranking. A pontuação é calculada SÓ na base de dados (triggers);
// o frontend apenas lê.
import type { FitPlanClient } from './client';
import type { Tables } from './database.types';

export type Score = Tables<'user_scores'>;
export type LeaderboardRow = { rank: number; display_name: string; total_points: number; current_streak_days: number; is_me: boolean };

export async function getMyScore(sb: FitPlanClient, userId: string): Promise<Score | null> {
  const { data, error } = await sb.from('user_scores').select('*').eq('user_id', userId).maybeSingle();
  if (error) throw error;
  return data;
}

export async function getLeaderboard(sb: FitPlanClient, limit = 20): Promise<LeaderboardRow[]> {
  const { data, error } = await sb.rpc('get_leaderboard', { p_limit: limit });
  if (error) throw error;
  return (data ?? []) as LeaderboardRow[];
}

/** Nível e XP derivados dos pontos: 100 pontos por nível. */
export function levelFromPoints(points: number) {
  return { level: Math.floor(points / 100) + 1, xp: points % 100 };
}
