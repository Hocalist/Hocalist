BEGIN;
SET LOCAL lock_timeout = '5s';
CREATE TABLE hocalist.dashboard_saved_sellers (
  buyer_user_id uuid NOT NULL REFERENCES hocalist.profiles(id) ON DELETE CASCADE,
  seller_user_id uuid NOT NULL REFERENCES hocalist.profiles(id) ON DELETE CASCADE,
  saved_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (buyer_user_id, seller_user_id),
  CHECK (buyer_user_id <> seller_user_id)
);
ALTER TABLE hocalist.dashboard_saved_sellers ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON hocalist.dashboard_saved_sellers FROM PUBLIC, anon, authenticated, service_role;

-- Always derive the buyer from the authenticated session. Buying history is
-- resolved server-side, without exposing seller or other buyer records.
CREATE FUNCTION hocalist.dashboard_saved_seller_action(
  p_action text, p_offer uuid DEFAULT NULL, p_seller uuid DEFAULT NULL
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  buyer_id uuid := auth.uid();
  target_seller uuid;
BEGIN
  PERFORM hocalist.marketplace_assert_role(buyer_id, 'buyer');
  IF p_action = 'save' AND p_offer IS NOT NULL AND p_seller IS NULL THEN
    SELECT o.seller_user_id INTO target_seller FROM hocalist.offers o
      WHERE o.id = p_offer AND o.buyer_user_id = buyer_id AND o.status IN ('submitted', 'selected', 'completed');
    IF target_seller IS NULL OR target_seller = buyer_id THEN
      RAISE EXCEPTION 'offer_access_denied' USING ERRCODE = '42501';
    END IF;
    INSERT INTO hocalist.dashboard_saved_sellers (buyer_user_id, seller_user_id)
      VALUES (buyer_id, target_seller) ON CONFLICT DO NOTHING;
    RETURN jsonb_build_object('saved', true);
  ELSIF p_action = 'remove' AND p_seller IS NOT NULL AND p_offer IS NULL THEN
    DELETE FROM hocalist.dashboard_saved_sellers s
      WHERE s.buyer_user_id = buyer_id AND s.seller_user_id = p_seller;
    RETURN jsonb_build_object('saved', false);
  ELSIF p_action = 'list' AND p_offer IS NULL AND p_seller IS NULL THEN
    RETURN jsonb_build_object('items', coalesce((
      SELECT jsonb_agg(to_jsonb(item) ORDER BY item.saved_at DESC, item.id)
      FROM (
        SELECT s.seller_user_id AS id, m.id AS profile_id,
          coalesce(nullif(btrim(p.display_name), ''), 'Hocalist seller') AS name,
          p.image_media_id AS avatar, s.saved_at, latest.title AS last_purchase, latest.kind AS purchase_kind
        FROM hocalist.dashboard_saved_sellers s
        JOIN hocalist.memberships m ON m.user_id = s.seller_user_id AND m.role = 'seller' AND m.status = 'active'
        LEFT JOIN hocalist.role_profiles p ON p.membership_id = m.id
        LEFT JOIN LATERAL (
          SELECT r.title, r.kind FROM hocalist.sale_confirmations sale
          JOIN hocalist.requests r ON r.id = sale.request_id
          WHERE sale.buyer_user_id = buyer_id AND sale.seller_user_id = s.seller_user_id
          ORDER BY sale.confirmed_at DESC, sale.id LIMIT 1
        ) latest ON true
        WHERE s.buyer_user_id = buyer_id AND NOT EXISTS (
          SELECT 1 FROM hocalist.memberships disabled
          WHERE disabled.user_id = s.seller_user_id AND disabled.status IN ('restricted', 'disabled')
        )
        ORDER BY s.saved_at DESC, s.seller_user_id LIMIT 100
      ) item
    ), '[]'::jsonb));
  END IF;
  RAISE EXCEPTION 'invalid_action' USING ERRCODE = '22023';
END;
$$;
REVOKE ALL ON FUNCTION hocalist.dashboard_saved_seller_action(text, uuid, uuid) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION hocalist.dashboard_saved_seller_action(text, uuid, uuid) TO authenticated;
NOTIFY pgrst, 'reload schema';
COMMIT;
