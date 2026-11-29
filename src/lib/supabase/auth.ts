// Serviço de autenticação (Supabase Auth).
import type { AuthChangeEvent, Session } from '@supabase/supabase-js';

import type { FitPlanClient } from './client';

const msg = (e: { message?: string } | null) => {
  if (!e?.message) return 'Ocorreu um erro. Tenta novamente.';
  const m = e.message.toLowerCase();
  if (m.includes('invalid login')) return 'Email ou palavra-passe incorretos.';
  if (m.includes('email not confirmed')) return 'Confirma o teu email antes de entrar (verifica a caixa de correio).';
  if (m.includes('already registered') || m.includes('already been registered')) return 'Já existe uma conta com este email.';
  if (m.includes('password should be') || m.includes('weak')) return 'A palavra-passe tem de ter pelo menos 6 caracteres.';
  if (m.includes('rate limit') || m.includes('security purposes')) return 'Demasiadas tentativas. Aguarda um pouco e tenta de novo.';
  if (m.includes('fetch') || m.includes('network')) return 'Sem ligação à internet.';
  return e.message;
};

export type AuthResult = { ok: boolean; error?: string; needsConfirmation?: boolean };

export async function signUp(sb: FitPlanClient, email: string, password: string, displayName: string): Promise<AuthResult> {
  const { data, error } = await sb.auth.signUp({
    email: email.trim(),
    password,
    options: {
      data: { display_name: displayName.trim() || undefined },
      emailRedirectTo: typeof window !== 'undefined' ? window.location.origin : undefined,
    },
  });
  if (error) return { ok: false, error: msg(error) };
  return { ok: true, needsConfirmation: !data.session };
}

export async function signIn(sb: FitPlanClient, email: string, password: string): Promise<AuthResult> {
  const { error } = await sb.auth.signInWithPassword({ email: email.trim(), password });
  return error ? { ok: false, error: msg(error) } : { ok: true };
}

export async function signOut(sb: FitPlanClient) {
  await sb.auth.signOut();
}

export async function requestPasswordReset(sb: FitPlanClient, email: string): Promise<AuthResult> {
  const { error } = await sb.auth.resetPasswordForEmail(email.trim(), {
    redirectTo: typeof window !== 'undefined' ? window.location.origin : undefined,
  });
  return error ? { ok: false, error: msg(error) } : { ok: true };
}

export async function updatePassword(sb: FitPlanClient, password: string): Promise<AuthResult> {
  const { error } = await sb.auth.updateUser({ password });
  return error ? { ok: false, error: msg(error) } : { ok: true };
}

export async function getSession(sb: FitPlanClient): Promise<Session | null> {
  const { data } = await sb.auth.getSession();
  return data.session;
}

export function onAuthChange(sb: FitPlanClient, cb: (event: AuthChangeEvent, session: Session | null) => void) {
  const { data } = sb.auth.onAuthStateChange(cb);
  return () => data.subscription.unsubscribe();
}
