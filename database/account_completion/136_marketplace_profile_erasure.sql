-- Finalize marketplace-only erasure for the reviewed profile-only data set.
-- A case with content, media, safety records, or other unreviewed personal
-- records stays open for a manual erasure review. Financial rows are retained.
BEGIN;
SET LOCAL lock_timeout='5s';
SET LOCAL statement_timeout='30s';

ALTER TABLE hocalist.account_deletion_requests
  ADD COLUMN erased_at timestamptz,
  ADD COLUMN erased_by uuid,
  ADD CONSTRAINT deletion_erasure_receipt_shape CHECK (
    (erased_at IS NULL)=(erased_by IS NULL)
    AND (erased_at IS NULL OR approved_for_erasure_at IS NOT NULL)
  );

CREATE FUNCTION hocalist.account_erasure_needs_review(p_user uuid)
RETURNS boolean LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE
  entry record;
  has_data boolean;
BEGIN
  -- These data classes can contain third-party messages, media, evidence,
  -- addresses, or records needed for a dispute. Do not partially erase them
  -- and imply a complete deletion.
  FOR entry IN SELECT * FROM (VALUES
    ('requests','buyer_user_id'), ('offers','buyer_user_id'), ('offers','seller_user_id'),
    ('conversation_messages','sender_user_id'), ('store_listings','seller_user_id'),
    ('meetings','buyer_user_id'), ('meetings','seller_user_id'),
    ('meetup_safety_shares','owner_id'), ('trusted_meetup_alerts','owner_id'),
    ('meetup_sos_alerts','owner_id'), ('media_images','owner_user_id'),
    ('support_cases','reporter_id'), ('support_case_events','actor_id'),
    ('platform_admins','user_id'), ('verification_submissions','user_id'),
    ('account_restrictions','user_id'), ('paygo_payment_methods','user_id'),
    ('paygo_payment_setups','user_id'), ('trusted_meetup_recipients','user_id')
  ) AS checks(relation, owner_col)
  LOOP
    IF to_regclass('hocalist.'||entry.relation) IS NULL THEN CONTINUE; END IF;
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns
      WHERE table_schema='hocalist' AND table_name=entry.relation AND column_name=entry.owner_col) THEN
      RETURN true;
    END IF;
    EXECUTE format('SELECT EXISTS(SELECT 1 FROM hocalist.%I WHERE %I=$1)',entry.relation,entry.owner_col)
      INTO has_data USING p_user;
    IF has_data THEN RETURN true; END IF;
  END LOOP;
  -- Treat unexpected direct references to a profile or membership as manual
  -- work. Keep this list limited to handled records and financial lineage.
  FOR entry IN
    SELECT n.nspname AS schema_name,r.relname AS relation,a.attname AS owner_col,
      c.confrelid='hocalist.memberships'::regclass AS by_role
    FROM pg_catalog.pg_constraint c
    JOIN pg_catalog.pg_class r ON r.oid=c.conrelid
    JOIN pg_catalog.pg_namespace n ON n.oid=r.relnamespace
    JOIN pg_catalog.pg_attribute a ON a.attrelid=r.oid AND a.attnum=c.conkey[1]
    WHERE c.contype='f' AND c.confrelid IN ('hocalist.profiles'::regclass,'hocalist.memberships'::regclass)
      AND NOT (n.nspname='hocalist' AND r.relname IN (
        'memberships','role_profiles','role_profile_categories','profile_contacts',
        'account_deletion_requests','account_consents','account_exports','account_export_requests',
        'command_receipts','notification_preferences','notifications','push_devices','saved_items',
        'media_windows','meetup_vehicle_details','meetup_sos_preferences','trusted_meetup_settings_data',
        'trusted_meetup_lookup_budget','trusted_meetup_contacts','trusted_meetup_invite_history',
        'trusted_meetup_rollout','buyer_public_profile_consent','seller_profile_visibility_settings',
        'withdrawal_requests','buyer_rewards','credit_batches','credit_targets',
        'payment_reversals','seller_entitlements','stripe_live_billing_pilot',
        'stripe_live_billing_checkouts','stripe_live_billing_receipts','stripe_live_credit_payments',
        'stripe_test_customers','stripe_test_subscriptions','stripe_test_checkouts','native_test_topups'
      ))
  LOOP
    IF entry.by_role THEN
      EXECUTE format('SELECT EXISTS (SELECT 1 FROM %I.%I WHERE %I IN
        (SELECT id FROM hocalist.memberships WHERE user_id=$1))',
        entry.schema_name,entry.relation,entry.owner_col) INTO has_data USING p_user;
    ELSE
      EXECUTE format('SELECT EXISTS (SELECT 1 FROM %I.%I WHERE %I=$1)',
        entry.schema_name,entry.relation,entry.owner_col) INTO has_data USING p_user;
    END IF;
    IF has_data THEN RETURN true; END IF;
  END LOOP;
  RETURN false;
END $$;

CREATE FUNCTION hocalist.admin_deletion_erase_profile(p_request uuid,p_expected_revision bigint)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE
  actor uuid := auth.uid();
  target uuid;
  request hocalist.account_deletion_requests%ROWTYPE;
  entry record;
BEGIN
  PERFORM hocalist.marketplace_assert_admin(actor);
  IF auth.jwt()->>'aal' IS DISTINCT FROM 'aal2' THEN
    RAISE EXCEPTION 'admin_mfa_required' USING ERRCODE='42501';
  END IF;
  SELECT user_id INTO STRICT target FROM hocalist.account_deletion_requests WHERE id=p_request;
  IF target=actor THEN RAISE EXCEPTION 'self_erasure_denied' USING ERRCODE='42501'; END IF;
  PERFORM pg_advisory_xact_lock(hashtextextended('hocalist:account_deletion:'||target::text,0));
  PERFORM pg_advisory_xact_lock(hashtextextended('hocalist:reward_ledger:'||target::text,902));
  PERFORM 1 FROM hocalist.profiles WHERE id=target FOR UPDATE;
  SELECT * INTO STRICT request FROM hocalist.account_deletion_requests WHERE id=p_request FOR UPDATE;
  IF request.erased_at IS NOT NULL THEN RETURN jsonb_build_object('result','erased'); END IF;
  IF request.status='cancelled' THEN RETURN jsonb_build_object('result','cancelled'); END IF;
  IF request.approved_for_erasure_at IS NULL OR request.revision IS DISTINCT FROM p_expected_revision
    THEN RETURN jsonb_build_object('result','stale'); END IF;

  IF hocalist.account_deletion_current_holds(target,request.renewals_stopped_at IS NOT NULL)<>'[]'::jsonb
    THEN RETURN jsonb_build_object('result','blocked'); END IF;
  IF hocalist.account_erasure_needs_review(target)
    THEN RETURN jsonb_build_object('result','manual_review'); END IF;

  -- The disabled role records keep the shared Auth user from re-opening the
  -- marketplace account. IDs needed to preserve financial lineage stay.
  INSERT INTO hocalist.memberships(user_id,role,status)
    VALUES(target,'buyer','disabled'),(target,'seller','disabled')
  ON CONFLICT(user_id,role) DO UPDATE SET status='disabled',
    revision=memberships.revision+1,updated_at=now();

  IF to_regclass('hocalist.push_deliveries') IS NOT NULL THEN
    DELETE FROM hocalist.push_deliveries d
      WHERE EXISTS(SELECT 1 FROM hocalist.push_devices p WHERE p.id=d.device_id AND p.user_id=target)
         OR EXISTS(SELECT 1 FROM hocalist.notifications n WHERE n.id=d.notification_id AND n.user_id=target);
  END IF;
  FOR entry IN SELECT * FROM (VALUES
    ('saved_items','user_id',false),
    ('role_profile_categories','membership_id',true),
    ('role_profiles','membership_id',true),
    ('profile_contacts','user_id',false),
    ('account_exports','user_id',false),
    ('account_export_requests','user_id',false),
    ('account_consents','user_id',false),
    ('push_devices','user_id',false),
    ('notifications','user_id',false),
    ('notification_preferences','user_id',false),
    ('media_windows','user_id',false),
    ('meetup_vehicle_details','user_id',false),
    ('meetup_sos_preferences','owner_id',false),
    ('trusted_meetup_contacts','owner_id',false),
    ('trusted_meetup_contacts','contact_id',false),
    ('trusted_meetup_invite_history','owner_id',false),
    ('trusted_meetup_invite_history','contact_id',false),
    ('trusted_meetup_settings_data','user_id',false),
    ('trusted_meetup_lookup_budget','user_id',false),
    ('trusted_meetup_rollout','user_id',false),
    ('buyer_public_profile_consent','user_id',false),
    ('seller_profile_visibility_settings','user_id',false)
  ) AS cleanup(relation,owner_col,by_role)
  LOOP
    IF to_regclass('hocalist.'||entry.relation) IS NULL THEN CONTINUE; END IF;
    IF entry.by_role THEN
      EXECUTE format('DELETE FROM hocalist.%I WHERE %I IN (SELECT id FROM hocalist.memberships WHERE user_id=$1)',
        entry.relation,entry.owner_col) USING target;
    ELSE
      EXECUTE format('DELETE FROM hocalist.%I WHERE %I=$1',entry.relation,entry.owner_col) USING target;
    END IF;
  END LOOP;
  DELETE FROM hocalist.command_receipts WHERE user_id=target AND
    (operation IN ('onboard','profile.update','contact.update')
      OR operation LIKE 'export.%' OR operation LIKE 'consent.%');
  UPDATE hocalist.profiles SET full_name=NULL,avatar_url=NULL,
    onboarding_status='pending',updated_at=now() WHERE id=target;
  UPDATE hocalist.account_deletion_requests SET erased_at=now(),erased_by=actor,revision=revision+1
    WHERE id=p_request;
  RETURN jsonb_build_object('result','erased');
END $$;

CREATE FUNCTION hocalist.account_erasure_protect_receipt()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
  IF OLD.erased_at IS NOT NULL THEN
    RAISE EXCEPTION 'account_erasure_already_completed' USING ERRCODE='42501';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER account_erasure_protect_receipt BEFORE UPDATE ON hocalist.account_deletion_requests
  FOR EACH ROW EXECUTE FUNCTION hocalist.account_erasure_protect_receipt();

CREATE FUNCTION hocalist.account_erasure_prevent_reactivation()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
  IF NEW.status<>'disabled' AND EXISTS(
    SELECT 1 FROM hocalist.account_deletion_requests WHERE user_id=NEW.user_id AND erased_at IS NOT NULL
  ) THEN
    RAISE EXCEPTION 'marketplace_account_erased' USING ERRCODE='42501';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER account_erasure_prevent_reactivation BEFORE INSERT OR UPDATE ON hocalist.memberships
  FOR EACH ROW EXECUTE FUNCTION hocalist.account_erasure_prevent_reactivation();

REVOKE ALL ON FUNCTION hocalist.account_erasure_needs_review(uuid),
  hocalist.account_erasure_protect_receipt(),hocalist.account_erasure_prevent_reactivation(),
  hocalist.admin_deletion_erase_profile(uuid,bigint)
  FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION hocalist.admin_deletion_erase_profile(uuid,bigint) TO authenticated;

CREATE OR REPLACE FUNCTION hocalist.admin_deletion_queue(p_after uuid DEFAULT NULL, p_include_cancelled boolean DEFAULT false)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE
  anchor_time timestamptz;
  result jsonb;
BEGIN
  PERFORM hocalist.marketplace_assert_admin(auth.uid());
  IF auth.jwt()->>'aal' IS DISTINCT FROM 'aal2' THEN
    RAISE EXCEPTION 'admin_mfa_required' USING ERRCODE='42501';
  END IF;
  IF p_after IS NOT NULL THEN
    SELECT requested_at INTO STRICT anchor_time FROM hocalist.account_deletion_requests WHERE id=p_after;
  END IF;

  WITH page AS MATERIALIZED (
    SELECT d.* FROM hocalist.account_deletion_requests d
    WHERE (p_include_cancelled OR d.status <> 'cancelled')
      AND (p_after IS NULL OR (d.requested_at,d.id)<(anchor_time,p_after))
    ORDER BY d.requested_at DESC,d.id DESC LIMIT 51
  ), visible AS (
    SELECT p.*,
      CASE WHEN p.status='cancelled' OR p.erased_at IS NOT NULL THEN '[]'::jsonb ELSE
        hocalist.account_deletion_current_holds(p.user_id,p.renewals_stopped_at IS NOT NULL)
      END AS current_holds
    FROM page p ORDER BY p.requested_at DESC,p.id DESC LIMIT 50
  )
  SELECT jsonb_build_object(
    'rows',coalesce(jsonb_agg(jsonb_build_object(
      'id',v.id,'user_id',v.user_id,'revision',v.revision,
      'requested_at',v.requested_at,'cancelled_at',v.cancelled_at,
      'renewals_stopped_at',v.renewals_stopped_at,'approved_at',v.approved_for_erasure_at,'erased_at',v.erased_at,
      'holds',v.current_holds,
      'state',CASE
        WHEN v.erased_at IS NOT NULL THEN 'erased'
        WHEN v.status='cancelled' THEN 'cancelled'
        WHEN v.current_holds<>'[]'::jsonb THEN 'blocked'
        WHEN v.approved_for_erasure_at IS NOT NULL AND hocalist.account_erasure_needs_review(v.user_id) THEN 'manual_review'
        WHEN v.approved_for_erasure_at IS NOT NULL THEN 'approved'
        ELSE 'ready'
      END
    ) ORDER BY v.requested_at DESC,v.id DESC),'[]'::jsonb),
    'next_cursor',CASE WHEN (SELECT count(*) FROM page)>50 THEN
      (SELECT id FROM visible ORDER BY requested_at ASC,id ASC LIMIT 1) END
  ) INTO result FROM visible v;
  RETURN result;
END $$;

-- A signed-in account can learn only whether its own marketplace profile was erased.
CREATE OR REPLACE FUNCTION hocalist.account_marketplace_profile_erased()
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
  SELECT EXISTS (SELECT 1 FROM hocalist.account_deletion_requests
    WHERE user_id=auth.uid() AND erased_at IS NOT NULL);
$$;
REVOKE ALL ON FUNCTION hocalist.account_marketplace_profile_erased() FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION hocalist.account_marketplace_profile_erased() TO authenticated;

COMMIT;
