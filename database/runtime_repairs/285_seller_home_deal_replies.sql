BEGIN;

-- The seller may see the reply flag for the seller's own offer.
-- Keep the existing per-offer message filter and projection permissions.
DO $patch$
DECLARE
  definition text := pg_get_functiondef('hocalist.marketplace_offer_json(uuid)'::regprocedure);
  previous constant text := $sql$'buyer_has_replied', CASE WHEN auth.uid() = o.buyer_user_id THEN EXISTS ($sql$;
  participant constant text := $sql$'buyer_has_replied', CASE WHEN auth.uid() IN (o.buyer_user_id, o.seller_user_id) THEN EXISTS ($sql$;
  anchor constant text := $sql$'conversation_id', o.conversation_id,$sql$;
BEGIN
  IF strpos(definition, participant) = 0 THEN
    IF strpos(definition, previous) = 0 THEN
      RAISE EXCEPTION 'Expected the buyer home reply projection before enabling seller deal cards';
    END IF;
    definition := replace(definition, previous, participant);
  END IF;
  -- Older QA schemas omit the linked request title from the offer summary.
  IF strpos(definition, '''request_title''') = 0 THEN
    IF strpos(definition, anchor) = 0 THEN
      RAISE EXCEPTION 'Unexpected offer projection while adding the request title';
    END IF;
    definition := replace(definition, anchor, $sql$
      'conversation_id', o.conversation_id,
      'request_title', CASE WHEN auth.uid() IN (o.buyer_user_id, o.seller_user_id) THEN (
        SELECT r.title FROM hocalist.requests r WHERE r.id = o.request_id
      ) END,
    $sql$);
  END IF;
  EXECUTE definition;
END
$patch$;

COMMIT;
