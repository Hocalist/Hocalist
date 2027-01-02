import type { DashboardRole } from './marketplace-dashboard';

const allowed = new Set([
  'member_avatar', 'saved_places','marketplace_my_offers','marketplace_my_requests',
  'marketplace_request_offers','marketplace_offer','marketplace_request','marketplace_catalogue',
  'marketplace_timezones','marketplace_locations',
  'meeting_list','meeting_detail','commercial_sale_history','commercial_sale_detail','commercial_reward_wallet','account_entitlement',
  'account_health_status','verification_status','commercial_request_potential_reward','commercial_deal_summary',
  'chat_deals','notification_mark_read','notification_mark_all_read','notification_preferences','notification_preferences_update',
  'hocatrends_trends','hocatrends_topic_sellers','hocatrends_winners','notification_inbox',
  'chat_inbox','chat_conversation','chat_messages','chat_deal_messages','chat_deal_unread_counts',
  'support_reasons','support_list','support_command','seller_conduct_report','chat_report_and_block',
  'chat_send','chat_deal_send','chat_deal_mark_read','chat_mark_read','chat_block_state','chat_block','chat_unblock','chat_search','chat_search_inbox',
  'chat_enquiries','chat_enquiry_messages','chat_enquiry_mark_read','chat_enquiry_send',
  'community_feed_at','community_thread_at','community_publish_at','community_publish_checked_at',
  'community_like_at','community_post_preference_at','community_my_posts_at','community_saved_at','community_replies_at',
  'community_set_takeaway_at','community_delete_post','community_edit_post','community_report_post_at',
  'community_report_reply_at','community_hide_at','community_photo_index_at'
]);

export function permittedMobileOperation(role: DashboardRole, name: string, args: Record<string, unknown>) {
  if (name === 'support_list') return args.p_admin === false;
  if (name === 'support_command') return args.p_operation === 'create';
  if (name === 'seller_conduct_report') return role === 'buyer';
  if (name === 'saved_places') return ['list','save','remove'].includes(String(args.p_action));
  if (name === 'invoice_preview') return args.p_action === 'payment_states';
  if (['seller_customers','seller_customer_save','seller_customer_insights','seller_lead_insights',
    'commercial_credit_wallet','seller_chat_funding','marketplace_my_store_listings','marketplace_seller_leads',
    'marketplace_recommended_leads','marketplace_seller_outcomes','seller_home_summary',
    'hocatrends_listing_preference'].includes(name)) return role === 'seller';
  if (['marketplace_saved_items','marketplace_saved_set','marketplace_store_listing',
    'buyer_decline_offer','meeting_accept_offer'].includes(name)) return role === 'buyer';
  if (name === 'store_buyer_action') return role === 'buyer' &&
    ['report_seller','report_listing'].includes(String(args.p_action));
  if (name === 'marketplace_command') return role === 'buyer' &&
    ['request.create','request.update','request.close','offer.select','conversation.open_offer'].includes(String(args.p_operation));
  return allowed.has(name);
}

