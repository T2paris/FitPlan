// Modelo de corrida + cálculos + persistência local.
// Antes: módulo expo-sqlite (kv-store) que não era usado por nenhum ecrã.
// Agora: modelo único usado pelo tracker, pela cache offline e pela sincronização
// com o Supabase (tabelas runs, run_points e run_splits).
import { readJSON, writeJSON } from './local-store';

export type Coord = { latitude: number; longitude: number };

export type RunPoint = {
  seq: number;
  t: number; // epoch ms
  latitude: number;
  longitude: number;
  altitude: number | null;
  accuracy: number | null;
};

export type Split = { km: number; seconds: number; elev: number };

export type Run = {
  id: string; // UUID gerado no dispositivo
  title: string;
  startedAt: number; // epoch ms
  endedAt: number | null;
  distanceM: number;
  movingSec: number;
  elevGain: number;
  kcal: number;
  isSimulated: boolean;
  points: RunPoint[];
  splits: Split[];
  synced?: boolean;
};

const RUNS_KEY = 'ft_runs_v2';
const ACTIVE_KEY = 'ft_active_run';

/** Fallback quando o peso não é conhecido (valor que a app já usava). */
export const KCAL_PER_KM = 68;
/** Leituras GPS com erro acima disto são ignoradas. */
export const MAX_ACCURACY_M = 50;

/** Estimativa simples: ≈1 kcal por kg por km. Sem peso, usa 68 kcal/km. */
export function estimateKcal(distanceKm: number, weightKg?: number | null) {
  const perKm = weightKg && weightKg > 0 ? weightKg : KCAL_PER_KM;
  return Math.max(0, Math.round(distanceKm * perKm));
}

export function loadRuns(): Run[] {
  const v = readJSON<Run[]>(RUNS_KEY, []);
  return Array.isArray(v) ? v : [];
}

export function saveRuns(runs: Run[]) {
  writeJSON(RUNS_KEY, runs);
}

/** Corrida em curso: gravada continuamente para não se perder se a app fechar. */
export function saveActiveRun(run: Partial<Run> | null) {
  writeJSON(ACTIVE_KEY, run);
}
export function loadActiveRun(): Partial<Run> | null {
  return readJSON<Partial<Run> | null>(ACTIVE_KEY, null);
}

/** Distância em metros entre duas coordenadas (Haversine). */
export function distanceMeters(a: Coord, b: Coord) {
  const R = 6371000;
  const dLat = ((b.latitude - a.latitude) * Math.PI) / 180;
  const dLon = ((b.longitude - a.longitude) * Math.PI) / 180;
  const h =
    Math.sin(dLat / 2) ** 2 +
    Math.cos((a.latitude * Math.PI) / 180) * Math.cos((b.latitude * Math.PI) / 180) * Math.sin(dLon / 2) ** 2;
  return 2 * R * Math.atan2(Math.sqrt(h), Math.sqrt(1 - h));
}

/** 3725 -> "1:02:05" ; 125 -> "2:05" */
export function formatDuration(totalSec: number) {
  const s = Math.max(0, Math.round(totalSec));
  const h = Math.floor(s / 3600);
  const m = Math.floor((s % 3600) / 60);
  const sec = s % 60;
  return h > 0
    ? `${h}:${String(m).padStart(2, '0')}:${String(sec).padStart(2, '0')}`
    : `${m}:${String(sec).padStart(2, '0')}`;
}

/** Segundos por km -> "5:03" (ou "--:--" se inválido). */
export function formatPace(secPerKm: number) {
  if (!isFinite(secPerKm) || secPerKm <= 0 || secPerKm > 3600) return '--:--';
  const s = Math.round(secPerKm);
  return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`;
}

export function avgPace(distanceKm: number, movingSec: number) {
  return distanceKm > 0.02 ? movingSec / distanceKm : 0;
}

/** Projeta o percurso real para um SVG (largura w, altura h, margem pad). */
export function routeToSvg(points: RunPoint[], w = 320, h = 180, pad = 16): [number, number][] {
  if (points.length < 2) return [];
  const lats = points.map((p) => p.latitude);
  const lngs = points.map((p) => p.longitude);
  const minLat = Math.min(...lats), maxLat = Math.max(...lats);
  const minLng = Math.min(...lngs), maxLng = Math.max(...lngs);
  const midLat = ((minLat + maxLat) / 2) * (Math.PI / 180);
  const spanX = Math.max((maxLng - minLng) * Math.cos(midLat), 1e-9);
  const spanY = Math.max(maxLat - minLat, 1e-9);
  const scale = Math.min((w - 2 * pad) / spanX, (h - 2 * pad) / spanY);
  const offX = (w - spanX * scale) / 2;
  const offY = (h - spanY * scale) / 2;
  return points.map((p) => [
    +(offX + (p.longitude - minLng) * Math.cos(midLat) * scale).toFixed(1),
    +(h - offY - (p.latitude - minLat) * scale).toFixed(1),
  ]);
}

/** Texto curto para o histórico: "Hoje às 18:20", "Ontem às 07:05", "12/11 às 09:30". */
export function formatRunDate(ms: number) {
  const d = new Date(ms);
  const hm = d.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' });
  const today = new Date();
  const startOf = (x: Date) => new Date(x.getFullYear(), x.getMonth(), x.getDate()).getTime();
  const diffDays = Math.round((startOf(today) - startOf(d)) / 86400000);
  if (diffDays === 0) return `Hoje às ${hm}`;
  if (diffDays === 1) return `Ontem às ${hm}`;
  return `${String(d.getDate()).padStart(2, '0')}/${String(d.getMonth() + 1).padStart(2, '0')} às ${hm}`;
}
