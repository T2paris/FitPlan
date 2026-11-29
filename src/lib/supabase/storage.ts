// Serviço de Storage: avatares em avatars/<user_id>/avatar.<ext> (bucket privado).
// Ainda não existe ecrã para carregar a foto; o serviço fica pronto para uso futuro.
import type { FitPlanClient } from './client';

const BUCKET = 'avatars';

export async function uploadAvatar(sb: FitPlanClient, userId: string, file: Blob, contentType: 'image/jpeg' | 'image/png' | 'image/webp') {
  const ext = contentType.split('/')[1].replace('jpeg', 'jpg');
  const path = `${userId}/avatar.${ext}`;
  const { error } = await sb.storage.from(BUCKET).upload(path, file, { contentType, upsert: true });
  if (error) throw error;
  const { error: e2 } = await sb.from('profiles').update({ avatar_path: path }).eq('id', userId);
  if (e2) throw e2;
  return path;
}

/** URL temporária (1 hora) para mostrar o avatar. */
export async function getAvatarUrl(sb: FitPlanClient, path: string, expiresIn = 3600) {
  const { data, error } = await sb.storage.from(BUCKET).createSignedUrl(path, expiresIn);
  if (error) throw error;
  return data.signedUrl;
}

export async function removeAvatar(sb: FitPlanClient, userId: string, path: string) {
  const { error } = await sb.storage.from(BUCKET).remove([path]);
  if (error) throw error;
  await sb.from('profiles').update({ avatar_path: null }).eq('id', userId);
}
