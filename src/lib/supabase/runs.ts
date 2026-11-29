// Serviço de corridas: envia corridas, pontos GPS e splits; lê o histórico.
// Todas as escritas são idempotentes (o id da corrida é gerado no dispositivo),
// por isso a mesma corrida pode ser reenviada sem duplicar.
import type { Run } from '../runs';
import type { FitPlanClient } from './client';

const CHUNK = 500;

export async function uploadRun(sb: FitPlanClient, userId: string, run: Run) {
  const { error } = await sb.from('runs').upsert(
    {
      id: run.id,
      user_id: userId,
      title: run.title.slice(0, 120) || 'Corrida',
      started_at: new Date(run.startedAt).toISOString(),
      ended_at: run.endedAt ? new Date(run.endedAt).toISOString() : null,
      distance_m: Math.round(run.distanceM * 10) / 10,
      moving_seconds: Math.round(run.movingSec),
      elevation_gain_m: Math.round(run.elevGain * 10) / 10,
      kcal_estimated: Math.round(run.kcal),
      is_simulated: run.isSimulated,
    },
    { onConflict: 'id', ignoreDuplicates: true },
  );
  if (error) throw error;

  for (let i = 0; i < run.points.length; i += CHUNK) {
    const rows = run.points.slice(i, i + CHUNK).map((p) => ({
      run_id: run.id,
      seq: p.seq,
      recorded_at: new Date(p.t).toISOString(),
      latitude: p.latitude,
      longitude: p.longitude,
      altitude_m: p.altitude,
      accuracy_m: p.accuracy,
    }));
    const { error: e } = await sb.from('run_points').upsert(rows, { onConflict: 'run_id,seq', ignoreDuplicates: true });
    if (e) throw e;
  }

  if (run.splits.length) {
    const rows = run.splits
      .filter((s) => s.seconds >= 1)
      .map((s) => ({ run_id: run.id, km: s.km, duration_seconds: Math.round(s.seconds), elevation_gain_m: Math.max(0, Math.round(s.elev * 10) / 10) }));
    const { error: e } = await sb.from('run_splits').upsert(rows, { onConflict: 'run_id,km', ignoreDuplicates: true });
    if (e) throw e;
  }
}

/** Histórico (sem os pontos GPS, para poupar dados). */
export async function listRuns(sb: FitPlanClient, userId: string, limit = 50): Promise<Run[]> {
  const { data, error } = await sb
    .from('runs')
    .select('id, title, started_at, ended_at, distance_m, moving_seconds, elevation_gain_m, kcal_estimated, is_simulated, run_splits(km, duration_seconds, elevation_gain_m)')
    .eq('user_id', userId)
    .order('started_at', { ascending: false })
    .limit(limit);
  if (error) throw error;
  return (data ?? []).map((r) => ({
    id: r.id,
    title: r.title,
    startedAt: Date.parse(r.started_at),
    endedAt: r.ended_at ? Date.parse(r.ended_at) : null,
    distanceM: Number(r.distance_m),
    movingSec: r.moving_seconds,
    elevGain: Number(r.elevation_gain_m),
    kcal: r.kcal_estimated,
    isSimulated: r.is_simulated,
    points: [],
    splits: [...(r.run_splits ?? [])]
      .sort((a, b) => a.km - b.km)
      .map((s) => ({ km: s.km, seconds: s.duration_seconds, elev: Number(s.elevation_gain_m) })),
    synced: true,
  }));
}

export async function getRunPoints(sb: FitPlanClient, runId: string) {
  const { data, error } = await sb
    .from('run_points')
    .select('seq, recorded_at, latitude, longitude, altitude_m, accuracy_m')
    .eq('run_id', runId)
    .order('seq');
  if (error) throw error;
  return data;
}
