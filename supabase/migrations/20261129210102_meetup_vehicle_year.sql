ALTER TABLE hocalist.meetup_vehicle_details ADD COLUMN model_year integer
  CHECK (model_year BETWEEN 1886 AND 9999);

CREATE OR REPLACE FUNCTION hocalist.meetup_vehicle_details_get() RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
  SELECT jsonb_build_object('color',color,'make',make,'model',model,
    'model_year',model_year,'share_vehicle',share_vehicle,'share_profile',share_profile)
  FROM hocalist.meetup_vehicle_details WHERE user_id=auth.uid()
$$;

CREATE FUNCTION hocalist.meetup_vehicle_details_save_with_year(
  p_color text,p_make text,p_model text,p_model_year integer
) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE actor uuid:=auth.uid();
BEGIN
  IF actor IS NULL OR NOT EXISTS(SELECT 1 FROM hocalist.profiles WHERE id=actor) THEN
    RAISE EXCEPTION 'authentication_required' USING ERRCODE='42501';
  END IF;
  IF coalesce(length(btrim(p_color)),0) NOT BETWEEN 1 AND 40 OR
     coalesce(length(btrim(p_make)),0) NOT BETWEEN 1 AND 60 OR
     coalesce(length(btrim(p_model)),0) NOT BETWEEN 1 AND 60 OR
     concat(p_color,p_make,p_model) ~ '[[:cntrl:]]' OR p_model_year IS NULL OR
     p_model_year NOT BETWEEN 1886 AND extract(year FROM current_date)::integer+2 THEN
    RAISE EXCEPTION 'invalid_vehicle_details' USING ERRCODE='22023';
  END IF;

  INSERT INTO hocalist.meetup_vehicle_details (user_id,color,make,model,model_year)
  VALUES (actor,btrim(p_color),btrim(p_make),btrim(p_model),p_model_year)
  ON CONFLICT (user_id) DO UPDATE SET color=excluded.color,make=excluded.make,
    model=excluded.model,model_year=excluded.model_year;
END $$;

CREATE FUNCTION hocalist.meetup_counterpart_vehicle_info(p_meeting uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE
  details jsonb:=hocalist.meetup_counterpart_vehicle(p_meeting);
  vehicle_year integer;
BEGIN
  IF details IS NULL THEN
    RETURN NULL;
  END IF;

  SELECT v.model_year INTO vehicle_year
  FROM hocalist.meetings m
  JOIN hocalist.meetup_vehicle_details v ON v.user_id=CASE
    WHEN auth.uid()=m.buyer_user_id THEN m.seller_user_id ELSE m.buyer_user_id END
  WHERE m.id=p_meeting AND auth.uid() IN (m.buyer_user_id,m.seller_user_id);
  RETURN details || jsonb_build_object('model_year',vehicle_year);
END $$;

REVOKE ALL ON FUNCTION hocalist.meetup_vehicle_details_save_with_year(text,text,text,integer),
  hocalist.meetup_counterpart_vehicle_info(uuid) FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION hocalist.meetup_vehicle_details_save_with_year(text,text,text,integer),
  hocalist.meetup_counterpart_vehicle_info(uuid) TO authenticated;
