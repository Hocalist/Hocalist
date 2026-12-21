begin;
do $community_release$
begin
  if to_regnamespace('community_private') is not null
      or to_regclass('hocalist.support_cases') is null
      or not exists (select from pg_trigger where tgrelid='hocalist.support_cases'::regclass
          and tgname='notify_support_case_update' and tgenabled <> 'D') then
    raise exception 'Community migration prerequisites do not match the main backend';
  end if;
end;
$community_release$;

-- Source: 20261220130000_community_feed_preview.sql
create schema community_private;
revoke all on schema community_private from public, anon;
grant usage on schema community_private to authenticated;

create table community_private.posts (
  id uuid primary key,
  author_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  author_name text not null,
  body text not null check (char_length(btrim(body)) between 1 and 500),
  created_at timestamptz not null default now()
);
create table community_private.replies (
  id uuid primary key,
  post_id uuid not null references community_private.posts(id) on delete cascade,
  author_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  author_name text not null,
  body text not null check (char_length(btrim(body)) between 1 and 500),
  created_at timestamptz not null default now()
);
create table community_private.likes (
  post_id uuid not null references community_private.posts(id) on delete cascade,
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  primary key (post_id, user_id)
);
create index community_posts_recent on community_private.posts (created_at desc, id desc);
create index community_replies_thread on community_private.replies (post_id, created_at, id);

create or replace function community_private.set_author() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  select nullif(btrim(p.display_name), '') into new.author_name
  from hocalist.memberships m join hocalist.role_profiles p on p.membership_id = m.id
  where m.user_id = new.author_id and m.status = 'active'
    and nullif(btrim(p.display_name), '') is not null
  order by m.updated_at desc, m.id limit 1;
  new.author_name := coalesce(new.author_name, 'Hocalist member');
  return new;
end;
$$;
revoke all on function community_private.set_author() from public, anon, authenticated;
create trigger post_author before insert on community_private.posts
for each row execute function community_private.set_author();
create trigger reply_author before insert on community_private.replies
for each row execute function community_private.set_author();

alter table community_private.posts enable row level security;
alter table community_private.replies enable row level security;
alter table community_private.likes enable row level security;
create policy read_posts on community_private.posts for select to authenticated using ((select auth.uid()) is not null);
create policy read_replies on community_private.replies for select to authenticated using ((select auth.uid()) is not null);
create policy read_likes on community_private.likes for select to authenticated using ((select auth.uid()) is not null);
create policy write_own_posts on community_private.posts for insert to authenticated with check (author_id = (select auth.uid()));
create policy write_own_replies on community_private.replies for insert to authenticated with check (author_id = (select auth.uid()));
create policy write_own_likes on community_private.likes for insert to authenticated with check (user_id = (select auth.uid()));
create policy delete_own_likes on community_private.likes for delete to authenticated using (user_id = (select auth.uid()));

grant select on community_private.posts, community_private.replies, community_private.likes to authenticated;
grant insert (id, body) on community_private.posts to authenticated;
grant insert (id, post_id, body) on community_private.replies to authenticated;
grant insert (post_id), delete on community_private.likes to authenticated;

create function hocalist.community_feed(p_before timestamptz default null) returns jsonb
language sql stable set search_path = '' as $$
  select coalesce(jsonb_agg(to_jsonb(n) order by n.created_at desc, n.id desc), '[]'::jsonb)
  from (
    select p.id, p.body, p.author_name, p.created_at,
      (select count(*) from community_private.likes l where l.post_id = p.id) as likes,
      exists (select from community_private.likes l where l.post_id = p.id and l.user_id = (select auth.uid())) as liked,
      (select count(*) from community_private.replies r where r.post_id = p.id) as replies
    from community_private.posts p
    where p_before is null or p.created_at < p_before
    order by p.created_at desc, p.id desc limit 25
  ) n;
$$;

create function hocalist.community_replies(p_post uuid) returns jsonb
language sql stable set search_path = '' as $$
  select coalesce(jsonb_agg(to_jsonb(r) order by r.created_at, r.id), '[]'::jsonb)
  from (
    select id, body, author_name, created_at from community_private.replies
    where post_id = p_post order by created_at desc, id desc limit 100
  ) r;
$$;

create function hocalist.community_publish(p_id uuid, p_body text, p_parent uuid default null) returns void
language plpgsql set search_path = '' as $$
begin
  if p_parent is null then
    insert into community_private.posts(id, body) values (p_id, btrim(p_body)) on conflict (id) do nothing;
  else
    insert into community_private.replies(id, post_id, body) values (p_id, p_parent, btrim(p_body)) on conflict (id) do nothing;
  end if;
end;
$$;

create function hocalist.community_like(p_post uuid, p_liked boolean) returns integer
language plpgsql set search_path = '' as $$
begin
  if p_liked then
    insert into community_private.likes(post_id) values (p_post) on conflict do nothing;
  else
    delete from community_private.likes where post_id = p_post and user_id = (select auth.uid());
  end if;
  return (select count(*)::integer from community_private.likes where post_id = p_post);
end;
$$;

revoke all on function hocalist.community_feed(timestamptz), hocalist.community_replies(uuid),
  hocalist.community_publish(uuid,text,uuid), hocalist.community_like(uuid,boolean) from public, anon;
grant execute on function hocalist.community_feed(timestamptz), hocalist.community_replies(uuid),
  hocalist.community_publish(uuid,text,uuid), hocalist.community_like(uuid,boolean) to authenticated;

-- Source: 20261220140000_community_feed_distance_preview.sql
-- Preserve existing drafts and posts. Posts with no recorded area remain visible
-- to their author so a legacy post never gets assigned a fictitious location.
alter table community_private.posts
  add column area_lat smallint check (area_lat between -900 and 900),
  add column area_lon smallint check (area_lon between -1800 and 1800),
  add constraint community_post_area_pair check ((area_lat is null) = (area_lon is null));

revoke all on schema community_private from authenticated;
revoke all on all tables in schema community_private from authenticated;
revoke execute on function hocalist.community_feed(timestamptz),
  hocalist.community_replies(uuid), hocalist.community_publish(uuid,text,uuid),
  hocalist.community_like(uuid,boolean) from authenticated;

-- Coordinates are integers in tenths of a degree. The haversine distance
-- measures the shortest great-circle path, including across the date line.
create function community_private.at_least_100_miles(a_lat integer, a_lon integer, b_lat integer, b_lon integer)
returns boolean language sql immutable strict set search_path = '' as $$
  select (
    power(sin(radians((b_lat - a_lat) / 20.0)), 2) +
    cos(radians(a_lat / 10.0)) * cos(radians(b_lat / 10.0)) *
    power(sin(radians((b_lon - a_lon) / 20.0)), 2)
  ) >= power(sin(100.0 / (2.0 * 3958.7613)), 2);
$$;

create function community_private.require_area(p_lat integer, p_lon integer)
returns uuid language plpgsql stable set search_path = '' as $$
declare viewer uuid := auth.uid();
begin
  if viewer is null then raise exception 'Sign-in required' using errcode = '42501'; end if;
  if p_lat is null or p_lon is null or p_lat not between -900 and 900
      or p_lon not between -1800 and 1800 then
    raise exception 'Approximate location is required' using errcode = '22023';
  end if;
  return viewer;
end;
$$;

create function community_private.can_open(p_post uuid, p_viewer uuid, p_lat integer, p_lon integer)
returns boolean language sql stable set search_path = '' as $$
  select exists (
    select from community_private.posts p where p.id = p_post and
      (p.author_id = p_viewer or community_private.at_least_100_miles(p.area_lat,p.area_lon,p_lat,p_lon))
  );
$$;
revoke all on all functions in schema community_private from public, anon, authenticated;

create function hocalist.community_feed_at(p_lat integer, p_lon integer)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare viewer uuid := community_private.require_area(p_lat, p_lon);
begin
  return (
    select coalesce(jsonb_agg(to_jsonb(n) order by n.created_at desc, n.id desc), '[]'::jsonb)
    from (
      select p.id, p.body, p.author_name, p.created_at,
        (select count(*) from community_private.likes l where l.post_id = p.id) as likes,
        exists (select from community_private.likes l where l.post_id = p.id and l.user_id = viewer) as liked,
        (select count(*) from community_private.replies r where r.post_id = p.id) as replies
      from community_private.posts p
      where p.author_id = viewer or community_private.at_least_100_miles(p.area_lat,p.area_lon,p_lat,p_lon)
      order by p.created_at desc, p.id desc limit 25
    ) n
  );
end;
$$;

create function hocalist.community_replies_at(p_post uuid, p_lat integer, p_lon integer)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare viewer uuid := community_private.require_area(p_lat, p_lon);
begin
  if not community_private.can_open(p_post, viewer, p_lat, p_lon) then
    raise exception 'Post unavailable from this area' using errcode = '42501';
  end if;
  return (
    select coalesce(jsonb_agg(to_jsonb(r) order by r.created_at, r.id), '[]'::jsonb)
    from (
      select id, body, author_name, created_at from community_private.replies
      where post_id = p_post order by created_at desc, id desc limit 100
    ) r
  );
end;
$$;

create function hocalist.community_publish_at(p_id uuid, p_body text, p_lat integer, p_lon integer, p_parent uuid default null)
returns void language plpgsql security definer set search_path = '' as $$
declare viewer uuid := community_private.require_area(p_lat, p_lon);
begin
  if p_parent is null then
    insert into community_private.posts(id, author_id, body, area_lat, area_lon)
    values (p_id, viewer, btrim(p_body), p_lat, p_lon) on conflict (id) do nothing;
  else
    if not community_private.can_open(p_parent, viewer, p_lat, p_lon) then
      raise exception 'Post unavailable from this area' using errcode = '42501';
    end if;
    insert into community_private.replies(id, post_id, author_id, body)
    values (p_id, p_parent, viewer, btrim(p_body)) on conflict (id) do nothing;
  end if;
end;
$$;

create function hocalist.community_like_at(p_post uuid, p_liked boolean, p_lat integer, p_lon integer)
returns integer language plpgsql security definer set search_path = '' as $$
declare viewer uuid := community_private.require_area(p_lat, p_lon);
begin
  if not community_private.can_open(p_post, viewer, p_lat, p_lon) then
    raise exception 'Post unavailable from this area' using errcode = '42501';
  end if;
  if p_liked then
    insert into community_private.likes(post_id,user_id) values (p_post,viewer) on conflict do nothing;
  else
    delete from community_private.likes where post_id = p_post and user_id = viewer;
  end if;
  return (select count(*)::integer from community_private.likes where post_id = p_post);
end;
$$;

revoke all on function hocalist.community_feed_at(integer,integer),
  hocalist.community_replies_at(uuid,integer,integer),
  hocalist.community_publish_at(uuid,text,integer,integer,uuid),
  hocalist.community_like_at(uuid,boolean,integer,integer) from public, anon;
grant execute on function hocalist.community_feed_at(integer,integer),
  hocalist.community_replies_at(uuid,integer,integer),
  hocalist.community_publish_at(uuid,text,integer,integer,uuid),
  hocalist.community_like_at(uuid,boolean,integer,integer) to authenticated;

-- Source: 20261220150000_community_feed_photos_preview.sql
-- The private preview keeps a single bounded JPEG per post. Serve photo
-- bytes separately from the feed so scrolling does not download every image.
create table community_private.post_photos (
  post_id uuid primary key references community_private.posts(id) on delete cascade,
  jpeg bytea not null check (
    octet_length(jpeg) between 32 and 262144
    and substring(jpeg from 1 for 3) = decode('ffd8ff', 'hex')
    and substring(jpeg from octet_length(jpeg) - 1) = decode('ffd9', 'hex')
  )
);
alter table community_private.post_photos enable row level security;
revoke all on community_private.post_photos from public, anon, authenticated;

create or replace function hocalist.community_feed_at(p_lat integer, p_lon integer)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare viewer uuid := community_private.require_area(p_lat, p_lon);
begin
  return (
    select coalesce(jsonb_agg(to_jsonb(n) order by n.created_at desc, n.id desc), '[]'::jsonb)
    from (
      select p.id, p.body, p.author_name, p.created_at,
        (select count(*) from community_private.likes l where l.post_id = p.id) as likes,
        exists (select from community_private.likes l where l.post_id = p.id and l.user_id = viewer) as liked,
        (select count(*) from community_private.replies r where r.post_id = p.id) as replies,
        exists (select from community_private.post_photos f where f.post_id = p.id) as has_photo
      from community_private.posts p
      where p.author_id = viewer or community_private.at_least_100_miles(p.area_lat,p.area_lon,p_lat,p_lon)
      order by p.created_at desc, p.id desc limit 25
    ) n
  );
end;
$$;

create function hocalist.community_publish_photo_at(
  p_id uuid, p_body text, p_lat integer, p_lon integer, p_jpeg text
) returns void language plpgsql security definer set search_path = '' as $$
declare
  viewer uuid := community_private.require_area(p_lat, p_lon);
  image bytea;
begin
  if p_jpeg is null or length(p_jpeg) > 349528 then
    raise exception 'Photo is missing or too large' using errcode = '22023';
  end if;
  image := decode(p_jpeg, 'base64');
  insert into community_private.posts(id, author_id, body, area_lat, area_lon)
  values (p_id, viewer, btrim(p_body), p_lat, p_lon)
  on conflict (id) do nothing;
  if found then
    insert into community_private.post_photos(post_id, jpeg) values (p_id, image);
  elsif not exists (
    select from community_private.posts p join community_private.post_photos f on f.post_id = p.id
    where p.id = p_id and p.author_id = viewer and p.body = btrim(p_body) and f.jpeg = image
  ) then
    raise exception 'Post identity conflict' using errcode = '22023';
  end if;
end;
$$;

create function hocalist.community_photo_at(p_post uuid, p_lat integer, p_lon integer)
returns text language plpgsql stable security definer set search_path = '' as $$
declare viewer uuid := community_private.require_area(p_lat, p_lon);
begin
  if not community_private.can_open(p_post, viewer, p_lat, p_lon) then
    raise exception 'Post unavailable from this area' using errcode = '42501';
  end if;
  return (select translate(encode(f.jpeg, 'base64'), chr(10), '')
          from community_private.post_photos f where f.post_id = p_post);
end;
$$;

revoke all on function hocalist.community_publish_photo_at(uuid,text,integer,integer,text),
  hocalist.community_photo_at(uuid,integer,integer) from public, anon;
grant execute on function hocalist.community_publish_photo_at(uuid,text,integer,integer,text),
  hocalist.community_photo_at(uuid,integer,integer) to authenticated;

-- Source: 20261220154500_community_feed_gallery_preview.sql
alter table community_private.post_photos
  add column position smallint not null default 0 check (position between 0 and 3),
  drop constraint post_photos_pkey,
  add primary key (post_id, position);

create or replace function hocalist.community_feed_at(p_lat integer, p_lon integer)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare viewer uuid := community_private.require_area(p_lat, p_lon);
begin
  return (
    select coalesce(jsonb_agg(to_jsonb(n) order by n.created_at desc, n.id desc), '[]'::jsonb)
    from (
      select p.id, p.body, p.author_name, p.created_at,
        (select count(*) from community_private.likes l where l.post_id = p.id) as likes,
        exists (select from community_private.likes l where l.post_id = p.id and l.user_id = viewer) as liked,
        (select count(*) from community_private.replies r where r.post_id = p.id) as replies,
        exists (select from community_private.post_photos f where f.post_id = p.id) as has_photo,
        (select count(*) from community_private.post_photos f where f.post_id = p.id) as photo_count
      from community_private.posts p
      where p.author_id = viewer or community_private.at_least_100_miles(p.area_lat,p.area_lon,p_lat,p_lon)
      order by p.created_at desc, p.id desc limit 25
    ) n
  );
end;
$$;

create function hocalist.community_publish_gallery_at(
  p_id uuid, p_body text, p_lat integer, p_lon integer, p_photos jsonb
) returns void language plpgsql security definer set search_path = '' as $$
declare
  viewer uuid := community_private.require_area(p_lat, p_lon);
  images bytea[];
begin
  if jsonb_typeof(p_photos) is distinct from 'array' then
    raise exception 'Photo array required' using errcode = '22023';
  end if;
  if jsonb_array_length(p_photos) not between 1 and 4 or exists (
    select from jsonb_array_elements(p_photos) e
    where jsonb_typeof(e) <> 'string' or length(e #>> '{}') > 349528
  ) then
    raise exception 'Use one to four photos within the upload limit' using errcode = '22023';
  end if;
  select array_agg(decode(e.value, 'base64') order by e.ordinality)
    into images from jsonb_array_elements_text(p_photos) with ordinality e;

  insert into community_private.posts(id, author_id, body, area_lat, area_lon)
  values (p_id, viewer, btrim(p_body), p_lat, p_lon)
  on conflict (id) do nothing;
  if found then
    insert into community_private.post_photos(post_id, position, jpeg)
    select p_id, e.ordinality - 1, e.jpeg
    from unnest(images) with ordinality as e(jpeg, ordinality);
  elsif not exists (
    select from community_private.posts p
    where p.id = p_id and p.author_id = viewer and p.body = btrim(p_body)
      and images = (select array_agg(f.jpeg order by f.position)
                    from community_private.post_photos f where f.post_id = p.id)
  ) then
    raise exception 'Post identity conflict' using errcode = '22023';
  end if;
end;
$$;

create function hocalist.community_photo_index_at(p_post uuid, p_position integer, p_lat integer, p_lon integer)
returns text language plpgsql stable security definer set search_path = '' as $$
declare viewer uuid := community_private.require_area(p_lat, p_lon);
begin
  if not community_private.can_open(p_post, viewer, p_lat, p_lon) then
    raise exception 'Post unavailable from this area' using errcode = '42501';
  end if;
  return (select translate(encode(f.jpeg, 'base64'), chr(10), '')
          from community_private.post_photos f where f.post_id = p_post and f.position = p_position);
end;
$$;

create or replace function hocalist.community_photo_at(p_post uuid, p_lat integer, p_lon integer)
returns text language sql stable security definer set search_path = '' as $$
  select hocalist.community_photo_index_at(p_post, 0, p_lat, p_lon);
$$;

revoke all on function hocalist.community_publish_gallery_at(uuid,text,integer,integer,jsonb),
  hocalist.community_photo_index_at(uuid,integer,integer,integer) from public, anon;
grant execute on function hocalist.community_publish_gallery_at(uuid,text,integer,integer,jsonb),
  hocalist.community_photo_index_at(uuid,integer,integer,integer) to authenticated;

-- Source: 20261220161500_community_feed_cards_preview.sql
alter table community_private.posts
  add column topic text check (topic in ('buying_advice', 'selling_tip', 'meetup_tip', 'purchase_story')),
  add column headline text check (char_length(btrim(headline)) between 1 and 120),
  add column takeaway_reply_id uuid references community_private.replies(id) on delete set null;

create or replace function hocalist.community_feed_at(p_lat integer, p_lon integer)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare viewer uuid := community_private.require_area(p_lat, p_lon);
begin
  return (
    select coalesce(jsonb_agg(to_jsonb(n) order by n.created_at desc, n.id desc), '[]'::jsonb)
    from (
      select p.id, p.body, p.author_name, p.created_at, p.topic, p.headline,
        p.author_id = viewer as is_author,
        selected.id as takeaway_reply_id, selected.body as takeaway,
        avatar.image_media_id as avatar_media_id,
        (select count(*) from community_private.likes l where l.post_id = p.id) as likes,
        exists (select from community_private.likes l where l.post_id = p.id and l.user_id = viewer) as liked,
        (select count(*) from community_private.replies r where r.post_id = p.id) as replies,
        exists (select from community_private.post_photos f where f.post_id = p.id) as has_photo,
        (select count(*) from community_private.post_photos f where f.post_id = p.id) as photo_count
      from community_private.posts p
      left join community_private.replies selected on selected.id = p.takeaway_reply_id and selected.post_id = p.id
      left join lateral (
        select rp.image_media_id
        from hocalist.memberships m join hocalist.role_profiles rp on rp.membership_id = m.id
        where m.user_id = p.author_id and m.status = 'active' and rp.display_name = p.author_name
        order by m.updated_at desc, m.id limit 1
      ) avatar on true
      where p.author_id = viewer or community_private.at_least_100_miles(p.area_lat,p.area_lon,p_lat,p_lon)
      order by p.created_at desc, p.id desc limit 25
    ) n
  );
end;
$$;

create function hocalist.community_publish_card_at(
  p_id uuid, p_body text, p_lat integer, p_lon integer, p_topic text, p_headline text, p_photos jsonb
) returns void language plpgsql security definer set search_path = '' as $$
declare viewer uuid := community_private.require_area(p_lat, p_lon);
begin
  if p_topic is null or p_topic not in ('buying_advice','selling_tip','meetup_tip','purchase_story')
      or p_headline is null or char_length(btrim(p_headline)) not between 1 and 120
      or jsonb_typeof(p_photos) is distinct from 'array' then
    raise exception 'A valid headline and topic are required' using errcode = '22023';
  end if;
  if jsonb_array_length(p_photos) = 0 then
    perform hocalist.community_publish_at(p_id,p_body,p_lat,p_lon,null);
  else
    perform hocalist.community_publish_gallery_at(p_id,p_body,p_lat,p_lon,p_photos);
  end if;
  update community_private.posts p set topic = p_topic, headline = btrim(p_headline)
  where p.id = p_id and p.author_id = viewer and p.body = btrim(p_body)
    and p.topic is null and p.headline is null;
  if not exists (
    select 1 from community_private.posts p where p.id = p_id and p.author_id = viewer
      and p.body = btrim(p_body) and p.topic = p_topic and p.headline = btrim(p_headline)
      and (jsonb_array_length(p_photos) <> 0 or not exists (
        select 1 from community_private.post_photos f where f.post_id = p.id
      ))
  ) then
    raise exception 'Post identity conflict' using errcode = '22023';
  end if;
end;
$$;

create function hocalist.community_set_takeaway_at(p_post uuid, p_reply uuid, p_lat integer, p_lon integer)
returns void language plpgsql security definer set search_path = '' as $$
declare viewer uuid := community_private.require_area(p_lat, p_lon);
begin
  update community_private.posts p set takeaway_reply_id = p_reply
  where p.id = p_post and p.author_id = viewer and (
    p_reply is null or exists (
      select 1 from community_private.replies r where r.id = p_reply and r.post_id = p.id
    )
  );
  if not found then
    raise exception 'Takeaway unavailable for this post' using errcode = '42501';
  end if;
end;
$$;

revoke all on function hocalist.community_publish_card_at(uuid,text,integer,integer,text,text,jsonb),
  hocalist.community_set_takeaway_at(uuid,uuid,integer,integer) from public, anon;
grant execute on function hocalist.community_publish_card_at(uuid,text,integer,integer,text,text,jsonb),
  hocalist.community_set_takeaway_at(uuid,uuid,integer,integer) to authenticated;

-- Source: 20261220224856_community_feed_post_menu_preview.sql
alter table community_private.posts add column edit_version integer not null default 0;

create table community_private.post_preferences (
  user_id uuid not null references auth.users(id) on delete cascade,
  post_id uuid not null references community_private.posts(id) on delete cascade,
  saved boolean not null default false,
  hidden boolean not null default false,
  primary key (user_id, post_id)
);
create index community_post_preferences_post on community_private.post_preferences(post_id);
alter table community_private.post_preferences enable row level security;

create table community_private.post_reports (
  reporter_id uuid not null references auth.users(id) on delete cascade,
  post_id uuid not null,
  reason text not null check (reason in ('spam', 'harassment', 'marketplace', 'other')),
  post_snapshot jsonb not null,
  reported_at timestamptz not null default now(),
  primary key (reporter_id, post_id)
);
alter table community_private.post_reports enable row level security;
revoke all on community_private.post_preferences, community_private.post_reports
  from public, anon, authenticated;

create function community_private.feed_cards(p_lat integer, p_lon integer, saved_only boolean)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare viewer uuid := community_private.require_area(p_lat, p_lon);
begin
  return (
    select coalesce(jsonb_agg(to_jsonb(n) order by n.created_at desc, n.id desc), '[]'::jsonb)
    from (
      select p.id, p.body, p.author_name, p.created_at, p.topic, p.headline,
        p.author_id = viewer as is_author, p.edit_version, coalesce(pref.saved, false) as saved,
        selected.id as takeaway_reply_id, selected.body as takeaway,
        avatar.image_media_id as avatar_media_id,
        (select count(*) from community_private.likes l where l.post_id = p.id) as likes,
        exists (select from community_private.likes l where l.post_id = p.id and l.user_id = viewer) as liked,
        (select count(*) from community_private.replies r where r.post_id = p.id) as replies,
        exists (select from community_private.post_photos f where f.post_id = p.id) as has_photo,
        (select count(*) from community_private.post_photos f where f.post_id = p.id) as photo_count
      from community_private.posts p
      left join community_private.post_preferences pref on pref.post_id = p.id and pref.user_id = viewer
      left join community_private.replies selected on selected.id = p.takeaway_reply_id and selected.post_id = p.id
      left join lateral (
        select rp.image_media_id
        from hocalist.memberships m join hocalist.role_profiles rp on rp.membership_id = m.id
        where m.user_id = p.author_id and m.status = 'active' and rp.display_name = p.author_name
        order by m.updated_at desc, m.id limit 1
      ) avatar on true
      where (p.author_id = viewer or community_private.at_least_100_miles(p.area_lat,p.area_lon,p_lat,p_lon))
        and case when saved_only then pref.saved is true else pref.hidden is not true end
      order by p.created_at desc, p.id desc limit case when saved_only then null else 25 end
    ) n
  );
end;
$$;

revoke all on function community_private.feed_cards(integer,integer,boolean) from public, anon, authenticated;

create or replace function hocalist.community_feed_at(p_lat integer, p_lon integer)
returns jsonb language sql stable security definer set search_path = '' as $$
  select community_private.feed_cards(p_lat, p_lon, false);
$$;

create function hocalist.community_saved_at(p_lat integer, p_lon integer)
returns jsonb language sql stable security definer set search_path = '' as $$
  select community_private.feed_cards(p_lat, p_lon, true);
$$;

create function hocalist.community_post_preference_at(
  p_post uuid, p_action text, p_lat integer, p_lon integer
) returns void language plpgsql security definer set search_path = '' as $$
declare viewer uuid := community_private.require_area(p_lat, p_lon);
begin
  if p_action is null or p_action not in ('save', 'unsave', 'hide', 'unhide') then
    raise exception 'Invalid post action' using errcode = '22023';
  end if;
  if not community_private.can_open(p_post, viewer, p_lat, p_lon)
    or exists (select from community_private.posts where id = p_post and author_id = viewer) then
    raise exception 'Post unavailable' using errcode = '42501';
  end if;
  insert into community_private.post_preferences(user_id, post_id, saved, hidden)
  values (viewer, p_post, p_action = 'save', p_action = 'hide')
  on conflict (user_id, post_id) do update set
    saved = case when p_action in ('save', 'unsave') then excluded.saved else post_preferences.saved end,
    hidden = case when p_action in ('hide', 'unhide') then excluded.hidden else post_preferences.hidden end;
end;
$$;

create function hocalist.community_report_post_at(
  p_post uuid, p_reason text, p_lat integer, p_lon integer
) returns void language plpgsql security definer set search_path = '' as $$
declare viewer uuid := community_private.require_area(p_lat, p_lon);
begin
  insert into community_private.post_reports(reporter_id, post_id, reason, post_snapshot)
  select viewer, p.id, p_reason,
    jsonb_build_object('author_id', p.author_id, 'headline', p.headline, 'body', p.body, 'topic', p.topic)
  from community_private.posts p
  where p.id = p_post and p.author_id <> viewer
    and community_private.at_least_100_miles(p.area_lat,p.area_lon,p_lat,p_lon)
  on conflict (reporter_id, post_id) do nothing;
  if not found and not exists (
    select from community_private.post_reports where reporter_id = viewer and post_id = p_post
  ) then
    raise exception 'Post unavailable' using errcode = '42501';
  end if;
end;
$$;

create function hocalist.community_edit_post(
  p_post uuid, p_version integer, p_body text, p_headline text, p_topic text, p_photos jsonb
) returns void language plpgsql security definer set search_path = '' as $$
declare viewer uuid := auth.uid();
begin
  if viewer is null then raise exception 'Sign-in required' using errcode = '42501'; end if;
  if p_topic is null or p_headline is null
    or jsonb_typeof(p_photos) is distinct from 'array' then
    raise exception 'Invalid post details' using errcode = '22023';
  end if;
  if jsonb_array_length(p_photos) > 4 or exists (
    select from jsonb_array_elements(p_photos) e
    where jsonb_typeof(e) <> 'string' or length(e #>> '{}') > 349528
  ) then
    raise exception 'Invalid post photos' using errcode = '22023';
  end if;
  update community_private.posts
  set body = btrim(p_body), headline = btrim(p_headline), topic = p_topic, edit_version = edit_version + 1
  where id = p_post and author_id = viewer and edit_version = p_version;
  if not found then raise exception 'Post unavailable or changed' using errcode = '42501'; end if;
  delete from community_private.post_photos where post_id = p_post;
  insert into community_private.post_photos(post_id, position, jpeg)
  select p_post, e.ordinality - 1, decode(e.value, 'base64')
  from jsonb_array_elements_text(p_photos) with ordinality as e;
end;
$$;

create function hocalist.community_delete_post(p_post uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare viewer uuid := auth.uid();
begin
  if viewer is null then raise exception 'Sign-in required' using errcode = '42501'; end if;
  delete from community_private.posts where id = p_post and author_id = viewer;
  if not found and exists (select from community_private.posts where id = p_post) then
    raise exception 'Post unavailable' using errcode = '42501';
  end if;
end;
$$;

revoke all on function hocalist.community_saved_at(integer,integer),
  hocalist.community_post_preference_at(uuid,text,integer,integer),
  hocalist.community_report_post_at(uuid,text,integer,integer),
  hocalist.community_edit_post(uuid,integer,text,text,text,jsonb), hocalist.community_delete_post(uuid)
  from public, anon;
grant execute on function hocalist.community_saved_at(integer,integer),
  hocalist.community_post_preference_at(uuid,text,integer,integer),
  hocalist.community_report_post_at(uuid,text,integer,integer),
  hocalist.community_edit_post(uuid,integer,text,text,text,jsonb), hocalist.community_delete_post(uuid)
  to authenticated;

-- Source: 20261220232917_community_safety_preview.sql
create index community_author_recent on community_private.posts(author_id, created_at desc);

-- The existing block list applies in both directions when reading or interacting.
create function community_private.accounts_blocked(a uuid, b uuid)
returns boolean language sql stable set search_path = '' as $$
  select a <> b and (
    exists (select from hocalist.conversation_blocks
      where revoked_at is null and blocker_user_id = a and blocked_user_id = b)
    or exists (select from hocalist.conversation_blocks
      where revoked_at is null and blocker_user_id = b and blocked_user_id = a)
  );
$$;

create or replace function community_private.can_open(p_post uuid, p_viewer uuid, p_lat integer, p_lon integer)
returns boolean language sql stable set search_path = '' as $$
  select exists (
    select from community_private.posts p where p.id = p_post
      and (p.author_id = p_viewer or community_private.at_least_100_miles(p.area_lat,p.area_lon,p_lat,p_lon))
      and not community_private.accounts_blocked(p_viewer,p.author_id)
  );
$$;


create or replace function community_private.feed_cards(p_lat integer, p_lon integer, saved_only boolean)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare viewer uuid := community_private.require_area(p_lat, p_lon);
begin
  return (
    select coalesce(jsonb_agg(to_jsonb(n) order by n.created_at desc, n.id desc), '[]'::jsonb)
    from (
      select p.id, p.body, p.author_name, p.created_at, p.topic, p.headline,
        p.author_id = viewer as is_author, p.edit_version, coalesce(pref.saved, false) as saved,
        selected.id as takeaway_reply_id, selected.body as takeaway,
        avatar.image_media_id as avatar_media_id,
        (select count(*) from community_private.likes l where l.post_id = p.id and not community_private.accounts_blocked(viewer,l.user_id)) as likes,
        exists (select from community_private.likes l where l.post_id = p.id and l.user_id = viewer) as liked,
        (select count(*) from community_private.replies r where r.post_id = p.id and not community_private.accounts_blocked(viewer,r.author_id)) as replies,
        exists (select from community_private.post_photos f where f.post_id = p.id) as has_photo,
        (select count(*) from community_private.post_photos f where f.post_id = p.id) as photo_count
      from community_private.posts p
      left join community_private.post_preferences pref on pref.post_id = p.id and pref.user_id = viewer
      left join community_private.replies selected on selected.id = p.takeaway_reply_id and selected.post_id = p.id and not community_private.accounts_blocked(viewer,selected.author_id)
      left join lateral (
        select rp.image_media_id
        from hocalist.memberships m join hocalist.role_profiles rp on rp.membership_id = m.id
        where m.user_id = p.author_id and m.status = 'active' and rp.display_name = p.author_name
        order by m.updated_at desc, m.id limit 1
      ) avatar on true
      where (p.author_id = viewer or community_private.at_least_100_miles(p.area_lat,p.area_lon,p_lat,p_lon))
        and not community_private.accounts_blocked(viewer,p.author_id)
        and case when saved_only then pref.saved is true else pref.hidden is not true end
      order by p.created_at desc, p.id desc limit case when saved_only then null else 25 end
    ) n
  );
end;
$$;

create or replace function hocalist.community_replies_at(p_post uuid, p_lat integer, p_lon integer)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare viewer uuid := community_private.require_area(p_lat, p_lon);
begin
  if not community_private.can_open(p_post, viewer, p_lat, p_lon) then
    raise exception 'Post unavailable' using errcode = '42501';
  end if;
  return (
    select coalesce(jsonb_agg(to_jsonb(r) order by r.created_at, r.id), '[]'::jsonb)
    from (
      select id, body, author_name, created_at from community_private.replies
      where post_id = p_post and not community_private.accounts_blocked(viewer, author_id)
      order by created_at desc, id desc limit 100
    ) r
  );
end;
$$;

create function hocalist.community_thread_at(p_post uuid, p_lat integer, p_lon integer)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare viewer uuid := community_private.require_area(p_lat, p_lon);
begin
  if not community_private.can_open(p_post, viewer, p_lat, p_lon) then
    raise exception 'Post unavailable' using errcode = '42501';
  end if;
  return (
    select jsonb_build_object('id',p.id,'is_author',p.author_id = viewer,
      'headline',p.headline,'body',p.body,'takeaway_reply_id',p.takeaway_reply_id)
    from community_private.posts p where p.id=p_post
  );
end;
$$;

create or replace function hocalist.community_set_takeaway_at(p_post uuid, p_reply uuid, p_lat integer, p_lon integer)
returns void language plpgsql security definer set search_path = '' as $$
declare viewer uuid := community_private.require_area(p_lat, p_lon);
begin
  update community_private.posts p set takeaway_reply_id = p_reply
  where p.id = p_post and p.author_id = viewer and (
    p_reply is null or exists (
      select from community_private.replies r where r.id=p_reply and r.post_id=p.id
      and not community_private.accounts_blocked(viewer,r.author_id)
    )
  );
  if not found then raise exception 'Takeaway unavailable' using errcode = '42501'; end if;
end;
$$;

create or replace function hocalist.community_like_at(p_post uuid, p_liked boolean, p_lat integer, p_lon integer)
returns integer language plpgsql security definer set search_path = '' as $$
declare viewer uuid := community_private.require_area(p_lat, p_lon);
begin
  if not community_private.can_open(p_post, viewer, p_lat, p_lon) then
    raise exception 'Post unavailable' using errcode = '42501';
  end if;
  if p_liked then
    insert into community_private.likes(post_id,user_id) values (p_post,viewer) on conflict do nothing;
  else
    delete from community_private.likes where post_id = p_post and user_id = viewer;
  end if;
  return (select count(*)::integer from community_private.likes
          where post_id = p_post and not community_private.accounts_blocked(viewer,user_id));
end;
$$;

create function community_private.notify_reply(p_recipient uuid, p_reply uuid, p_post uuid)
returns void language plpgsql set search_path = '' as $$
declare
  unread_id uuid;
  link text := 'hocalist://community-post/' || p_post::text;
begin
  if not hocalist.notification_recipient_allowed(p_recipient)
      or exists (select from hocalist.notification_preferences where user_id=p_recipient and not messages) then
    return;
  end if;
  perform pg_advisory_xact_lock(hashtextextended('community-reply:' || p_post::text,0));
  select id into unread_id from hocalist.notifications
    where user_id=p_recipient and kind='new_message' and deep_link=link and read_at is null
      and created_at > clock_timestamp() - interval '5 minutes'
    order by created_at desc, id desc limit 1 for update;
  if unread_id is not null then
    update hocalist.notifications
    set title='New replies to your Community post',
        body='Open Community to read the new replies.',
        payload=jsonb_build_object('reply_count',coalesce((payload->>'reply_count')::int,1)+1)
    where id=unread_id;
  else
    perform hocalist.notification_emit(
      p_recipient, p_reply, 'new_message', p_post, 'New reply to your Community post',
      'Open Community to read the reply.', link, jsonb_build_object('reply_count',1)
    );
  end if;
end;
$$;

create or replace function hocalist.community_publish_at(p_id uuid, p_body text, p_lat integer, p_lon integer, p_parent uuid default null)
returns void language plpgsql security definer set search_path = '' as $$
declare
  viewer uuid := community_private.require_area(p_lat,p_lon);
  author uuid;
begin
  if p_parent is null then
    raise exception 'Use the Community post composer' using errcode='22023';
  end if;
  select author_id into author from community_private.posts where id=p_parent for key share;
  if not community_private.can_open(p_parent,viewer,p_lat,p_lon) then
    raise exception 'Post unavailable' using errcode='42501';
  end if;
  if author <> viewer then perform hocalist.report_block_check_pair(viewer,author); end if;
  insert into community_private.replies(id,post_id,author_id,body)
    values (p_id,p_parent,viewer,btrim(p_body)) on conflict (id) do nothing;
  if found and author <> viewer then
    perform community_private.notify_reply(author,p_id,p_parent);
  end if;
end;
$$;

-- Support already sends private case replies and resolution notifications.
insert into hocalist.support_reasons(code,label,sort_order)
values ('community_post','Community post',50) on conflict (code) do nothing;
alter table community_private.post_reports add column case_id uuid unique
  references hocalist.support_cases(id) on delete set null;

create function community_private.link_post_report()
returns trigger language plpgsql set search_path = '' as $$
begin
  insert into hocalist.support_cases(reporter_id,reason_code,body)
  values (new.reporter_id,'community_post',
    'Community post report: ' || replace(new.reason,'_',' ') || E'\n\n'
    || concat_ws(E'\n',new.post_snapshot->>'headline',new.post_snapshot->>'body'))
  returning id into new.case_id;
  return new;
end;
$$;
create trigger community_support_report before insert on community_private.post_reports
  for each row execute function community_private.link_post_report();

create or replace function hocalist.community_report_post_at(
  p_post uuid,p_reason text,p_lat integer,p_lon integer
) returns void language plpgsql security definer set search_path = '' as $$
declare viewer uuid := community_private.require_area(p_lat,p_lon);
begin
  if p_reason is null or p_reason not in ('spam','harassment','marketplace','other') then
    raise exception 'Invalid reason' using errcode='22023';
  end if;
  -- Serialize the reporter's retries before the trigger creates the linked case.
  perform pg_advisory_xact_lock(hashtextextended('community-report:' || viewer::text || ':' || p_post::text,0));
  if exists(select from community_private.post_reports where reporter_id=viewer and post_id=p_post) then
    return;
  end if;
  insert into community_private.post_reports(reporter_id,post_id,reason,post_snapshot)
  select viewer,p.id,p_reason,
    jsonb_build_object('author_id',p.author_id,'headline',p.headline,'body',p.body,'topic',p.topic)
  from community_private.posts p where p.id=p_post and p.author_id<>viewer
    and community_private.can_open(p.id,viewer,p_lat,p_lon);
  if not found then raise exception 'Post unavailable' using errcode='42501'; end if;
end;
$$;

create function community_private.post_words(p_text text)
returns text[] language sql immutable set search_path = '' as $$
  select array(select distinct word from regexp_split_to_table(btrim(lower(p_text)), '[^[:alnum:]]+') as word
               where word <> '' and word not in ('the','a','an','of','is','on','to','it','and','in','for'));
$$;

create function community_private.check_repeated_post(
  p_author uuid, p_body text, p_headline text, p_images bytea[], p_warned boolean
) returns void language plpgsql set search_path = '' as $$
declare
  old_post record;
  new_text text := btrim(regexp_replace(lower(concat_ws(' ',p_headline,p_body)), '[^[:alnum:]]+', ' ', 'g'));
  old_text text;
  new_words text[] := community_private.post_words(new_text);
  old_words text[];
  shared integer;
  similarity numeric;
  warning boolean := false;
begin
  for old_post in
    select id, headline, body from community_private.posts
    where author_id=p_author and created_at > clock_timestamp() - interval '5 minutes'
  loop
    old_text := btrim(regexp_replace(lower(concat_ws(' ',old_post.headline,old_post.body)), '[^[:alnum:]]+', ' ', 'g'));
    if new_text = old_text or btrim(regexp_replace(lower(p_body), '[^[:alnum:]]+', ' ', 'g'))
          = btrim(regexp_replace(lower(old_post.body), '[^[:alnum:]]+', ' ', 'g')) then
      raise exception 'Repeated Community post' using errcode = 'HC002';
    end if;
    old_words := community_private.post_words(old_text);
    if least(cardinality(new_words),cardinality(old_words)) < 5 then continue; end if;
    select count(*) into shared from unnest(new_words) as w(word) where w.word = any(old_words);
    similarity := shared::numeric / (cardinality(new_words) + cardinality(old_words) - shared);
    if similarity >= 0.88 or (
      similarity >= 0.50 and exists (
        select from community_private.post_photos f where f.post_id=old_post.id and f.jpeg=any(p_images)
      )
    ) then
      raise exception 'Repeated Community post' using errcode = 'HC002';
    end if;
    warning := warning or similarity >= 0.50;
  end loop;
  if warning and p_warned is not true then
    raise exception 'Similar Community post' using errcode = 'HC001';
  end if;
end;
$$;

create function hocalist.community_publish_checked_at(
  p_id uuid,p_body text,p_lat integer,p_lon integer,p_topic text,p_headline text,
  p_photos jsonb,p_acknowledge boolean
) returns void language plpgsql security definer set search_path = '' as $$
declare
  viewer uuid := community_private.require_area(p_lat,p_lon);
  images bytea[];
begin
  if p_topic is null or p_topic not in ('buying_advice','selling_tip','meetup_tip','purchase_story')
      or p_headline is null or char_length(btrim(p_headline)) not between 1 and 120
      or p_body is null or char_length(btrim(p_body)) not between 1 and 500
      or jsonb_typeof(p_photos) is distinct from 'array' then
    raise exception 'Invalid post details' using errcode='22023';
  end if;
  if jsonb_array_length(p_photos) > 4 or exists (
    select from jsonb_array_elements(p_photos) e
    where jsonb_typeof(e)<>'string' or length(e #>> '{}')>349528
  ) then
    raise exception 'Invalid post photos' using errcode='22023';
  end if;
  select coalesce(array_agg(decode(e.value,'base64') order by e.ordinality), array[]::bytea[])
    into images from jsonb_array_elements_text(p_photos) with ordinality as e;

  perform pg_advisory_xact_lock(hashtextextended('community-publish:' || viewer::text,0));
  if exists(select from community_private.posts where id=p_id) then
    if not exists (
      select from community_private.posts p where p.id=p_id and p.author_id=viewer
        and p.body=btrim(p_body) and p.headline=btrim(p_headline) and p.topic=p_topic
        and images = array(select f.jpeg from community_private.post_photos f where f.post_id=p.id order by f.position)
    ) then raise exception 'Post identity conflict' using errcode='22023'; end if;
    return;
  end if;

  perform community_private.check_repeated_post(viewer,p_body,p_headline,images,p_acknowledge);
  insert into community_private.posts(id,author_id,headline,body,topic,area_lat,area_lon)
    values (p_id,viewer,btrim(p_headline),btrim(p_body),p_topic,p_lat,p_lon);
  insert into community_private.post_photos(post_id,position,jpeg)
    select p_id,e.ordinality-1,e.jpeg from unnest(images) with ordinality as e(jpeg,ordinality);
end;
$$;

create or replace function hocalist.community_publish_card_at(
  p_id uuid,p_body text,p_lat integer,p_lon integer,p_topic text,p_headline text,p_photos jsonb
) returns void language sql security definer set search_path = '' as $$
  select hocalist.community_publish_checked_at(p_id,p_body,p_lat,p_lon,p_topic,p_headline,p_photos,false);
$$;

revoke all on function hocalist.community_publish_gallery_at(uuid,text,integer,integer,jsonb)
  from public,anon,authenticated;
revoke all on function community_private.accounts_blocked(uuid,uuid),
  community_private.notify_reply(uuid,uuid,uuid), community_private.link_post_report(),
  community_private.post_words(text), community_private.check_repeated_post(uuid,text,text,bytea[],boolean)
  from public,anon,authenticated;
revoke all on function hocalist.community_thread_at(uuid,integer,integer),
  hocalist.community_publish_checked_at(uuid,text,integer,integer,text,text,jsonb,boolean) from public,anon;
grant execute on function hocalist.community_thread_at(uuid,integer,integer),
  hocalist.community_publish_checked_at(uuid,text,integer,integer,text,text,jsonb,boolean) to authenticated;

-- Source: 20261221002416_community_my_posts_preview.sql
create or replace function community_private.feed_cards(p_lat integer, p_lon integer, saved_only boolean, own_only boolean)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare viewer uuid := community_private.require_area(p_lat, p_lon);
begin
  return (
    select coalesce(jsonb_agg(to_jsonb(n) order by n.created_at desc, n.id desc), '[]'::jsonb)
    from (
      select p.id, p.body, p.author_name, p.created_at, p.topic, p.headline,
        p.author_id = viewer as is_author, p.edit_version, coalesce(pref.saved, false) as saved,
        selected.id as takeaway_reply_id, selected.body as takeaway,
        avatar.image_media_id as avatar_media_id,
        (select count(*) from community_private.likes l where l.post_id = p.id and not community_private.accounts_blocked(viewer,l.user_id)) as likes,
        exists (select from community_private.likes l where l.post_id = p.id and l.user_id = viewer) as liked,
        (select count(*) from community_private.replies r where r.post_id = p.id and not community_private.accounts_blocked(viewer,r.author_id)) as replies,
        exists (select from community_private.post_photos f where f.post_id = p.id) as has_photo,
        (select count(*) from community_private.post_photos f where f.post_id = p.id) as photo_count
      from community_private.posts p
      left join community_private.post_preferences pref on pref.post_id = p.id and pref.user_id = viewer
      left join community_private.replies selected on selected.id = p.takeaway_reply_id and selected.post_id = p.id and not community_private.accounts_blocked(viewer,selected.author_id)
      left join lateral (
        select rp.image_media_id
        from hocalist.memberships m join hocalist.role_profiles rp on rp.membership_id = m.id
        where m.user_id = p.author_id and m.status = 'active' and rp.display_name = p.author_name
        order by m.updated_at desc, m.id limit 1
      ) avatar on true
      where (p.author_id = viewer or community_private.at_least_100_miles(p.area_lat,p.area_lon,p_lat,p_lon))
        and not community_private.accounts_blocked(viewer,p.author_id)
        and case when own_only then p.author_id = viewer
                 when saved_only then pref.saved is true
                 else pref.hidden is not true end
      order by p.created_at desc, p.id desc limit case when saved_only or own_only then null else 25 end
    ) n
  );
end;
$$;

revoke all on function community_private.feed_cards(integer,integer,boolean,boolean) from public,anon,authenticated;

create or replace function community_private.feed_cards(p_lat integer,p_lon integer,saved_only boolean)
returns jsonb language sql stable security definer set search_path = '' as $$
  select community_private.feed_cards(p_lat,p_lon,saved_only,false);
$$;

create function hocalist.community_my_posts_at(p_lat integer,p_lon integer)
returns jsonb language sql stable security definer set search_path = '' as $$
  select community_private.feed_cards(p_lat,p_lon,false,true);
$$;

revoke all on function hocalist.community_my_posts_at(integer,integer) from public,anon;
grant execute on function hocalist.community_my_posts_at(integer,integer) to authenticated;

-- Source: 20261221011705_community_report_evidence_preview.sql
insert into hocalist.support_reasons(code,label,sort_order)
values ('community_reply','Community reply',51) on conflict (code) do nothing;

create table community_private.report_evidence (
  case_id uuid primary key references hocalist.support_cases(id) on delete cascade,
  reporter_id uuid not null references auth.users(id) on delete cascade,
  post_id uuid not null,
  reply_id uuid,
  post_snapshot jsonb not null,
  reply_snapshot jsonb,
  photos bytea[] not null check (cardinality(photos) <= 4),
  captured_at timestamptz not null default now(),
  check ((reply_id is null) = (reply_snapshot is null))
);
alter table community_private.report_evidence enable row level security;
revoke all on community_private.report_evidence from public,anon,authenticated,service_role;
create unique index community_evidence_reply_reporter
  on community_private.report_evidence(reporter_id,reply_id) where reply_id is not null;

create function community_private.capture_report_evidence(
  p_case uuid,p_reporter uuid,p_post uuid,p_reply uuid,p_parent jsonb,p_response jsonb
) returns void language sql set search_path = '' as $$
  insert into community_private.report_evidence(
    case_id,reporter_id,post_id,reply_id,post_snapshot,reply_snapshot,photos
  )
  values (p_case,p_reporter,p_post,p_reply,p_parent,p_response,
    array(select jpeg from community_private.post_photos where post_id=p_post order by position));
$$;

create function community_private.snapshot_reported_post()
returns trigger language plpgsql set search_path = '' as $$
begin
  perform community_private.capture_report_evidence(
    new.case_id,new.reporter_id,new.post_id,null,new.post_snapshot,null
  );
  return new;
end;
$$;

create trigger community_report_post_evidence after insert on community_private.post_reports
for each row execute function community_private.snapshot_reported_post();

create or replace function hocalist.community_report_post_at(
  p_post uuid,p_reason text,p_lat integer,p_lon integer
) returns void language plpgsql security definer set search_path = '' as $$
declare
  viewer uuid := community_private.require_area(p_lat,p_lon);
  post community_private.posts%rowtype;
begin
  perform hocalist.support_assert_user();
  if p_reason is null or p_reason not in ('spam','harassment','marketplace','other') then
    raise exception 'Invalid reason' using errcode='22023';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('community-report:' || viewer::text || ':' || p_post::text,0));
  if exists(select from community_private.post_reports where reporter_id=viewer and post_id=p_post) then
    return;
  end if;
  -- Editing a post takes an update lock before replacing the photos.
  select * into post from community_private.posts where id=p_post for share;
  if not found or post.author_id=viewer or not community_private.can_open(p_post,viewer,p_lat,p_lon) then
    raise exception 'Post unavailable' using errcode='42501';
  end if;
  insert into community_private.post_reports(reporter_id,post_id,reason,post_snapshot)
  values (viewer,post.id,p_reason,jsonb_build_object(
    'author_id',post.author_id,'author_name',post.author_name,'headline',post.headline,
    'body',post.body,'topic',post.topic,'created_at',post.created_at
  ));
end;
$$;

create function hocalist.community_report_reply_at(
  p_post uuid,p_reply uuid,p_reason text,p_lat integer,p_lon integer
) returns void language plpgsql security definer set search_path = '' as $$
declare
  viewer uuid := community_private.require_area(p_lat,p_lon);
  parent community_private.posts%rowtype;
  reply community_private.replies%rowtype;
  report_case uuid;
begin
  perform hocalist.support_assert_user();
  if p_reason is null or p_reason not in ('spam','harassment','marketplace','other') then
    raise exception 'Invalid reason' using errcode='22023';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('community-reply-report:' || viewer::text || ':' || p_reply::text,0));
  if exists(select from community_private.report_evidence where reporter_id=viewer and reply_id=p_reply and post_id=p_post) then
    return;
  end if;
  select * into parent from community_private.posts where id=p_post for share;
  if not found or not community_private.can_open(p_post,viewer,p_lat,p_lon) then
    raise exception 'Reply unavailable' using errcode='42501';
  end if;
  select * into reply from community_private.replies where id=p_reply and post_id=p_post for share;
  if not found or reply.author_id=viewer or community_private.accounts_blocked(viewer,reply.author_id) then
    raise exception 'Reply unavailable' using errcode='42501';
  end if;

  insert into hocalist.support_cases(reporter_id,reason_code,body)
  values (viewer,'community_reply','Community reply report: ' || p_reason || E'\n\n' || reply.body)
  returning id into report_case;
  perform community_private.capture_report_evidence(report_case,viewer,p_post,p_reply,
    jsonb_build_object('author_id',parent.author_id,'author_name',parent.author_name,'headline',parent.headline,
      'body',parent.body,'topic',parent.topic,'created_at',parent.created_at),
    jsonb_build_object('author_id',reply.author_id,'author_name',reply.author_name,
      'body',reply.body,'created_at',reply.created_at));
end;
$$;

create function hocalist.admin_community_report_evidence(p_case_id uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  perform hocalist.marketplace_assert_admin(auth.uid());
  if coalesce(auth.jwt()->>'aal','') <> 'aal2' then
    raise exception 'admin_mfa_required' using errcode='42501';
  end if;
  return (
    select jsonb_build_object(
      'captured_at',e.captured_at,'post',e.post_snapshot,'reply',e.reply_snapshot,
      'photos',to_jsonb(array(select replace(encode(image,'base64'),chr(10),'')
                            from unnest(e.photos) as image))
    )
    from community_private.report_evidence e where e.case_id=p_case_id
  );
end;
$$;

create or replace function hocalist.community_replies_at(p_post uuid,p_lat integer,p_lon integer)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare viewer uuid := community_private.require_area(p_lat,p_lon);
begin
  if not community_private.can_open(p_post,viewer,p_lat,p_lon) then
    raise exception 'Post unavailable' using errcode='42501';
  end if;
  return (
    select coalesce(jsonb_agg(to_jsonb(r) order by r.created_at,r.id),'[]'::jsonb)
    from (
      select id,body,author_name,created_at,author_id=viewer as is_author
      from community_private.replies where post_id=p_post
        and not community_private.accounts_blocked(viewer,author_id)
      order by created_at desc,id desc limit 100
    ) r
  );
end;
$$;

revoke all on function community_private.capture_report_evidence(uuid,uuid,uuid,uuid,jsonb,jsonb),
  community_private.snapshot_reported_post() from public,anon,authenticated,service_role;
revoke all on function hocalist.community_report_reply_at(uuid,uuid,text,integer,integer),
  hocalist.admin_community_report_evidence(uuid) from public,anon,service_role;
grant execute on function hocalist.community_report_reply_at(uuid,uuid,text,integer,integer),
  hocalist.admin_community_report_evidence(uuid) to authenticated;

-- Source: 20261221014910_community_fifty_mile_preview.sql
-- Keep the existing private helper privileges and use approximate great-circle distance.

alter function community_private.at_least_100_miles(integer,integer,integer,integer) rename to meets_feed_distance;

create or replace function community_private.meets_feed_distance(a_lat integer, a_lon integer, b_lat integer, b_lon integer)
returns boolean language sql immutable strict set search_path = '' as $$
  select (
    power(sin(radians((b_lat - a_lat) / 20.0)), 2) +
    cos(radians(a_lat / 10.0)) * cos(radians(b_lat / 10.0)) *
    power(sin(radians((b_lon - a_lon) / 20.0)), 2)
  ) >= power(sin(50.0 / (2.0 * 3958.7613)), 2);
$$;

create or replace function community_private.can_open(p_post uuid, p_viewer uuid, p_lat integer, p_lon integer)
returns boolean language sql stable set search_path = '' as $$
  select exists (
    select from community_private.posts p where p.id = p_post
      and (p.author_id = p_viewer or community_private.meets_feed_distance(p.area_lat,p.area_lon,p_lat,p_lon))
      and not community_private.accounts_blocked(p_viewer,p.author_id)
  );
$$;

create or replace function community_private.feed_cards(p_lat integer, p_lon integer, saved_only boolean, own_only boolean)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare viewer uuid := community_private.require_area(p_lat, p_lon);
begin
  return (
    select coalesce(jsonb_agg(to_jsonb(n) order by n.created_at desc, n.id desc), '[]'::jsonb)
    from (
      select p.id, p.body, p.author_name, p.created_at, p.topic, p.headline,
        p.author_id = viewer as is_author, p.edit_version, coalesce(pref.saved, false) as saved,
        selected.id as takeaway_reply_id, selected.body as takeaway,
        avatar.image_media_id as avatar_media_id,
        (select count(*) from community_private.likes l where l.post_id = p.id and not community_private.accounts_blocked(viewer,l.user_id)) as likes,
        exists (select from community_private.likes l where l.post_id = p.id and l.user_id = viewer) as liked,
        (select count(*) from community_private.replies r where r.post_id = p.id and not community_private.accounts_blocked(viewer,r.author_id)) as replies,
        exists (select from community_private.post_photos f where f.post_id = p.id) as has_photo,
        (select count(*) from community_private.post_photos f where f.post_id = p.id) as photo_count
      from community_private.posts p
      left join community_private.post_preferences pref on pref.post_id = p.id and pref.user_id = viewer
      left join community_private.replies selected on selected.id = p.takeaway_reply_id and selected.post_id = p.id and not community_private.accounts_blocked(viewer,selected.author_id)
      left join lateral (
        select rp.image_media_id
        from hocalist.memberships m join hocalist.role_profiles rp on rp.membership_id = m.id
        where m.user_id = p.author_id and m.status = 'active' and rp.display_name = p.author_name
        order by m.updated_at desc, m.id limit 1
      ) avatar on true
      where (p.author_id = viewer or community_private.meets_feed_distance(p.area_lat,p.area_lon,p_lat,p_lon))
        and not community_private.accounts_blocked(viewer,p.author_id)
        and case when own_only then p.author_id = viewer
                 when saved_only then pref.saved is true
                 else pref.hidden is not true end
      order by p.created_at desc, p.id desc limit case when saved_only or own_only then null else 25 end
    ) n
  );
end;
$$;

-- Source: 20261221015628_community_nearby_feed_preview.sql
-- Keep the rpcs compatible with installed builds while removing location from Community.
create or replace function community_private.require_area(p_lat integer, p_lon integer)
returns uuid language plpgsql stable set search_path = '' as $$
declare viewer uuid := auth.uid();
begin
  if viewer is null then raise exception 'Sign-in required' using errcode = '42501'; end if;
  return viewer;
end;
$$;

create or replace function community_private.can_open(p_post uuid, p_viewer uuid, p_lat integer, p_lon integer)
returns boolean language sql stable set search_path = '' as $$
  select exists (
    select from community_private.posts p where p.id = p_post
      and not community_private.accounts_blocked(p_viewer,p.author_id)
  );
$$;

create or replace function community_private.feed_cards(p_lat integer, p_lon integer, saved_only boolean, own_only boolean)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare viewer uuid := community_private.require_area(p_lat, p_lon);
begin
  return (
    select coalesce(jsonb_agg(to_jsonb(n) order by n.created_at desc, n.id desc), '[]'::jsonb)
    from (
      select p.id, p.body, p.author_name, p.created_at, p.topic, p.headline,
        p.author_id = viewer as is_author, p.edit_version, coalesce(pref.saved, false) as saved,
        selected.id as takeaway_reply_id, selected.body as takeaway,
        avatar.image_media_id as avatar_media_id,
        (select count(*) from community_private.likes l where l.post_id = p.id and not community_private.accounts_blocked(viewer,l.user_id)) as likes,
        exists (select from community_private.likes l where l.post_id = p.id and l.user_id = viewer) as liked,
        (select count(*) from community_private.replies r where r.post_id = p.id and not community_private.accounts_blocked(viewer,r.author_id)) as replies,
        exists (select from community_private.post_photos f where f.post_id = p.id) as has_photo,
        (select count(*) from community_private.post_photos f where f.post_id = p.id) as photo_count
      from community_private.posts p
      left join community_private.post_preferences pref on pref.post_id = p.id and pref.user_id = viewer
      left join community_private.replies selected on selected.id = p.takeaway_reply_id and selected.post_id = p.id and not community_private.accounts_blocked(viewer,selected.author_id)
      left join lateral (
        select rp.image_media_id
        from hocalist.memberships m join hocalist.role_profiles rp on rp.membership_id = m.id
        where m.user_id = p.author_id and m.status = 'active' and rp.display_name = p.author_name
        order by m.updated_at desc, m.id limit 1
      ) avatar on true
      where not community_private.accounts_blocked(viewer,p.author_id)
        and case when own_only then p.author_id = viewer
                 when saved_only then pref.saved is true
                 else pref.hidden is not true end
      order by p.created_at desc, p.id desc limit case when saved_only or own_only then null else 25 end
    ) n
  );
end;
$$;

create or replace function hocalist.community_publish_checked_at(
  p_id uuid,p_body text,p_lat integer,p_lon integer,p_topic text,p_headline text,
  p_photos jsonb,p_acknowledge boolean
) returns void language plpgsql security definer set search_path = '' as $$
declare
  viewer uuid := community_private.require_area(p_lat,p_lon);
  images bytea[];
begin
  if p_topic is null or p_topic not in ('buying_advice','selling_tip','meetup_tip','purchase_story')
      or p_headline is null or char_length(btrim(p_headline)) not between 1 and 120
      or p_body is null or char_length(btrim(p_body)) not between 1 and 500
      or jsonb_typeof(p_photos) is distinct from 'array' then
    raise exception 'Invalid post details' using errcode='22023';
  end if;
  if jsonb_array_length(p_photos) > 4 or exists (
    select from jsonb_array_elements(p_photos) e
    where jsonb_typeof(e)<>'string' or length(e #>> '{}')>349528
  ) then
    raise exception 'Invalid post photos' using errcode='22023';
  end if;
  select coalesce(array_agg(decode(e.value,'base64') order by e.ordinality), array[]::bytea[])
    into images from jsonb_array_elements_text(p_photos) with ordinality as e;

  perform pg_advisory_xact_lock(hashtextextended('community-publish:' || viewer::text,0));
  if exists(select from community_private.posts where id=p_id) then
    if not exists (
      select from community_private.posts p where p.id=p_id and p.author_id=viewer
        and p.body=btrim(p_body) and p.headline=btrim(p_headline) and p.topic=p_topic
        and images = array(select f.jpeg from community_private.post_photos f where f.post_id=p.id order by f.position)
    ) then raise exception 'Post identity conflict' using errcode='22023'; end if;
    return;
  end if;

  perform community_private.check_repeated_post(viewer,p_body,p_headline,images,p_acknowledge);
  insert into community_private.posts(id,author_id,headline,body,topic,area_lat,area_lon)
    values (p_id,viewer,btrim(p_headline),btrim(p_body),p_topic,null,null);
  insert into community_private.post_photos(post_id,position,jpeg)
    select p_id,e.ordinality-1,e.jpeg from unnest(images) with ordinality as e(jpeg,ordinality);
end;
$$;

drop function community_private.meets_feed_distance(integer,integer,integer,integer);

-- Source: 20261221103525_community_admin_removal_preview.sql
create table community_private.report_removals (
  case_id uuid primary key references community_private.report_evidence(case_id) on delete cascade,
  actor_id uuid references auth.users(id) on delete set null,
  removed_at timestamptz not null default now()
);
alter table community_private.report_removals enable row level security;
revoke all on community_private.report_removals from public,anon,authenticated,service_role;

create or replace function hocalist.admin_community_report_evidence(p_case_id uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  perform hocalist.marketplace_assert_admin(auth.uid());
  if coalesce(auth.jwt()->>'aal','') <> 'aal2' then
    raise exception 'admin_mfa_required' using errcode='42501';
  end if;
  return (
    select jsonb_build_object(
      'captured_at',e.captured_at,'post',e.post_snapshot,'reply',e.reply_snapshot,
      'photos',to_jsonb(array(select replace(encode(image,'base64'),chr(10),'')
                            from unnest(e.photos) as image)),
      'content_available',case when e.reply_id is null then
        exists(select from community_private.posts p where p.id=e.post_id)
      else
        exists(select from community_private.replies r where r.id=e.reply_id and r.post_id=e.post_id)
      end,
      'removed_at', m.removed_at
    )
    from community_private.report_evidence e
    left join community_private.report_removals m on m.case_id=e.case_id
    where e.case_id=p_case_id
  );
end;
$$;

create or replace function hocalist.admin_remove_reported_community_content(p_case_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  actor uuid := auth.uid();
  c hocalist.support_cases%rowtype;
  e community_private.report_evidence%rowtype;
  removed_at timestamptz;
  update_message text;
  reviewed jsonb;
begin
  perform hocalist.marketplace_assert_admin(actor);
  if coalesce(auth.jwt()->>'aal','') <> 'aal2' then
    raise exception 'admin_mfa_required' using errcode='42501';
  end if;

  select * into c from hocalist.support_cases where id=p_case_id for update;
  select * into e from community_private.report_evidence where case_id=p_case_id;
  if not found or c.reporter_id is distinct from e.reporter_id
    or c.reason_code is distinct from (case when e.reply_id is null then 'community_post' else 'community_reply' end) then
    raise exception 'community_report_unavailable' using errcode='22023';
  end if;

  select m.removed_at into removed_at from community_private.report_removals m where m.case_id=p_case_id;
  if found then
    return jsonb_build_object('status','removed','removed_at',removed_at,
      'revision',c.revision,'response',c.response);
  end if;

  -- Resolve the target from the report evidence, never from browser-supplied content IDs.
  -- Lock the parent first because removing a reply can clear the parent takeaway.
  perform 1 from community_private.posts where id=e.post_id for update;
  if not found then
    return jsonb_build_object('status','already_unavailable');
  end if;
  if e.reply_id is null then
    delete from community_private.posts where id=e.post_id;
    update_message := 'We removed the Community post you reported.';
  else
    delete from community_private.replies where id=e.reply_id and post_id=e.post_id;
    update_message := 'We removed the Community reply you reported.';
  end if;
  if not found then
    return jsonb_build_object('status','already_unavailable');
  end if;

  insert into community_private.report_removals(case_id,actor_id) values(c.id,actor)
    returning report_removals.removed_at into removed_at;

  if c.response = update_message then
    update_message := update_message || ' Thank you for reporting it.';
  end if;
  -- Use the existing case update and reporter-only notification path.
  reviewed := hocalist.support_command('review','community-removal:' || c.id::text,
    jsonb_build_object('case_id',c.id,'expected_revision',c.revision,'status',c.status,'response',update_message));
  return jsonb_build_object('status','removed','removed_at',removed_at,
    'revision',reviewed->'revision','response',update_message);
end;
$$;

revoke all on function hocalist.admin_remove_reported_community_content(uuid) from public,anon,service_role;
grant execute on function hocalist.admin_remove_reported_community_content(uuid) to authenticated;

do $community_acl$
begin
  if has_schema_privilege('anon','community_private','usage')
      or has_schema_privilege('authenticated','community_private','usage')
      or has_function_privilege('anon','hocalist.community_feed_at(integer,integer)','execute')
      or has_function_privilege('anon','hocalist.admin_community_report_evidence(uuid)','execute')
      or has_function_privilege('anon','hocalist.admin_remove_reported_community_content(uuid)','execute')
      or not has_function_privilege('authenticated','hocalist.community_feed_at(integer,integer)','execute') then
    raise exception 'Community access grants differ from the reviewed settings';
  end if;
end;
$community_acl$;
notify pgrst,'reload schema';
commit;
