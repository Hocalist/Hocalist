import { record, type Row } from './marketplace-dashboard';
import { callRpc, type SiteConfig } from './website-session';
import { uuidHint } from './website-rules';

export async function dashboardBuyerHasReplied(config: SiteConfig, token: string, offer: Row, buyerId: string) {
  if (offer.buyer_user_id !== buyerId) return false;
  if (typeof offer.buyer_has_replied === 'boolean') return offer.buyer_has_replied;
  const conversation = uuidHint(offer.conversation_id);
  const offerId = uuidHint(offer.id);
  if (!conversation || !offerId) return false;

  // Older marketplace reads omit the reply flag. Use the existing participant-
  // scoped deal thread, including only messages for this exact offer.
  let cursor: string | null = null;
  for (let page = 0; page < 5; page++) {
    const response = await callRpc(config, token, 'chat_deal_messages', {
      p_conversation: conversation, p_offer: offerId, p_page_size: 50, p_before_message: cursor,
    });
    const data = response.ok ? record(response.data) : null;
    if (!data || !Array.isArray(data.items)) return false;
    if (data.items.some(value => {
      const message = record(value);
      return message?.conversation_id === conversation && message.offer_id === offerId &&
        message.sender_user_id === buyerId && (message.kind === 'text' || message.kind === 'attachment');
    })) return true;
    const next = uuidHint(data.next_cursor);
    if (!next || next === cursor) return false;
    cursor = next;
  }
  return false;
}
