// Serviço de conversação com o Coach (mensagens privadas).
import type { FitPlanClient } from './client';

export type ChatRole = 'user' | 'coach';

export async function getOrCreateConversation(sb: FitPlanClient, userId: string) {
  const { data, error } = await sb
    .from('chat_conversations')
    .select('id')
    .eq('user_id', userId)
    .order('updated_at', { ascending: false })
    .limit(1)
    .maybeSingle();
  if (error) throw error;
  if (data) return data.id;
  const { data: created, error: e2 } = await sb.from('chat_conversations').insert({ user_id: userId }).select('id').single();
  if (e2) throw e2;
  return created.id;
}

export async function listMessages(sb: FitPlanClient, conversationId: string) {
  const { data, error } = await sb
    .from('chat_messages')
    .select('id, role, content, created_at')
    .eq('conversation_id', conversationId)
    .order('created_at');
  if (error) throw error;
  return data ?? [];
}

export async function addMessage(sb: FitPlanClient, conversationId: string, id: string, role: ChatRole, content: string, createdAt?: number) {
  const { error } = await sb.from('chat_messages').upsert(
    {
      id,
      conversation_id: conversationId,
      role,
      content: content.slice(0, 4000),
      created_at: createdAt ? new Date(createdAt).toISOString() : undefined,
    },
    { onConflict: 'id', ignoreDuplicates: true },
  );
  if (error) throw error;
}

export async function clearConversation(sb: FitPlanClient, conversationId: string) {
  const { error } = await sb.from('chat_messages').delete().eq('conversation_id', conversationId);
  if (error) throw error;
}
