BEGIN;
-- Keep real requests private while the directory is running as a demo.
REVOKE EXECUTE ON FUNCTION hocalist.public_local_buyers() FROM PUBLIC, anon, authenticated;
REVOKE SELECT ON hocalist_directory.open_requests FROM PUBLIC, anon, authenticated;
REVOKE USAGE ON SCHEMA hocalist_directory FROM PUBLIC, anon, authenticated;
-- The earlier private-only feed was deployed outside the repository migrations.
DO $$
BEGIN
  IF to_regprocedure('hocalist.private_preview_buyer_feed(text)') IS NOT NULL THEN
    REVOKE EXECUTE ON FUNCTION hocalist.private_preview_buyer_feed(text) FROM PUBLIC, anon, authenticated;
  END IF;
END $$;
NOTIFY pgrst, 'reload schema';
COMMIT;
