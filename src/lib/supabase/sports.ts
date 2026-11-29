// Serviço de modalidades (catálogo + modalidades do utilizador + áreas a melhorar).
import type { FitPlanClient } from './client';
import type { Tables } from './database.types';

export type Sport = Tables<'sports'>;

let cache: Sport[] | null = null;

export async function listSports(sb: FitPlanClient): Promise<Sport[]> {
  if (cache) return cache;
  const { data, error } = await sb.from('sports').select('*').order('id');
  if (error) throw error;
  cache = data;
  return data;
}

export async function sportIdByName(sb: FitPlanClient, name: string) {
  const all = await listSports(sb);
  return all.find((s) => s.name === name)?.id ?? null;
}

export type UserSportsBundle = { sports: string[]; primary: string | null; improve: Record<string, string[]> };

export async function getUserSports(sb: FitPlanClient, userId: string): Promise<UserSportsBundle> {
  const [{ data: us, error: e1 }, { data: imp, error: e2 }, all] = await Promise.all([
    sb.from('user_sports').select('sport_id, is_primary, created_at').eq('user_id', userId).order('created_at'),
    sb.from('user_improvements').select('sport_id, area').eq('user_id', userId).order('id'),
    listSports(sb),
  ]);
  if (e1) throw e1;
  if (e2) throw e2;
  const nameOf = (id: number) => all.find((s) => s.id === id)?.name ?? '';
  const improve: Record<string, string[]> = {};
  (imp ?? []).forEach((r) => {
    const n = nameOf(r.sport_id);
    (improve[n] ||= []).push(r.area);
  });
  return {
    sports: (us ?? []).map((r) => nameOf(r.sport_id)).filter(Boolean),
    primary: nameOf((us ?? []).find((r) => r.is_primary)?.sport_id ?? -1) || null,
    improve,
  };
}

/** Substitui as modalidades do utilizador (as melhorias são apagadas em cascata e reinseridas). */
export async function setUserSports(sb: FitPlanClient, userId: string, bundle: UserSportsBundle) {
  const all = await listSports(sb);
  const idOf = (n: string) => all.find((s) => s.name === n)?.id;
  const names = Array.from(new Set([...(bundle.sports || []), ...(bundle.primary ? [bundle.primary] : [])]));
  const rows = names
    .map((n) => ({ user_id: userId, sport_id: idOf(n) as number, is_primary: n === bundle.primary }))
    .filter((r) => r.sport_id);

  const { error: delErr } = await sb.from('user_sports').delete().eq('user_id', userId);
  if (delErr) throw delErr;
  if (!rows.length) return;
  const { error: insErr } = await sb.from('user_sports').insert(rows);
  if (insErr) throw insErr;

  const imp = names.flatMap((n) =>
    (bundle.improve?.[n] || []).map((area) => ({ user_id: userId, sport_id: idOf(n) as number, area })),
  );
  if (imp.length) {
    const { error } = await sb.from('user_improvements').insert(imp);
    if (error) throw error;
  }
}
