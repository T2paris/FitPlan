// Configuração do cliente Supabase.
// Só usa a chave PUBLICÁVEL (sb_publishable_... ou anon). A segurança é garantida
// pelas políticas RLS na base de dados. Nunca colocar a service_role/secret key aqui.
import { createClient, type SupabaseClient } from '@supabase/supabase-js';

import { localStore } from '../local-store';
import type { Database } from './database.types';

export type FitPlanClient = SupabaseClient<Database>;

let client: FitPlanClient | null = null;
let configKey = '';

export type SupabaseConfig = { url?: string | null; key?: string | null };

export function isConfigured(cfg: SupabaseConfig) {
  return !!cfg.url && !!cfg.key && /^https?:\/\//.test(cfg.url);
}

/**
 * Cria (uma única vez) o cliente. A sessão é guardada no armazenamento local,
 * por isso persiste entre aberturas da app (Web e WebView do telemóvel).
 */
export function getSupabase(cfg: SupabaseConfig): FitPlanClient | null {
  if (!isConfigured(cfg)) return null;
  const k = `${cfg.url}|${cfg.key}`;
  if (client && configKey === k) return client;
  client = createClient<Database>(cfg.url as string, cfg.key as string, {
    auth: {
      storage: localStore,
      storageKey: 'sb-fitplan-auth',
      persistSession: true,
      autoRefreshToken: true,
      detectSessionInUrl: typeof window !== 'undefined',
    },
  });
  configKey = k;
  return client;
}

/** Erros de rede (sem ligação) devem ser repetidos; erros de dados não. */
export function isNetworkError(err: unknown) {
  if (!err) return false;
  const e = err as { code?: string; message?: string; name?: string };
  if (e.code && /^(2|4|P0|PGRST)/.test(e.code)) return false;
  const msg = `${e.name ?? ''} ${e.message ?? ''}`.toLowerCase();
  return /fetch|network|timeout|offline|load failed|abort/.test(msg) || !e.code;
}
