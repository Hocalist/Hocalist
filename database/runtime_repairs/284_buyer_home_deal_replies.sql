BEGIN;

-- Keep the current offer fields and the existing participant access rules.
DO $patch$
DECLARE
  definition text := pg_get_functiondef('hocalist.marketplace_offer_json(uuid)'::regprocedure);
  anchor constant text := $sql$'conversation_id', o.conversation_id,$sql$;
BEGIN
  IF strpos(definition, '''buyer_has_replied''') > 0 THEN
    RETURN;
  END IF;
  IF strpos(definition, anchor) = 0 THEN
    RAISE EXCEPTION 'Unexpected offer projection';
  END IF;
  EXECUTE replace(definition, anchor, $sql$
    'conversation_id', o.conversation_id,
    'buyer_has_replied', CASE WHEN auth.uid() = o.buyer_user_id THEN EXISTS (
      SELECT 1
      FROM hocalist.conversation_messages m
      WHERE m.conversation_id = o.conversation_id
        AND m.offer_id = o.id
        AND m.sender_user_id = o.buyer_user_id
        AND m.kind <> 'system_notice'
    ) ELSE false END,
  $sql$);
END
$patch$;

COMMIT;
