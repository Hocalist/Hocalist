-- Wake the existing authenticated reconciliation worker for a signed native
-- top-up success. Keep the scheduled job as the fallback if delivery is delayed.
CREATE OR REPLACE TRIGGER stripe_live_wake_checkout_worker
AFTER INSERT ON hocalist.stripe_live_billing_receipts
FOR EACH ROW WHEN (NEW.event_type IN (
  'checkout.session.completed',
  'checkout.session.async_payment_succeeded',
  'payment_intent.succeeded'
))
EXECUTE FUNCTION hocalist.stripe_live_wake_checkout_worker();
