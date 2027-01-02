-- Only the four fields in the public directory may cross the database boundary.
-- The source view is outside the exposed schemas, with no access to base tables.
BEGIN;
CREATE SCHEMA hocalist_directory;
REVOKE ALL ON SCHEMA hocalist_directory FROM PUBLIC, anon, authenticated;

CREATE VIEW hocalist_directory.open_requests
WITH (security_barrier = true) AS
SELECT
  CASE WHEN c.label IN (
    'Electronics', 'Furniture & home décor', 'Appliances & kitchen', 'Tools & equipment',
    'Lawn & garden', 'Sports & outdoors', 'Auto parts & accessories', 'Baby & kids',
    'Clothing & accessories', 'Hobbies & collectibles', 'Other product', 'Cleaning',
    'Home repairs & installation', 'Plumbing, electrical & HVAC', 'Lawn & outdoor care', 'Moving, delivery & junk removal',
    'Auto & bike services', 'Tech support & setup', 'Events & creative services', 'Lessons & coaching',
    'Pet care', 'Other service', 'Arts & crafts', 'Audio equipment',
    'Bags', 'Beds & mattresses', 'Bikes', 'Books & media',
    'Cameras', 'Camping', 'Car audio', 'Chairs & recliners',
    'Clothing', 'Collectibles', 'Computers & monitors', 'Cookware',
    'Fishing & boating gear', 'Fitness equipment', 'Gaming', 'Gardening tools',
    'Generators', 'Grills', 'Hand tools', 'Interior accessories',
    'Kids’ clothing', 'Ladders', 'Lighting & décor', 'Mowers & trimmers',
    'Musical instruments', 'Nursery furniture', 'Patio furniture', 'Phones & tablets',
    'Planters', 'Power tools', 'Racks & carriers', 'Refrigerators & freezers',
    'Replacement parts', 'School supplies', 'Sewing equipment', 'Shoes',
    'Small appliances', 'Sofas & chairs', 'Storage', 'Stoves & ovens',
    'Strollers', 'Tables & desks', 'Team sports', 'Tires & wheels',
    'Toys & games', 'TVs & audio', 'Washers & dryers', 'Watches & jewelry',
    'Workshop equipment', 'Workwear', 'Air conditioning & heating', 'Appliance repair',
    'Auto detailing', 'Bicycle repair', 'Carpet & upholstery cleaning', 'Computer repair',
    'Deep cleaning', 'Delivery', 'DJs', 'Dog walking',
    'Donation hauling', 'Drywall', 'Electrical work', 'Event setup',
    'Fitness coaching', 'Furniture assembly', 'Furniture pickup', 'Graphic design',
    'Grooming', 'Handyman', 'House cleaning', 'Junk removal',
    'Landscaping', 'Language lessons', 'Lawn mowing', 'Local moving',
    'Mobile mechanic', 'Move-in or move-out cleaning', 'Music lessons', 'Office cleaning',
    'Painting', 'Pet sitting', 'Pet training', 'Phone repair',
    'Photography', 'Plumbing', 'Pressure washing', 'Smart-home installation',
    'Tire service', 'Tree trimming', 'Tutoring', 'TV mounting',
    'Videography', 'Wi-Fi setup', 'Yard cleanup'
  ) THEN c.label::text ELSE 'Other ' || r.kind END AS category,
  r.kind::text AS kind,
  floor(extract(epoch FROM r.created_at) / 60)::bigint AS posted,
  CASE WHEN distance.miles <= 1 THEN 1
       WHEN distance.miles <= 2 THEN 2
       WHEN distance.miles <= 5 THEN 5
       WHEN distance.miles <= 10 THEN 10
       ELSE NULL END AS radius
FROM hocalist.requests r
JOIN hocalist.memberships m ON m.id = r.buyer_profile_id
  AND m.user_id = r.buyer_user_id AND m.role = 'buyer' AND m.status = 'active'
JOIN hocalist.first_login_acknowledgments a ON a.user_id = r.buyer_user_id
  AND a.policy_version = '2027-01-01.1' AND a.acknowledged_at <= r.created_at
LEFT JOIN hocalist.catalogue_categories c ON c.id = r.category_id AND c.status = 'active'
-- Fixed distance bands around Orlando. Never return coordinates or street data.
LEFT JOIN LATERAL (
  SELECT 3958.8 * acos(least(1.0, greatest(-1.0,
    sin(radians(28.5383)) * sin(radians(r.latitude::double precision)) +
    cos(radians(28.5383)) * cos(radians(r.latitude::double precision)) *
    cos(radians(r.longitude::double precision + 81.3792))))) AS miles
  WHERE r.latitude BETWEEN -90 AND 90 AND r.longitude BETWEEN -180 AND 180
) distance ON true
WHERE r.status = 'active' AND r.created_at <= now()
  AND (r.acceptance_expires_at IS NULL OR r.acceptance_expires_at > now())
  AND r.first_accepted_at IS NULL AND r.purchase_offer_id IS NULL
  AND r.kind IN ('product', 'service');

REVOKE ALL ON hocalist_directory.open_requests FROM PUBLIC, anon, authenticated;
GRANT USAGE ON SCHEMA hocalist_directory TO anon, authenticated;
GRANT SELECT ON hocalist_directory.open_requests TO anon, authenticated;

CREATE FUNCTION hocalist.public_local_buyers()
RETURNS TABLE(category text, kind text, posted bigint, radius integer)
LANGUAGE sql STABLE SECURITY INVOKER SET search_path = ''
AS $feed$
  SELECT v.category, v.kind, v.posted, v.radius
  FROM hocalist_directory.open_requests v
  ORDER BY v.posted DESC, v.category, v.kind, v.radius;
$feed$;
REVOKE ALL ON FUNCTION hocalist.public_local_buyers() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION hocalist.public_local_buyers() TO anon, authenticated;
NOTIFY pgrst, 'reload schema';
COMMIT;
