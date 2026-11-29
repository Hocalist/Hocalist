ALTER TABLE hocalist.stripe_live_billing_checkouts
  ADD COLUMN channel text NOT NULL DEFAULT 'hosted',
  ADD COLUMN native_payment_intent_id text UNIQUE,
  ADD COLUMN native_subscription_id text UNIQUE,
  ADD CONSTRAINT stripe_live_checkout_channel_check CHECK (
    (channel = 'hosted' AND native_payment_intent_id IS NULL AND native_subscription_id IS NULL) OR
    (channel = 'native' AND kind = 'credit_deposit' AND stripe_session_id IS NULL AND
      native_subscription_id IS NULL AND
      (native_payment_intent_id IS NULL OR native_payment_intent_id ~ '^pi_[A-Za-z0-9]+$')) OR
    (channel = 'native' AND kind = 'subscription' AND stripe_session_id IS NULL AND
      native_payment_intent_id IS NULL AND
      (native_subscription_id IS NULL OR native_subscription_id ~ '^sub_[A-Za-z0-9]+$'))
  );

CREATE OR REPLACE FUNCTION hocalist.stripe_live_begin_checkout(p_user uuid, p_key uuid, p_kind text, p_plan text, p_amount bigint, p_option uuid, p_channel text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  access jsonb;
  requested_amount bigint;
  initial_fee bigint;
  winning_fee bigint;
  rate_version text;
  checkout hocalist.stripe_live_billing_checkouts%ROWTYPE;
  selected_option uuid := p_option;
BEGIN
  IF p_channel IS NULL OR p_channel NOT IN ('hosted', 'native') THEN
    RAISE EXCEPTION 'invalid_option_or_key';
  END IF;
  PERFORM 1 FROM hocalist.stripe_live_billing_pilot WHERE user_id = p_user FOR UPDATE;
  access := hocalist.stripe_live_pilot_access(p_user);
  IF hocalist.stripe_live_checkout_paused(p_user) THEN RAISE EXCEPTION 'billing_access_denied'; END IF;
  IF access->>'marketplace_enabled' IS DISTINCT FROM 'true' THEN RAISE EXCEPTION 'billing_access_denied'; END IF;
  IF access->>'payment_review' IS DISTINCT FROM 'false' THEN RAISE EXCEPTION 'billing_review_required'; END IF;
  UPDATE hocalist.stripe_live_billing_checkouts SET state='expired'
  WHERE user_id=p_user AND channel='native' AND kind='subscription' AND state='creating' AND expires_at <= now();
  IF p_kind = 'subscription' AND p_amount IS NULL AND p_option IS NULL THEN
    requested_amount := CASE p_plan WHEN 'pro' THEN 1500 WHEN 'elite' THEN 3000 END;
  ELSIF p_kind = 'credit_deposit' AND p_plan IS NULL THEN
    IF p_option IS NULL THEN
      SELECT p_amount, r.initial_minor, r.winning_minor, 'standard:' || r.plan_code || ':' || r.revision::text
      INTO requested_amount, initial_fee, winning_fee, rate_version
      FROM hocalist.standard_wallet_policy w
      JOIN hocalist.paygo_plan_rates r ON r.plan_code = hocalist.marketplace_seller_plan(p_user)
      WHERE w.singleton AND w.enabled AND p_amount BETWEEN w.minimum_minor AND w.maximum_minor;
      IF requested_amount IS NOT NULL AND p_channel = 'native' THEN
        SELECT o.id, o.initial_fee_minor, o.winning_total_minor, o.rate_version
        INTO selected_option, initial_fee, winning_fee, rate_version
        FROM hocalist.credit_deposit_options_for_user(p_user) o
        WHERE o.active AND o.amount_minor <= requested_amount
        ORDER BY o.amount_minor DESC, o.id LIMIT 1;
        IF NOT FOUND THEN
          SELECT r.initial_minor, r.winning_minor, 'standard:' || r.plan_code || ':' || r.revision::text
          INTO initial_fee, winning_fee, rate_version
          FROM hocalist.paygo_plan_rates r WHERE r.plan_code = hocalist.marketplace_seller_plan(p_user);
        END IF;
      END IF;
    ELSIF p_amount IS NULL THEN
      SELECT o.amount_minor, o.initial_fee_minor, o.winning_total_minor, o.rate_version
      INTO requested_amount, initial_fee, winning_fee, rate_version
      FROM hocalist.credit_deposit_options_for_user(p_user) o WHERE o.id = p_option AND o.active;
    END IF;
  END IF;
  IF p_key IS NULL OR requested_amount IS NULL THEN RAISE EXCEPTION 'invalid_option_or_key'; END IF;

  SELECT * INTO checkout FROM hocalist.stripe_live_billing_checkouts
  WHERE user_id = p_user AND (request_key = p_key OR (
    state IN ('creating', 'open') AND channel = p_channel AND kind = p_kind AND plan_code IS NOT DISTINCT FROM p_plan
    AND option_id IS NOT DISTINCT FROM selected_option AND amount_minor = requested_amount))
  ORDER BY (request_key = p_key) DESC LIMIT 1;
  IF FOUND THEN
    IF (checkout.kind, checkout.plan_code, checkout.amount_minor, checkout.option_id, checkout.channel)
        IS DISTINCT FROM (p_kind, p_plan, requested_amount, selected_option, p_channel) THEN
      RAISE EXCEPTION 'idempotency_conflict';
    END IF;
    IF checkout.state NOT IN ('creating', 'open') THEN RAISE EXCEPTION 'checkout_closed'; END IF;
  ELSE
    IF EXISTS (SELECT 1 FROM hocalist.stripe_live_billing_checkouts
        WHERE user_id = p_user AND state IN ('creating', 'open', 'review')) THEN
      RAISE EXCEPTION 'checkout_pending';
    END IF;
    INSERT INTO hocalist.stripe_live_billing_checkouts
      (user_id, request_key, membership_id, kind, plan_code, amount_minor, option_id, channel,
       credit_initial_minor, credit_winning_minor, credit_rate_version)
    VALUES (p_user, p_key, (access->>'membership_id')::uuid, p_kind, p_plan, requested_amount, selected_option, p_channel,
            initial_fee, winning_fee, rate_version)
    RETURNING * INTO checkout;
  END IF;
  RETURN jsonb_build_object('checkout_id', checkout.id, 'membership_id', checkout.membership_id,
    'customer_id', access->>'customer_id', 'amount_minor', checkout.amount_minor,
    'session_id', checkout.stripe_session_id, 'native_payment_intent_id', checkout.native_payment_intent_id,
    'native_subscription_id', checkout.native_subscription_id, 'trial_days', checkout.trial_days,
    'expires_at', floor(extract(epoch FROM checkout.expires_at)));
END;
$function$;

CREATE OR REPLACE FUNCTION hocalist.stripe_live_begin_checkout(p_user uuid, p_key uuid, p_kind text, p_plan text, p_amount bigint, p_option uuid)
 RETURNS jsonb
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
  SELECT hocalist.stripe_live_begin_checkout(p_user, p_key, p_kind, p_plan, p_amount, p_option, 'hosted');
$function$;

CREATE OR REPLACE FUNCTION hocalist.stripe_live_bind_native_credit(
  p_user uuid, p_checkout uuid, p_customer text, p_intent text
)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
BEGIN
  PERFORM 1 FROM hocalist.stripe_live_billing_pilot WHERE user_id = p_user FOR UPDATE;
  PERFORM hocalist.stripe_live_pilot_access(p_user);
  IF p_customer IS NULL OR p_customer !~ '^cus_[A-Za-z0-9]+$' OR p_intent IS NULL OR p_intent !~ '^pi_[A-Za-z0-9]+$' THEN
    RAISE EXCEPTION 'invalid_reference';
  END IF;
  UPDATE hocalist.stripe_live_billing_pilot SET stripe_customer_id = p_customer
  WHERE user_id = p_user AND (stripe_customer_id IS NULL OR stripe_customer_id = p_customer);
  IF NOT FOUND THEN RAISE EXCEPTION 'customer_conflict'; END IF;
  UPDATE hocalist.stripe_live_billing_checkouts
  SET native_payment_intent_id = p_intent,
      state = CASE WHEN state = 'creating' THEN 'open' ELSE state END
  WHERE id = p_checkout AND user_id = p_user AND channel = 'native' AND state IN ('creating', 'open', 'settled')
    AND (native_payment_intent_id IS NULL OR native_payment_intent_id = p_intent);
  IF NOT FOUND THEN RAISE EXCEPTION 'checkout_association_missing'; END IF;
END;
$function$;

REVOKE ALL ON FUNCTION hocalist.stripe_live_begin_checkout(uuid, uuid, text, text, bigint, uuid, text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION hocalist.stripe_live_begin_checkout(uuid, uuid, text, text, bigint, uuid, text) TO service_role;
REVOKE ALL ON FUNCTION hocalist.stripe_live_bind_native_credit(uuid, uuid, text, text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION hocalist.stripe_live_bind_native_credit(uuid, uuid, text, text) TO service_role;

CREATE OR REPLACE FUNCTION hocalist.stripe_live_native_credit_status(p_user uuid, p_intent text)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  SELECT jsonb_build_object('intent_id', c.native_payment_intent_id, 'checkout_id', c.id,
    'membership_id', c.membership_id, 'amount_minor', c.amount_minor, 'state', c.state,
    'credited', p.wallet_batch_id IS NOT NULL)
  FROM hocalist.stripe_live_billing_checkouts c
  LEFT JOIN hocalist.stripe_live_credit_payments p ON p.checkout_id = c.id
  WHERE c.user_id = p_user AND c.channel = 'native' AND c.native_payment_intent_id = p_intent;
$function$;

CREATE OR REPLACE FUNCTION hocalist.stripe_live_close_native_credit(p_user uuid, p_intent text)
 RETURNS void
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
  UPDATE hocalist.stripe_live_billing_checkouts SET state = 'expired'
  WHERE user_id = p_user AND channel = 'native' AND native_payment_intent_id = p_intent AND state = 'open';
$function$;

REVOKE ALL ON FUNCTION hocalist.stripe_live_native_credit_status(uuid, text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION hocalist.stripe_live_native_credit_status(uuid, text) TO service_role;
REVOKE ALL ON FUNCTION hocalist.stripe_live_close_native_credit(uuid, text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION hocalist.stripe_live_close_native_credit(uuid, text) TO service_role;

CREATE OR REPLACE FUNCTION hocalist.stripe_live_bind_native_subscription(
  p_user uuid, p_checkout uuid, p_customer text, p_subscription text
)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
BEGIN
  PERFORM 1 FROM hocalist.stripe_live_billing_pilot WHERE user_id = p_user FOR UPDATE;
  PERFORM hocalist.stripe_live_pilot_access(p_user);
  IF p_customer IS NULL OR p_customer !~ '^cus_[A-Za-z0-9]+$' OR
      (p_subscription IS NOT NULL AND p_subscription !~ '^sub_[A-Za-z0-9]+$') THEN
    RAISE EXCEPTION 'invalid_reference';
  END IF;
  UPDATE hocalist.stripe_live_billing_pilot SET stripe_customer_id = p_customer
  WHERE user_id = p_user AND (stripe_customer_id IS NULL OR stripe_customer_id = p_customer);
  IF NOT FOUND THEN RAISE EXCEPTION 'customer_conflict'; END IF;
  UPDATE hocalist.stripe_live_billing_checkouts
  SET native_subscription_id = coalesce(p_subscription, native_subscription_id),
      state = CASE WHEN p_subscription IS NOT NULL AND state = 'creating' THEN 'open' ELSE state END
  WHERE id = p_checkout AND user_id = p_user AND channel = 'native' AND kind = 'subscription'
    AND state IN ('creating', 'open', 'settled')
    AND (p_subscription IS NULL OR native_subscription_id IS NULL OR native_subscription_id = p_subscription);
  IF NOT FOUND THEN RAISE EXCEPTION 'checkout_association_missing'; END IF;
END;
$function$;

REVOKE ALL ON FUNCTION hocalist.stripe_live_bind_native_subscription(uuid, uuid, text, text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION hocalist.stripe_live_bind_native_subscription(uuid, uuid, text, text) TO service_role;

CREATE OR REPLACE FUNCTION hocalist.stripe_live_native_subscription_checkout(p_user uuid, p_checkout uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  SELECT jsonb_build_object('checkout_id', c.id, 'membership_id', c.membership_id,
    'amount_minor', c.amount_minor, 'plan_code', c.plan_code, 'price_id', c.stripe_price_id,
    'trial_days', c.trial_days, 'subscription_id', c.native_subscription_id,
    'expires_at', floor(extract(epoch FROM c.expires_at)))
  FROM hocalist.stripe_live_billing_checkouts c
  WHERE c.user_id = p_user AND c.id = p_checkout AND c.channel = 'native' AND c.kind = 'subscription'
    AND c.state IN ('creating', 'open', 'settled');
$function$;

REVOKE ALL ON FUNCTION hocalist.stripe_live_native_subscription_checkout(uuid, uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION hocalist.stripe_live_native_subscription_checkout(uuid, uuid) TO service_role;

CREATE OR REPLACE FUNCTION hocalist.stripe_live_close_unsubmitted_subscription(p_user uuid, p_checkout uuid)
 RETURNS void
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
  UPDATE hocalist.stripe_live_billing_checkouts SET state='expired'
  WHERE user_id=p_user AND id=p_checkout AND channel='native' AND kind='subscription' AND state='creating';
$function$;

CREATE OR REPLACE FUNCTION hocalist.stripe_live_claim_native_subscription(p_user uuid, p_checkout uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
BEGIN
  UPDATE hocalist.stripe_live_billing_checkouts SET state='open'
  WHERE user_id=p_user AND id=p_checkout AND channel='native' AND kind='subscription'
    AND state IN ('creating','open') AND native_subscription_id IS NULL AND expires_at > now();
  IF NOT FOUND THEN RAISE EXCEPTION 'checkout_closed'; END IF;
END;
$function$;

REVOKE ALL ON FUNCTION hocalist.stripe_live_close_unsubmitted_subscription(uuid, uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION hocalist.stripe_live_close_unsubmitted_subscription(uuid, uuid) TO service_role;
REVOKE ALL ON FUNCTION hocalist.stripe_live_claim_native_subscription(uuid, uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION hocalist.stripe_live_claim_native_subscription(uuid, uuid) TO service_role;

CREATE OR REPLACE FUNCTION hocalist.stripe_live_record_receipt(p_event text, p_lease uuid, p_state text, p_checkout uuid, p_snapshot jsonb)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  receipt hocalist.stripe_live_billing_receipts%ROWTYPE;
  checkout hocalist.stripe_live_billing_checkouts%ROWTYPE;
  confirmed_plan text;
BEGIN
  SELECT * INTO STRICT receipt FROM hocalist.stripe_live_billing_receipts WHERE stripe_event_id = p_event;
  PERFORM 1 FROM hocalist.stripe_live_billing_pilot WHERE user_id = receipt.user_id
    AND verification_id = p_lease AND verification_until >= now() FOR UPDATE;
  IF NOT FOUND OR receipt.handled_at IS NOT NULL THEN RAISE EXCEPTION 'receipt_lease_lost'; END IF;
  IF p_state IS NULL OR p_state NOT IN ('verified', 'ignored', 'review', 'retry') THEN RAISE EXCEPTION 'invalid_receipt_state'; END IF;
  IF p_state = 'verified' THEN
    SELECT * INTO STRICT checkout FROM hocalist.stripe_live_billing_checkouts
    WHERE id = p_checkout AND user_id = receipt.user_id AND state IN ('open', 'settled') FOR UPDATE;
    IF checkout.kind = 'credit_deposit' THEN
      IF (p_snapshot->>'amount_minor')::bigint IS DISTINCT FROM checkout.amount_minor
         OR p_snapshot->>'charge_id' IS NULL OR p_snapshot->>'payment_intent_id' IS NULL THEN
        RAISE EXCEPTION 'amount_mismatch';
      END IF;
      INSERT INTO hocalist.stripe_live_credit_payments (checkout_id, payment_intent_id, charge_id, amount_minor)
      VALUES (checkout.id, p_snapshot->>'payment_intent_id', p_snapshot->>'charge_id', checkout.amount_minor)
      ON CONFLICT (checkout_id) DO NOTHING;
      IF NOT EXISTS (SELECT 1 FROM hocalist.stripe_live_credit_payments WHERE checkout_id = checkout.id
          AND payment_intent_id = p_snapshot->>'payment_intent_id' AND charge_id = p_snapshot->>'charge_id') THEN
        RAISE EXCEPTION 'idempotency_conflict';
      END IF;
      UPDATE hocalist.stripe_live_billing_checkouts SET state = 'settled', stripe_charge_id = p_snapshot->>'charge_id'
      WHERE id = checkout.id;
    ELSE
      confirmed_plan := p_snapshot->>'plan_code';
      IF confirmed_plan IS NULL OR confirmed_plan NOT IN ('pro', 'elite') OR
         (checkout.native_subscription_id IS NOT NULL AND p_snapshot->>'subscription_id' IS DISTINCT FROM checkout.native_subscription_id) OR
         ((confirmed_plan, p_snapshot->>'price_id') IS DISTINCT FROM (checkout.plan_code, checkout.stripe_price_id) AND
          NOT EXISTS (SELECT 1 FROM hocalist.stripe_live_subscription_snapshots previous
            WHERE previous.membership_id = checkout.membership_id AND previous.checkout_id = checkout.id
              AND previous.subscription_id = p_snapshot->>'subscription_id')) THEN
        RAISE EXCEPTION 'invalid_plan_or_key';
      END IF;
      INSERT INTO hocalist.stripe_live_subscription_snapshots
        (membership_id, checkout_id, subscription_id, plan_code, provider_status, paid_until, cancel_at_period_end)
      VALUES (checkout.membership_id, checkout.id, p_snapshot->>'subscription_id', confirmed_plan,
        p_snapshot->>'status', (p_snapshot->>'paid_until')::timestamptz, (p_snapshot->>'cancel_at_period_end')::boolean)
      ON CONFLICT (membership_id) DO UPDATE SET checkout_id = excluded.checkout_id, subscription_id = excluded.subscription_id,
        plan_code = excluded.plan_code, provider_status = excluded.provider_status, paid_until = excluded.paid_until,
        cancel_at_period_end = excluded.cancel_at_period_end, verified_at = now();
      UPDATE hocalist.stripe_live_billing_checkouts SET state = 'settled' WHERE id = checkout.id;
    END IF;
  END IF;
  IF p_state = 'retry' AND receipt.attempts < 8 THEN
    UPDATE hocalist.stripe_live_billing_receipts SET attempts = attempts + 1,
      next_attempt_at = now() + interval '5 minutes' WHERE stripe_event_id = p_event;
  ELSE
    UPDATE hocalist.stripe_live_billing_receipts SET handled_at = now(), attempts = attempts + 1,
      handling_state = CASE WHEN p_state = 'retry' THEN 'review' ELSE p_state END WHERE stripe_event_id = p_event;
  END IF;
  UPDATE hocalist.stripe_live_billing_pilot SET verification_id = NULL, verification_until = NULL WHERE user_id = receipt.user_id;
END;
$function$;

CREATE OR REPLACE FUNCTION hocalist.stripe_live_bind_checkout(p_user uuid, p_checkout uuid, p_customer text, p_session text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
BEGIN
  PERFORM 1 FROM hocalist.stripe_live_billing_pilot WHERE user_id = p_user FOR UPDATE;
  PERFORM hocalist.stripe_live_pilot_access(p_user);
  IF p_customer IS NULL OR p_customer !~ '^cus_[A-Za-z0-9]+$' THEN RAISE EXCEPTION 'invalid_customer'; END IF;
  UPDATE hocalist.stripe_live_billing_pilot SET stripe_customer_id = p_customer
  WHERE user_id = p_user AND (stripe_customer_id IS NULL OR stripe_customer_id = p_customer);
  IF NOT FOUND THEN RAISE EXCEPTION 'customer_conflict'; END IF;
  UPDATE hocalist.stripe_live_billing_checkouts
  SET stripe_session_id = coalesce(p_session, stripe_session_id),
      state = CASE WHEN p_session IS NULL THEN state ELSE 'open' END
  WHERE id = p_checkout AND user_id = p_user AND channel = 'hosted' AND state IN ('creating', 'open')
    AND (p_session IS NULL OR stripe_session_id IS NULL OR stripe_session_id = p_session);
  IF NOT FOUND THEN RAISE EXCEPTION 'session_conflict'; END IF;
END;
$function$;

CREATE OR REPLACE FUNCTION hocalist.stripe_live_claim_receipt()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  receipt hocalist.stripe_live_billing_receipts%ROWTYPE;
  pilot hocalist.stripe_live_billing_pilot%ROWTYPE;
  lease uuid := gen_random_uuid();
BEGIN
  SELECT p.* INTO pilot FROM hocalist.stripe_live_billing_pilot p
  WHERE p.stripe_customer_id IS NOT NULL AND (p.verification_until IS NULL OR p.verification_until < now())
    AND EXISTS (SELECT 1 FROM hocalist.stripe_live_billing_receipts r
      WHERE r.user_id = p.user_id AND r.handled_at IS NULL AND r.next_attempt_at <= now())
  ORDER BY p.user_id LIMIT 1 FOR UPDATE SKIP LOCKED;
  IF NOT FOUND THEN RETURN NULL; END IF;
  SELECT * INTO STRICT receipt FROM hocalist.stripe_live_billing_receipts r
  WHERE r.user_id = pilot.user_id AND r.handled_at IS NULL AND r.next_attempt_at <= now()
  ORDER BY r.received_at, r.stripe_event_id LIMIT 1;
  UPDATE hocalist.stripe_live_billing_pilot SET verification_id = lease, verification_until = now() + interval '5 minutes'
  WHERE user_id = pilot.user_id;
  RETURN jsonb_build_object('lease', lease, 'event_id', receipt.stripe_event_id, 'event_type', receipt.event_type,
    'object_id', receipt.stripe_object_id, 'customer_id', pilot.stripe_customer_id,
    'subscription', (SELECT to_jsonb(s) FROM hocalist.stripe_live_subscription_snapshots s
      JOIN hocalist.stripe_live_billing_checkouts c ON c.id=s.checkout_id
      WHERE c.user_id=pilot.user_id ORDER BY s.verified_at DESC LIMIT 1),
    'checkouts', coalesce((SELECT jsonb_agg(jsonb_build_object(
      'id', c.id, 'membership_id', c.membership_id, 'kind', c.kind, 'plan_code', c.plan_code,
      'amount_minor', c.amount_minor, 'price_id', c.stripe_price_id, 'trial_days', c.trial_days,
      'session_id', c.stripe_session_id, 'native_payment_intent_id', c.native_payment_intent_id,
      'native_subscription_id', c.native_subscription_id, 'charge_id', c.stripe_charge_id, 'state', c.state))
      FROM hocalist.stripe_live_billing_checkouts c WHERE c.user_id = pilot.user_id), '[]'::jsonb));
END;
$function$;

CREATE OR REPLACE FUNCTION hocalist.receive_stripe_live_billing_event(p_account text, p_event_id text, p_type text, p_object_id text, p_created bigint, p_livemode boolean, p_customer_id text, p_checkout_id uuid, p_charge_id text)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  customer_user uuid;
  checkout_user uuid;
  charge_user uuid;
  matched_user uuid;
  existing hocalist.stripe_live_billing_receipts%ROWTYPE;
BEGIN
  IF p_account IS DISTINCT FROM 'acct_1Le6hqDmHEV44E5Y' OR p_livemode IS DISTINCT FROM true
     OR p_event_id IS NULL OR p_event_id !~ '^evt_[A-Za-z0-9]+$'
     OR p_object_id IS NULL OR length(p_object_id) NOT BETWEEN 3 AND 255
     OR p_created IS NULL OR p_created <= 0 OR p_type IS NULL OR p_type NOT IN (
       'checkout.session.completed', 'checkout.session.async_payment_succeeded',
       'checkout.session.async_payment_failed', 'checkout.session.expired', 'customer.subscription.created',
       'customer.subscription.updated', 'customer.subscription.deleted',
       'invoice.paid', 'invoice.payment_failed', 'charge.refunded',
       'charge.dispute.created', 'charge.dispute.closed', 'payment_intent.succeeded'
     ) THEN
    RAISE EXCEPTION 'invalid_live_billing_event' USING ERRCODE = '22023';
  END IF;

  SELECT user_id INTO customer_user FROM hocalist.stripe_live_billing_pilot
  WHERE stripe_customer_id = p_customer_id;
  SELECT user_id INTO checkout_user FROM hocalist.stripe_live_billing_checkouts
  WHERE id = p_checkout_id;
  SELECT user_id INTO charge_user FROM hocalist.stripe_live_billing_checkouts
  WHERE stripe_charge_id = p_charge_id;

  IF p_type = 'payment_intent.succeeded' AND (customer_user IS NULL OR checkout_user IS NULL OR NOT EXISTS (
    SELECT 1 FROM hocalist.stripe_live_billing_checkouts c
    WHERE c.id = p_checkout_id AND c.user_id = customer_user AND c.native_payment_intent_id = p_object_id
  )) THEN
    -- A valid event may race the bind. Returning an error lets Stripe retry.
    RAISE EXCEPTION 'native_checkout_not_bound';
  END IF;

  matched_user := coalesce(customer_user, checkout_user, charge_user);
  IF matched_user IS NULL THEN RETURN false; END IF;
  IF (customer_user IS NOT NULL AND customer_user <> matched_user)
     OR (checkout_user IS NOT NULL AND checkout_user <> matched_user)
     OR (charge_user IS NOT NULL AND charge_user <> matched_user) THEN
    RAISE EXCEPTION 'live_billing_event_owner_conflict';
  END IF;
  IF p_customer_id IS NOT NULL AND customer_user IS NULL AND EXISTS (
    SELECT 1 FROM hocalist.stripe_live_billing_pilot
    WHERE user_id = matched_user AND stripe_customer_id IS NOT NULL
  ) THEN
    RETURN false;
  END IF;

  INSERT INTO hocalist.stripe_live_billing_receipts (
    stripe_event_id, stripe_account_id, user_id, event_type, stripe_object_id, stripe_created
  ) VALUES (p_event_id, p_account, matched_user, p_type, p_object_id, p_created)
  ON CONFLICT (stripe_event_id) DO NOTHING;
  IF FOUND THEN
    IF p_type = 'checkout.session.expired' THEN
      UPDATE hocalist.stripe_live_billing_checkouts SET state = 'expired'
      WHERE user_id = matched_user AND stripe_session_id = p_object_id AND state = 'open';
    END IF;
    RETURN true;
  END IF;

  SELECT * INTO STRICT existing FROM hocalist.stripe_live_billing_receipts WHERE stripe_event_id = p_event_id;
  IF (existing.user_id, existing.event_type, existing.stripe_object_id, existing.stripe_created)
      IS DISTINCT FROM (matched_user, p_type, p_object_id, p_created) THEN
    RAISE EXCEPTION 'live_billing_event_identity_conflict';
  END IF;
  RETURN true;
END;
$function$;
