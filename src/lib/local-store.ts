// Armazenamento local resiliente (localStorage com fallback em memória).
// Funciona na Web e dentro da WebView do componente DOM ('use dom').
// É usado como cache offline e para guardar a sessão do Supabase.

export type KeyValueStore = {
  getItem: (k: string) => string | null;
  setItem: (k: string, v: string) => void;
  removeItem: (k: string) => void;
  clear: () => void;
};

function createStore(): KeyValueStore {
  try {
    const ls = typeof window !== 'undefined' ? window.localStorage : null;
    if (ls) {
      const probe = '__ft_probe__';
      ls.setItem(probe, '1');
      ls.removeItem(probe);
      return ls;
    }
  } catch {}
  const mem = new Map<string, string>();
  return {
    getItem: (k) => (mem.has(k) ? (mem.get(k) as string) : null),
    setItem: (k, v) => { mem.set(k, String(v)); },
    removeItem: (k) => { mem.delete(k); },
    clear: () => { mem.clear(); },
  };
}

export const localStore: KeyValueStore = createStore();

export function readJSON<T>(key: string, fallback: T): T {
  try {
    const raw = localStore.getItem(key);
    if (raw === null) return fallback;
    const v = JSON.parse(raw);
    return (v ?? fallback) as T;
  } catch {
    return fallback;
  }
}

export function writeJSON(key: string, value: unknown) {
  try { localStore.setItem(key, JSON.stringify(value)); } catch {}
}

/** Remove apenas as chaves da aplicação (ft_*), preservando a sessão do Supabase (sb-*). */
export function clearAppCache() {
  try {
    const ls = typeof window !== 'undefined' ? window.localStorage : null;
    if (ls) {
      const keys: string[] = [];
      for (let i = 0; i < ls.length; i++) {
        const k = ls.key(i);
        if (k && k.startsWith('ft_')) keys.push(k);
      }
      keys.forEach((k) => ls.removeItem(k));
      return;
    }
  } catch {}
  localStore.clear();
}

/** UUID v4 que funciona também fora de contextos seguros (WebView em http na rede local). */
export function uuid(): string {
  const c: Crypto | undefined = typeof crypto !== 'undefined' ? crypto : undefined;
  if (c && typeof c.randomUUID === 'function') {
    try { return c.randomUUID(); } catch {}
  }
  const b = new Uint8Array(16);
  if (c && typeof c.getRandomValues === 'function') c.getRandomValues(b);
  else for (let i = 0; i < 16; i++) b[i] = Math.floor(Math.random() * 256);
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  const h = Array.from(b, (x) => x.toString(16).padStart(2, '0')).join('');
  return `${h.slice(0, 8)}-${h.slice(8, 12)}-${h.slice(12, 16)}-${h.slice(16, 20)}-${h.slice(20)}`;
}
