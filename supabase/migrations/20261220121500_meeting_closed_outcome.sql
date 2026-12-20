BEGIN;

-- Match the cancellation record used by the existing reason-aware action.
-- The private QA database may predate that action.
CREATE TABLE IF NOT EXISTS hocalist.meeting_cancellation_reasons (
  meeting_id uuid PRIMARY KEY REFERENCES hocalist.meetings(id),
  actor uuid NOT NULL,
  operation_key text NOT NULL,
  reason text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE hocalist.meeting_cancellation_reasons ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON hocalist.meeting_cancellation_reasons FROM PUBLIC, anon, authenticated;

-- Keep the existing projection, ownership, and authorization. Expose a short
-- outcome code to the two participants without returning internal reason text.
DO $migration$
DECLARE
  definition text := pg_get_functiondef('hocalist.meeting_json(uuid)'::regprocedure);
  anchor text := $anchor$'status', m.status,$anchor$;
  outcome_field text := $field$
    'cancellation_outcome', CASE WHEN m.status = 'cancelled'
        AND auth.uid() IN (m.buyer_user_id, m.seller_user_id) THEN (
      SELECT CASE
        WHEN c.reason = 'Other party didn''t show up' THEN 'no_show'
        WHEN c.reason = 'Buyer declined offer' AND m.accepted_revision_id IS NULL THEN 'declined'
        WHEN c.actor = m.buyer_user_id THEN 'buyer'
        WHEN c.actor = m.seller_user_id THEN 'seller'
      END
      FROM hocalist.meeting_cancellation_reasons c
      WHERE c.meeting_id = m.id AND c.actor IN (m.buyer_user_id, m.seller_user_id)
    ) END,$field$;
BEGIN
  IF position('cancellation_outcome' IN definition) > 0 THEN RETURN; END IF;
  IF position(anchor IN definition) = 0 THEN
    RAISE EXCEPTION 'Unexpected meeting_json definition';
  END IF;
  EXECUTE replace(definition, anchor, anchor || outcome_field);
END;
$migration$;

COMMIT;
