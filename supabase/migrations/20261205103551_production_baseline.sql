-- Lifebree production baseline
-- Snapshot source: Supabase production project zevkwfxjmfibqrxyjamq
-- Captured: 2026-12-05
-- This migration reconstructs application-owned schemas and configuration.
-- It intentionally does not copy production data or Supabase-managed schemas.
-- Storage object files are not included; only bucket metadata and policies are restored.

-- Custom role required by application schema/table/function ownership.
DO $role$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'app_owner') THEN
    EXECUTE 'CREATE ROLE app_owner';
  END IF;
END
$role$;

ALTER ROLE app_owner WITH NOINHERIT NOCREATEROLE NOCREATEDB NOLOGIN NOBYPASSRLS;
GRANT app_owner TO postgres;
ALTER ROLE anon SET statement_timeout TO '3s';
ALTER ROLE authenticated SET statement_timeout TO '8s';
ALTER ROLE authenticator SET statement_timeout TO '8s';




SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;


CREATE SCHEMA IF NOT EXISTS "app";


ALTER SCHEMA "app" OWNER TO "postgres";
GRANT CREATE ON SCHEMA "app" TO "app_owner";


COMMENT ON SCHEMA "app" IS 'Lifebree application-owned database objects.';



CREATE SCHEMA IF NOT EXISTS "app_private";


ALTER SCHEMA "app_private" OWNER TO "app_owner";


CREATE SCHEMA IF NOT EXISTS "public";


ALTER SCHEMA "public" OWNER TO "pg_database_owner";


COMMENT ON SCHEMA "public" IS 'standard public schema';



CREATE TYPE "public"."memorial_privacy" AS ENUM (
    'public',
    'family'
);


ALTER TYPE "public"."memorial_privacy" OWNER TO "postgres";


CREATE TYPE "public"."memorial_status" AS ENUM (
    'draft',
    'published',
    'archived'
);


ALTER TYPE "public"."memorial_status" OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "app"."accept_friend_request"("p_requester_id" "uuid") RETURNS "void"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO ''
    AS $$
declare
    v_actor uuid;
    v_requester uuid;
begin
    v_actor := coalesce(nullif(current_setting('request.jwt.claim.sub', true), ''), (nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'sub'))::uuid;

    if v_actor is null then
        raise exception 'Authentication required' using errcode = '28000';
    end if;

    if p_requester_id is null or p_requester_id = v_actor then
        raise exception 'Invalid friend request sender' using errcode = '22023';
    end if;

    if exists (
        select 1
        from app.blocks b
        where (b.blocker_id = v_actor and b.blocked_id = p_requester_id)
           or (b.blocker_id = p_requester_id and b.blocked_id = v_actor)
    ) then
        raise exception 'Relationship unavailable' using errcode = 'P0001';
    end if;

    delete from app.friend_requests r
    where r.requester_id = p_requester_id
      and r.recipient_id = v_actor
    returning r.requester_id into v_requester;

    if v_requester is null then
        raise exception 'Friend request not found' using errcode = 'P0001';
    end if;

    insert into app.friendships (user_low_id, user_high_id)
    values (least(v_actor, p_requester_id), greatest(v_actor, p_requester_id))
    on conflict do nothing;
end;
$$;


ALTER FUNCTION "app"."accept_friend_request"("p_requester_id" "uuid") OWNER TO "app_owner";


CREATE OR REPLACE FUNCTION "app"."block_user"("p_blocked_id" "uuid") RETURNS "void"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO ''
    AS $$
declare
    v_actor uuid;
begin
    v_actor := coalesce(nullif(current_setting('request.jwt.claim.sub', true), ''), (nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'sub'))::uuid;

    if v_actor is null then
        raise exception 'Authentication required' using errcode = '28000';
    end if;

    if p_blocked_id is null or p_blocked_id = v_actor then
        raise exception 'Invalid block target' using errcode = '22023';
    end if;

    insert into app.blocks (blocker_id, blocked_id)
    values (v_actor, p_blocked_id)
    on conflict do nothing;

    delete from app.friend_requests
    where (requester_id = v_actor and recipient_id = p_blocked_id)
       or (requester_id = p_blocked_id and recipient_id = v_actor);

    delete from app.friendships
    where user_low_id = least(v_actor, p_blocked_id)
      and user_high_id = greatest(v_actor, p_blocked_id);

    delete from app.follows
    where (follower_id = v_actor and followed_id = p_blocked_id)
       or (follower_id = p_blocked_id and followed_id = v_actor);
end;
$$;


ALTER FUNCTION "app"."block_user"("p_blocked_id" "uuid") OWNER TO "app_owner";


CREATE OR REPLACE FUNCTION "app"."cancel_friend_request"("p_recipient_id" "uuid") RETURNS "void"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO ''
    AS $$
declare
    v_actor uuid;
begin
    v_actor := coalesce(nullif(current_setting('request.jwt.claim.sub', true), ''), (nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'sub'))::uuid;

    if v_actor is null then
        raise exception 'Authentication required' using errcode = '28000';
    end if;

    if p_recipient_id is null or p_recipient_id = v_actor then
        raise exception 'Invalid friend request recipient' using errcode = '22023';
    end if;

    delete from app.friend_requests
    where requester_id = v_actor
      and recipient_id = p_recipient_id;
end;
$$;


ALTER FUNCTION "app"."cancel_friend_request"("p_recipient_id" "uuid") OWNER TO "app_owner";


CREATE OR REPLACE FUNCTION "app"."decline_friend_request"("p_requester_id" "uuid") RETURNS "void"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO ''
    AS $$
declare
    v_actor uuid;
begin
    v_actor := coalesce(nullif(current_setting('request.jwt.claim.sub', true), ''), (nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'sub'))::uuid;

    if v_actor is null then
        raise exception 'Authentication required' using errcode = '28000';
    end if;

    if p_requester_id is null or p_requester_id = v_actor then
        raise exception 'Invalid friend request sender' using errcode = '22023';
    end if;

    delete from app.friend_requests
    where requester_id = p_requester_id
      and recipient_id = v_actor;
end;
$$;


ALTER FUNCTION "app"."decline_friend_request"("p_requester_id" "uuid") OWNER TO "app_owner";


CREATE OR REPLACE FUNCTION "app"."follow_user"("p_followed_id" "uuid") RETURNS "void"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO ''
    AS $$
declare
    v_actor uuid;
begin
    v_actor := coalesce(
        nullif(current_setting('request.jwt.claim.sub', true), ''),
        (
            nullif(current_setting('request.jwt.claims', true), '')::jsonb
            ->> 'sub'
        )
    )::uuid;

    if v_actor is null then
        raise exception 'Authentication required' using errcode = '28000';
    end if;

    if p_followed_id is null or p_followed_id = v_actor then
        raise exception 'Invalid follow target' using errcode = '22023';
    end if;

    if not exists (
        select 1
        from app.profiles p
        where p.id = p_followed_id
          and p.follow_policy = 'anyone'
    ) then
        raise exception 'Relationship unavailable' using errcode = 'P0001';
    end if;

    if exists (
        select 1
        from app.blocks b
        where (b.blocker_id = v_actor and b.blocked_id = p_followed_id)
           or (b.blocker_id = p_followed_id and b.blocked_id = v_actor)
    ) then
        raise exception 'Relationship unavailable' using errcode = 'P0001';
    end if;

    insert into app.follows (follower_id, followed_id)
    values (v_actor, p_followed_id)
    on conflict do nothing;
end;
$$;


ALTER FUNCTION "app"."follow_user"("p_followed_id" "uuid") OWNER TO "app_owner";


CREATE OR REPLACE FUNCTION "app"."get_profile"("p_profile_id" "uuid") RETURNS TABLE("id" "uuid", "username" "text", "display_name" "text", "bio" "text")
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO ''
    AS $$
declare
    v_actor uuid;
begin
    v_actor := coalesce(
        nullif(current_setting('request.jwt.claim.sub', true), ''),
        (
            nullif(current_setting('request.jwt.claims', true), '')::jsonb
            ->> 'sub'
        )
    )::uuid;

    return query
    select p.id, p.username, p.display_name, p.bio
    from app.profiles p
    where p.id = p_profile_id
      and (
          p.id = v_actor
          or p.profile_visibility = 'public'
          or (
              p.profile_visibility = 'friends_only'
              and v_actor is not null
              and exists (
                  select 1
                  from app.friendships f
                  where f.user_low_id = least(v_actor, p.id)
                    and f.user_high_id = greatest(v_actor, p.id)
              )
          )
      )
      and (
          v_actor is null
          or not exists (
              select 1
              from app.blocks b
              where (b.blocker_id = v_actor and b.blocked_id = p.id)
                 or (b.blocker_id = p.id and b.blocked_id = v_actor)
          )
      );
end;
$$;


ALTER FUNCTION "app"."get_profile"("p_profile_id" "uuid") OWNER TO "app_owner";


CREATE OR REPLACE FUNCTION "app"."send_friend_request"("p_recipient_id" "uuid") RETURNS "void"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO ''
    AS $$
declare
    v_actor uuid;
begin
    v_actor := coalesce(
        nullif(current_setting('request.jwt.claim.sub', true), ''),
        (
            nullif(current_setting('request.jwt.claims', true), '')::jsonb
            ->> 'sub'
        )
    )::uuid;

    if v_actor is null then
        raise exception 'Authentication required' using errcode = '28000';
    end if;

    if p_recipient_id is null or p_recipient_id = v_actor then
        raise exception 'Invalid friend request recipient' using errcode = '22023';
    end if;

    if not exists (
        select 1
        from app.profiles p
        where p.id = p_recipient_id
          and p.friend_request_policy = 'anyone'
    ) then
        raise exception 'Relationship unavailable' using errcode = 'P0001';
    end if;

    if exists (
        select 1
        from app.blocks b
        where (b.blocker_id = v_actor and b.blocked_id = p_recipient_id)
           or (b.blocker_id = p_recipient_id and b.blocked_id = v_actor)
    ) then
        raise exception 'Relationship unavailable' using errcode = 'P0001';
    end if;

    if exists (
        select 1
        from app.friendships f
        where f.user_low_id = least(v_actor, p_recipient_id)
          and f.user_high_id = greatest(v_actor, p_recipient_id)
    ) then
        raise exception 'Already friends' using errcode = 'P0001';
    end if;

    if exists (
        select 1
        from app.friend_requests r
        where r.requester_id = p_recipient_id
          and r.recipient_id = v_actor
    ) then
        raise exception 'A friend request has already been received'
            using errcode = 'P0001';
    end if;

    insert into app.friend_requests (requester_id, recipient_id)
    values (v_actor, p_recipient_id)
    on conflict do nothing;
end;
$$;


ALTER FUNCTION "app"."send_friend_request"("p_recipient_id" "uuid") OWNER TO "app_owner";


CREATE OR REPLACE FUNCTION "app"."unblock_user"("p_blocked_id" "uuid") RETURNS "void"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO ''
    AS $$
declare
    v_actor uuid;
begin
    v_actor := coalesce(nullif(current_setting('request.jwt.claim.sub', true), ''), (nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'sub'))::uuid;

    if v_actor is null then
        raise exception 'Authentication required' using errcode = '28000';
    end if;

    if p_blocked_id is null or p_blocked_id = v_actor then
        raise exception 'Invalid block target' using errcode = '22023';
    end if;

    delete from app.blocks
    where blocker_id = v_actor
      and blocked_id = p_blocked_id;
end;
$$;


ALTER FUNCTION "app"."unblock_user"("p_blocked_id" "uuid") OWNER TO "app_owner";


CREATE OR REPLACE FUNCTION "app"."unfollow_user"("p_followed_id" "uuid") RETURNS "void"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO ''
    AS $$
declare
    v_actor uuid;
begin
    v_actor := coalesce(nullif(current_setting('request.jwt.claim.sub', true), ''), (nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'sub'))::uuid;

    if v_actor is null then
        raise exception 'Authentication required' using errcode = '28000';
    end if;

    if p_followed_id is null or p_followed_id = v_actor then
        raise exception 'Invalid follow target' using errcode = '22023';
    end if;

    delete from app.follows
    where follower_id = v_actor
      and followed_id = p_followed_id;
end;
$$;


ALTER FUNCTION "app"."unfollow_user"("p_followed_id" "uuid") OWNER TO "app_owner";


CREATE OR REPLACE FUNCTION "app_private"."handle_new_auth_user"() RETURNS "trigger"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO ''
    AS $$
BEGIN
    IF NEW.is_anonymous IS TRUE THEN
        RETURN NEW;
    END IF;

    INSERT INTO app.profiles (id)
    VALUES (NEW.id)
    ON CONFLICT (id) DO NOTHING;

    RETURN NEW;
END;
$$;


ALTER FUNCTION "app_private"."handle_new_auth_user"() OWNER TO "app_owner";


CREATE OR REPLACE FUNCTION "app_private"."set_updated_at"() RETURNS "trigger"
    LANGUAGE "plpgsql"
    SET "search_path" TO ''
    AS $$
BEGIN
    NEW.updated_at := pg_catalog.now();
    RETURN NEW;
END;
$$;


ALTER FUNCTION "app_private"."set_updated_at"() OWNER TO "app_owner";


CREATE OR REPLACE FUNCTION "public"."create_memorial_idempotently"("p_creation_request_id" "uuid", "p_name" "text", "p_date_of_birth" "date", "p_date_of_death" "date", "p_biography" "text", "p_portrait_url" "text", "p_privacy" "public"."memorial_privacy", "p_family_access_code" "text", "p_status" "public"."memorial_status", "p_published_at" timestamp with time zone, "p_sections" "jsonb", "p_allow_search_indexing" boolean) RETURNS "uuid"
    LANGUAGE "plpgsql"
    SET "search_path" TO ''
    AS $$
DECLARE
  v_owner_id uuid;
  v_memorial_id uuid;
  v_section jsonb;
BEGIN
  v_owner_id := auth.uid();

  IF v_owner_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  IF p_creation_request_id IS NULL THEN
    RAISE EXCEPTION 'Creation request ID is required';
  END IF;

  IF p_sections IS NULL OR jsonb_typeof(p_sections) <> 'array' THEN
    RAISE EXCEPTION 'Sections must be a JSON array';
  END IF;

  FOR v_section IN SELECT value FROM jsonb_array_elements(p_sections)
  LOOP
    IF jsonb_typeof(v_section) <> 'object'
       OR jsonb_typeof(v_section->'title') <> 'string'
       OR jsonb_typeof(v_section->'content') <> 'string' THEN
      RAISE EXCEPTION 'Each section must contain string title and content';
    END IF;
  END LOOP;

  INSERT INTO public.memorials (
    owner_id, creation_request_id, name, date_of_birth, date_of_death,
    biography, portrait_url, privacy, family_access_code, status,
    published_at, allow_search_indexing
  )
  VALUES (
    v_owner_id, p_creation_request_id, p_name, p_date_of_birth, p_date_of_death,
    p_biography, p_portrait_url, p_privacy, p_family_access_code, p_status,
    p_published_at, COALESCE(p_allow_search_indexing, false)
  )
  ON CONFLICT (owner_id, creation_request_id) DO NOTHING
  RETURNING id INTO v_memorial_id;

  IF v_memorial_id IS NULL THEN
    SELECT id INTO v_memorial_id
    FROM public.memorials
    WHERE owner_id = v_owner_id
      AND creation_request_id = p_creation_request_id;
    RETURN v_memorial_id;
  END IF;

  INSERT INTO public.memorial_sections (memorial_id, title, content, position)
  SELECT
    v_memorial_id,
    section->>'title',
    section->>'content',
    COALESCE((section->>'position')::integer, ordinality::integer - 1)
  FROM jsonb_array_elements(p_sections) WITH ORDINALITY AS items(section, ordinality);

  RETURN v_memorial_id;
END;
$$;


ALTER FUNCTION "public"."create_memorial_idempotently"("p_creation_request_id" "uuid", "p_name" "text", "p_date_of_birth" "date", "p_date_of_death" "date", "p_biography" "text", "p_portrait_url" "text", "p_privacy" "public"."memorial_privacy", "p_family_access_code" "text", "p_status" "public"."memorial_status", "p_published_at" timestamp with time zone, "p_sections" "jsonb", "p_allow_search_indexing" boolean) OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."get_my_profile_avatar"() RETURNS TABLE("avatar_url" "text")
    LANGUAGE "sql" STABLE SECURITY DEFINER
    SET "search_path" TO ''
    AS $$
  SELECT p.avatar_url FROM app.profiles AS p WHERE p.id = (SELECT auth.uid());
$$;


ALTER FUNCTION "public"."get_my_profile_avatar"() OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."get_my_profile_preferences"() RETURNS TABLE("profile_visibility" "text", "friend_request_policy" "text", "follow_policy" "text")
    LANGUAGE "sql" STABLE SECURITY DEFINER
    SET "search_path" TO ''
    AS $$
  SELECT
    p.profile_visibility,
    p.friend_request_policy,
    p.follow_policy
  FROM app.profiles AS p
  WHERE p.id = (SELECT auth.uid());
$$;


ALTER FUNCTION "public"."get_my_profile_preferences"() OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."get_social_author_profiles"("p_author_ids" "uuid"[]) RETURNS TABLE("id" "uuid", "display_name" "text", "username" "text", "avatar_url" "text")
    LANGUAGE "sql" STABLE SECURITY DEFINER
    SET "search_path" TO ''
    AS $$
  SELECT p.id, p.display_name, p.username, p.avatar_url
  FROM app.profiles AS p
  WHERE p.id = ANY(COALESCE(p_author_ids, ARRAY[]::uuid[]))
    AND (p.profile_visibility = 'public' OR p.id = (SELECT auth.uid()));
$$;


ALTER FUNCTION "public"."get_social_author_profiles"("p_author_ids" "uuid"[]) OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."save_memorial_atomically"("p_memorial_id" "uuid", "p_name" "text", "p_date_of_birth" "date", "p_date_of_death" "date", "p_biography" "text", "p_portrait_url" "text", "p_privacy" "public"."memorial_privacy", "p_family_access_code" "text", "p_status" "public"."memorial_status", "p_published_at" timestamp with time zone, "p_sections" "jsonb", "p_allow_search_indexing" boolean) RETURNS "void"
    LANGUAGE "plpgsql"
    SET "search_path" TO ''
    AS $$
DECLARE
  v_owner_id uuid;
  v_section jsonb;
BEGIN
  v_owner_id := auth.uid();

  IF v_owner_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  IF p_sections IS NULL OR jsonb_typeof(p_sections) <> 'array' THEN
    RAISE EXCEPTION 'Sections must be a JSON array';
  END IF;

  FOR v_section IN SELECT value FROM jsonb_array_elements(p_sections)
  LOOP
    IF jsonb_typeof(v_section) <> 'object'
       OR jsonb_typeof(v_section->'title') <> 'string'
       OR jsonb_typeof(v_section->'content') <> 'string' THEN
      RAISE EXCEPTION 'Each section must contain string title and content';
    END IF;
  END LOOP;

  PERFORM 1
  FROM public.memorials
  WHERE id = p_memorial_id AND owner_id = v_owner_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Memorial not found or access denied';
  END IF;

  UPDATE public.memorials
  SET name = p_name,
      date_of_birth = p_date_of_birth,
      date_of_death = p_date_of_death,
      biography = p_biography,
      portrait_url = p_portrait_url,
      privacy = p_privacy,
      family_access_code = p_family_access_code,
      status = p_status,
      published_at = p_published_at,
      allow_search_indexing = COALESCE(p_allow_search_indexing, false),
      updated_at = now()
  WHERE id = p_memorial_id;

  DELETE FROM public.memorial_sections
  WHERE memorial_id = p_memorial_id;

  INSERT INTO public.memorial_sections (memorial_id, title, content, position)
  SELECT
    p_memorial_id,
    section->>'title',
    section->>'content',
    COALESCE((section->>'position')::integer, ordinality::integer - 1)
  FROM jsonb_array_elements(p_sections) WITH ORDINALITY AS items(section, ordinality);
END;
$$;


ALTER FUNCTION "public"."save_memorial_atomically"("p_memorial_id" "uuid", "p_name" "text", "p_date_of_birth" "date", "p_date_of_death" "date", "p_biography" "text", "p_portrait_url" "text", "p_privacy" "public"."memorial_privacy", "p_family_access_code" "text", "p_status" "public"."memorial_status", "p_published_at" timestamp with time zone, "p_sections" "jsonb", "p_allow_search_indexing" boolean) OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."set_lifebree_post_author_name"() RETURNS "trigger"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO ''
    AS $$
begin
  select coalesce(
    nullif(pg_catalog.btrim(u.raw_user_meta_data->>'full_name'), ''),
    nullif(pg_catalog.btrim(u.raw_user_meta_data->>'name'), ''),
    split_part(u.email, '@', 1),
    'Lifebree member'
  )
  into new.author_name
  from auth.users u
  where u.id = new.author_id;
  return new;
end;
$$;


ALTER FUNCTION "public"."set_lifebree_post_author_name"() OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."toggle_memorial_candle"("p_memorial_id" "uuid", "p_visitor_id" "uuid") RETURNS TABLE("action" "text", "candle_id" "uuid")
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO ''
    AS $$
DECLARE
  v_existing_candle_id uuid;
  v_new_candle_id uuid;
BEGIN
  IF p_visitor_id IS NULL THEN
    RAISE EXCEPTION 'Visitor ID is required';
  END IF;

  PERFORM 1
  FROM public.memorials
  WHERE id = p_memorial_id
    AND status = 'published'
    AND privacy = 'public'
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Memorial is not available for public candle interactions';
  END IF;

  SELECT id INTO v_existing_candle_id
  FROM public.memorial_candles
  WHERE memorial_id = p_memorial_id
    AND visitor_id = p_visitor_id
  LIMIT 1;

  IF v_existing_candle_id IS NOT NULL THEN
    DELETE FROM public.memorial_candles WHERE id = v_existing_candle_id;
    RETURN QUERY SELECT 'extinguished'::text, v_existing_candle_id;
    RETURN;
  END IF;

  INSERT INTO public.memorial_candles (memorial_id, visitor_id)
  VALUES (p_memorial_id, p_visitor_id)
  RETURNING id INTO v_new_candle_id;

  RETURN QUERY SELECT 'lit'::text, v_new_candle_id;
END;
$$;


ALTER FUNCTION "public"."toggle_memorial_candle"("p_memorial_id" "uuid", "p_visitor_id" "uuid") OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."update_my_profile_avatar"("p_avatar_url" "text") RETURNS "void"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO ''
    AS $$
DECLARE
  v_user_id uuid := (SELECT auth.uid());
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE = '28000';
  END IF;
  IF p_avatar_url IS NOT NULL AND (
    length(p_avatar_url) > 2048
    OR p_avatar_url NOT LIKE ('%/storage/v1/object/public/profile-avatars/' || v_user_id::text || '/%')
  ) THEN
    RAISE EXCEPTION 'Invalid profile avatar URL' USING ERRCODE = '22023';
  END IF;
  UPDATE app.profiles
  SET avatar_url = p_avatar_url, updated_at = pg_catalog.now()
  WHERE id = v_user_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Profile not found' USING ERRCODE = 'P0002';
  END IF;
END;
$$;


ALTER FUNCTION "public"."update_my_profile_avatar"("p_avatar_url" "text") OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."update_my_profile_preferences"("p_profile_visibility" "text", "p_friend_request_policy" "text", "p_follow_policy" "text") RETURNS "void"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO ''
    AS $$
DECLARE
  v_user_id uuid := (SELECT auth.uid());
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required'
      USING ERRCODE = '28000';
  END IF;

  UPDATE app.profiles
  SET
    profile_visibility = p_profile_visibility,
    friend_request_policy = p_friend_request_policy,
    follow_policy = p_follow_policy,
    updated_at = pg_catalog.now()
  WHERE id = v_user_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Profile not found'
      USING ERRCODE = 'P0002';
  END IF;
END;
$$;


ALTER FUNCTION "public"."update_my_profile_preferences"("p_profile_visibility" "text", "p_friend_request_policy" "text", "p_follow_policy" "text") OWNER TO "postgres";

SET default_tablespace = '';

SET default_table_access_method = "heap";


CREATE TABLE IF NOT EXISTS "app"."blocks" (
    "blocker_id" "uuid" NOT NULL,
    "blocked_id" "uuid" NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    CONSTRAINT "blocks_no_self_block" CHECK (("blocker_id" <> "blocked_id"))
);


ALTER TABLE "app"."blocks" OWNER TO "app_owner";


CREATE TABLE IF NOT EXISTS "app"."follows" (
    "follower_id" "uuid" NOT NULL,
    "followed_id" "uuid" NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    CONSTRAINT "follows_no_self_follow" CHECK (("follower_id" <> "followed_id"))
);


ALTER TABLE "app"."follows" OWNER TO "app_owner";


CREATE TABLE IF NOT EXISTS "app"."friend_requests" (
    "requester_id" "uuid" NOT NULL,
    "recipient_id" "uuid" NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    CONSTRAINT "friend_requests_no_self_request" CHECK (("requester_id" <> "recipient_id"))
);


ALTER TABLE "app"."friend_requests" OWNER TO "app_owner";


CREATE TABLE IF NOT EXISTS "app"."friendships" (
    "user_low_id" "uuid" NOT NULL,
    "user_high_id" "uuid" NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    CONSTRAINT "friendships_canonical_pair" CHECK (("user_low_id" < "user_high_id"))
);


ALTER TABLE "app"."friendships" OWNER TO "app_owner";


CREATE TABLE IF NOT EXISTS "app"."profiles" (
    "id" "uuid" NOT NULL,
    "username" "text",
    "display_name" "text",
    "bio" "text",
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "profile_visibility" "text" DEFAULT 'public'::"text" NOT NULL,
    "friend_request_policy" "text" DEFAULT 'anyone'::"text" NOT NULL,
    "follow_policy" "text" DEFAULT 'anyone'::"text" NOT NULL,
    "avatar_url" "text",
    CONSTRAINT "profiles_bio_length" CHECK ((("bio" IS NULL) OR ("char_length"("bio") <= 500))),
    CONSTRAINT "profiles_display_name_valid" CHECK ((("display_name" IS NULL) OR ((("char_length"("display_name") >= 1) AND ("char_length"("display_name") <= 80)) AND ("display_name" = "btrim"("display_name"))))),
    CONSTRAINT "profiles_follow_policy_valid" CHECK (("follow_policy" = ANY (ARRAY['anyone'::"text", 'no_one'::"text"]))),
    CONSTRAINT "profiles_friend_request_policy_valid" CHECK (("friend_request_policy" = ANY (ARRAY['anyone'::"text", 'no_one'::"text"]))),
    CONSTRAINT "profiles_username_format" CHECK ((("username" IS NULL) OR ("username" ~ '^[a-z0-9_]{3,30}$'::"text"))),
    CONSTRAINT "profiles_visibility_valid" CHECK (("profile_visibility" = ANY (ARRAY['public'::"text", 'friends_only'::"text", 'private'::"text"])))
);


ALTER TABLE "app"."profiles" OWNER TO "app_owner";


COMMENT ON TABLE "app"."profiles" IS 'Lifebree user profile information linked to Supabase Auth identities.';



COMMENT ON COLUMN "app"."profiles"."id" IS 'References the authoritative identity in auth.users.';



CREATE TABLE IF NOT EXISTS "public"."lifebree_post_comments" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "post_id" "uuid" NOT NULL,
    "author_id" "uuid" NOT NULL,
    "author_name" "text" DEFAULT 'Lifebree member'::"text" NOT NULL,
    "content" "text" NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    CONSTRAINT "lifebree_post_comments_content_check" CHECK ((("char_length"("btrim"("content")) >= 1) AND ("char_length"("btrim"("content")) <= 2000)))
);


ALTER TABLE "public"."lifebree_post_comments" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."lifebree_post_likes" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "post_id" "uuid" NOT NULL,
    "user_id" "uuid" NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL
);


ALTER TABLE "public"."lifebree_post_likes" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."lifebree_post_reposts" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "post_id" "uuid" NOT NULL,
    "user_id" "uuid" NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL
);


ALTER TABLE "public"."lifebree_post_reposts" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."lifebree_posts" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "author_id" "uuid" NOT NULL,
    "author_name" "text" DEFAULT 'Lifebree member'::"text" NOT NULL,
    "channel" "text" NOT NULL,
    "content" "text" NOT NULL,
    "media_url" "text",
    "visibility" "text" DEFAULT 'private'::"text" NOT NULL,
    "repost_of_id" "uuid",
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    CONSTRAINT "lifebree_posts_channel_check" CHECK (("channel" = ANY (ARRAY['legacy'::"text", 'lifestyle'::"text"]))),
    CONSTRAINT "lifebree_posts_content_check" CHECK ((("char_length"("btrim"("content")) >= 1) AND ("char_length"("btrim"("content")) <= 5000))),
    CONSTRAINT "lifebree_posts_visibility_check" CHECK (("visibility" = ANY (ARRAY['public'::"text", 'private'::"text"])))
);


ALTER TABLE "public"."lifebree_posts" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."memorial_candles" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "memorial_id" "uuid" NOT NULL,
    "name" "text",
    "message" "text",
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "visitor_id" "uuid"
);


ALTER TABLE "public"."memorial_candles" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."memorial_events" (
    "id" bigint NOT NULL,
    "memorial_id" "uuid" NOT NULL,
    "event_type" "text" NOT NULL,
    "metadata" "jsonb" DEFAULT '{}'::"jsonb" NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL
);


ALTER TABLE "public"."memorial_events" OWNER TO "postgres";


ALTER TABLE "public"."memorial_events" ALTER COLUMN "id" ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME "public"."memorial_events_id_seq"
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);



CREATE TABLE IF NOT EXISTS "public"."memorial_sections" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "memorial_id" "uuid" NOT NULL,
    "title" "text" NOT NULL,
    "content" "text" DEFAULT ''::"text" NOT NULL,
    "position" integer DEFAULT 0 NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT "now"() NOT NULL
);


ALTER TABLE "public"."memorial_sections" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."memorial_tributes" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "memorial_id" "uuid" NOT NULL,
    "name" "text",
    "relationship" "text",
    "message" "text" NOT NULL,
    "approved" boolean DEFAULT false NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "message_type" "text" DEFAULT 'tribute'::"text" NOT NULL,
    CONSTRAINT "memorial_tributes_message_type_check" CHECK (("message_type" = ANY (ARRAY['memory'::"text", 'story'::"text", 'reflection'::"text", 'tribute'::"text", 'condolence'::"text"])))
);


ALTER TABLE "public"."memorial_tributes" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."memorials" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "owner_id" "uuid" NOT NULL,
    "slug" "text",
    "name" "text" NOT NULL,
    "date_of_birth" "date",
    "date_of_death" "date",
    "biography" "text",
    "portrait_url" "text",
    "privacy" "public"."memorial_privacy" DEFAULT 'public'::"public"."memorial_privacy" NOT NULL,
    "status" "public"."memorial_status" DEFAULT 'draft'::"public"."memorial_status" NOT NULL,
    "family_access_code" "text",
    "published_at" timestamp with time zone,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "creation_request_id" "uuid",
    "allow_search_indexing" boolean DEFAULT false NOT NULL
);


ALTER TABLE "public"."memorials" OWNER TO "postgres";


ALTER TABLE ONLY "app"."blocks"
    ADD CONSTRAINT "blocks_pkey" PRIMARY KEY ("blocker_id", "blocked_id");



ALTER TABLE ONLY "app"."follows"
    ADD CONSTRAINT "follows_pkey" PRIMARY KEY ("follower_id", "followed_id");



ALTER TABLE ONLY "app"."friend_requests"
    ADD CONSTRAINT "friend_requests_pkey" PRIMARY KEY ("requester_id", "recipient_id");



ALTER TABLE ONLY "app"."friendships"
    ADD CONSTRAINT "friendships_pkey" PRIMARY KEY ("user_low_id", "user_high_id");



ALTER TABLE ONLY "app"."profiles"
    ADD CONSTRAINT "profiles_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."lifebree_post_comments"
    ADD CONSTRAINT "lifebree_post_comments_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."lifebree_post_likes"
    ADD CONSTRAINT "lifebree_post_likes_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."lifebree_post_likes"
    ADD CONSTRAINT "lifebree_post_likes_post_id_user_id_key" UNIQUE ("post_id", "user_id");



ALTER TABLE ONLY "public"."lifebree_post_reposts"
    ADD CONSTRAINT "lifebree_post_reposts_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."lifebree_post_reposts"
    ADD CONSTRAINT "lifebree_post_reposts_post_id_user_id_key" UNIQUE ("post_id", "user_id");



ALTER TABLE ONLY "public"."lifebree_posts"
    ADD CONSTRAINT "lifebree_posts_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."memorial_candles"
    ADD CONSTRAINT "memorial_candles_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."memorial_events"
    ADD CONSTRAINT "memorial_events_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."memorial_sections"
    ADD CONSTRAINT "memorial_sections_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."memorial_tributes"
    ADD CONSTRAINT "memorial_tributes_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."memorials"
    ADD CONSTRAINT "memorials_owner_creation_request_key" UNIQUE ("owner_id", "creation_request_id");



ALTER TABLE ONLY "public"."memorials"
    ADD CONSTRAINT "memorials_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."memorials"
    ADD CONSTRAINT "memorials_slug_key" UNIQUE ("slug");



CREATE INDEX "blocks_blocked_id_idx" ON "app"."blocks" USING "btree" ("blocked_id");



CREATE INDEX "follows_followed_created_at_idx" ON "app"."follows" USING "btree" ("followed_id", "created_at" DESC);



CREATE INDEX "friend_requests_recipient_created_at_idx" ON "app"."friend_requests" USING "btree" ("recipient_id", "created_at" DESC);



CREATE UNIQUE INDEX "friend_requests_unique_unordered_pair" ON "app"."friend_requests" USING "btree" (LEAST("requester_id", "recipient_id"), GREATEST("requester_id", "recipient_id"));



CREATE INDEX "friendships_high_user_created_at_idx" ON "app"."friendships" USING "btree" ("user_high_id", "created_at" DESC);



CREATE UNIQUE INDEX "profiles_username_lower_uidx" ON "app"."profiles" USING "btree" ("lower"("username")) WHERE ("username" IS NOT NULL);



CREATE INDEX "lifebree_post_comments_post_created_idx" ON "public"."lifebree_post_comments" USING "btree" ("post_id", "created_at");



CREATE INDEX "lifebree_post_likes_post_idx" ON "public"."lifebree_post_likes" USING "btree" ("post_id");



CREATE INDEX "lifebree_post_reposts_post_idx" ON "public"."lifebree_post_reposts" USING "btree" ("post_id");



CREATE INDEX "lifebree_posts_author_created_idx" ON "public"."lifebree_posts" USING "btree" ("author_id", "created_at" DESC);



CREATE INDEX "lifebree_posts_channel_created_idx" ON "public"."lifebree_posts" USING "btree" ("channel", "created_at" DESC);



CREATE INDEX "lifebree_posts_repost_idx" ON "public"."lifebree_posts" USING "btree" ("repost_of_id") WHERE ("repost_of_id" IS NOT NULL);



CREATE INDEX "memorial_candles_memorial_id_idx" ON "public"."memorial_candles" USING "btree" ("memorial_id");



CREATE UNIQUE INDEX "memorial_candles_memorial_visitor_unique" ON "public"."memorial_candles" USING "btree" ("memorial_id", "visitor_id") WHERE ("visitor_id" IS NOT NULL);



CREATE INDEX "memorial_events_created_at_idx" ON "public"."memorial_events" USING "btree" ("created_at" DESC);



CREATE INDEX "memorial_events_memorial_id_idx" ON "public"."memorial_events" USING "btree" ("memorial_id");



CREATE INDEX "memorial_events_type_idx" ON "public"."memorial_events" USING "btree" ("memorial_id", "event_type");



CREATE INDEX "memorial_sections_memorial_id_idx" ON "public"."memorial_sections" USING "btree" ("memorial_id");



CREATE INDEX "memorial_sections_position_idx" ON "public"."memorial_sections" USING "btree" ("memorial_id", "position");



CREATE INDEX "memorial_tributes_approved_idx" ON "public"."memorial_tributes" USING "btree" ("memorial_id", "approved");



CREATE INDEX "memorial_tributes_memorial_id_idx" ON "public"."memorial_tributes" USING "btree" ("memorial_id");



CREATE INDEX "memorials_owner_id_idx" ON "public"."memorials" USING "btree" ("owner_id");



CREATE INDEX "memorials_slug_idx" ON "public"."memorials" USING "btree" ("slug");



CREATE INDEX "memorials_status_idx" ON "public"."memorials" USING "btree" ("status");



CREATE OR REPLACE TRIGGER "profiles_set_updated_at" BEFORE UPDATE ON "app"."profiles" FOR EACH ROW EXECUTE FUNCTION "app_private"."set_updated_at"();



CREATE OR REPLACE TRIGGER "lifebree_comments_set_author_name" BEFORE INSERT ON "public"."lifebree_post_comments" FOR EACH ROW EXECUTE FUNCTION "public"."set_lifebree_post_author_name"();



CREATE OR REPLACE TRIGGER "lifebree_posts_set_author_name" BEFORE INSERT ON "public"."lifebree_posts" FOR EACH ROW EXECUTE FUNCTION "public"."set_lifebree_post_author_name"();



ALTER TABLE ONLY "app"."blocks"
    ADD CONSTRAINT "blocks_blocked_id_fkey" FOREIGN KEY ("blocked_id") REFERENCES "auth"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "app"."blocks"
    ADD CONSTRAINT "blocks_blocker_id_fkey" FOREIGN KEY ("blocker_id") REFERENCES "auth"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "app"."follows"
    ADD CONSTRAINT "follows_followed_id_fkey" FOREIGN KEY ("followed_id") REFERENCES "auth"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "app"."follows"
    ADD CONSTRAINT "follows_follower_id_fkey" FOREIGN KEY ("follower_id") REFERENCES "auth"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "app"."friend_requests"
    ADD CONSTRAINT "friend_requests_recipient_id_fkey" FOREIGN KEY ("recipient_id") REFERENCES "auth"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "app"."friend_requests"
    ADD CONSTRAINT "friend_requests_requester_id_fkey" FOREIGN KEY ("requester_id") REFERENCES "auth"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "app"."friendships"
    ADD CONSTRAINT "friendships_user_high_id_fkey" FOREIGN KEY ("user_high_id") REFERENCES "auth"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "app"."friendships"
    ADD CONSTRAINT "friendships_user_low_id_fkey" FOREIGN KEY ("user_low_id") REFERENCES "auth"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "app"."profiles"
    ADD CONSTRAINT "profiles_id_fkey" FOREIGN KEY ("id") REFERENCES "auth"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."lifebree_post_comments"
    ADD CONSTRAINT "lifebree_post_comments_author_id_fkey" FOREIGN KEY ("author_id") REFERENCES "auth"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."lifebree_post_comments"
    ADD CONSTRAINT "lifebree_post_comments_post_id_fkey" FOREIGN KEY ("post_id") REFERENCES "public"."lifebree_posts"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."lifebree_post_likes"
    ADD CONSTRAINT "lifebree_post_likes_post_id_fkey" FOREIGN KEY ("post_id") REFERENCES "public"."lifebree_posts"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."lifebree_post_likes"
    ADD CONSTRAINT "lifebree_post_likes_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "auth"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."lifebree_post_reposts"
    ADD CONSTRAINT "lifebree_post_reposts_post_id_fkey" FOREIGN KEY ("post_id") REFERENCES "public"."lifebree_posts"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."lifebree_post_reposts"
    ADD CONSTRAINT "lifebree_post_reposts_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "auth"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."lifebree_posts"
    ADD CONSTRAINT "lifebree_posts_author_id_fkey" FOREIGN KEY ("author_id") REFERENCES "auth"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."lifebree_posts"
    ADD CONSTRAINT "lifebree_posts_repost_of_id_fkey" FOREIGN KEY ("repost_of_id") REFERENCES "public"."lifebree_posts"("id") ON DELETE SET NULL;



ALTER TABLE ONLY "public"."memorial_candles"
    ADD CONSTRAINT "memorial_candles_memorial_id_fkey" FOREIGN KEY ("memorial_id") REFERENCES "public"."memorials"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."memorial_events"
    ADD CONSTRAINT "memorial_events_memorial_id_fkey" FOREIGN KEY ("memorial_id") REFERENCES "public"."memorials"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."memorial_sections"
    ADD CONSTRAINT "memorial_sections_memorial_id_fkey" FOREIGN KEY ("memorial_id") REFERENCES "public"."memorials"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."memorial_tributes"
    ADD CONSTRAINT "memorial_tributes_memorial_id_fkey" FOREIGN KEY ("memorial_id") REFERENCES "public"."memorials"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."memorials"
    ADD CONSTRAINT "memorials_owner_id_fkey" FOREIGN KEY ("owner_id") REFERENCES "auth"."users"("id") ON DELETE CASCADE;



ALTER TABLE "app"."blocks" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "blocks_select_blocker" ON "app"."blocks" FOR SELECT TO "authenticated" USING ((( SELECT "auth"."uid"() AS "uid") = "blocker_id"));



ALTER TABLE "app"."follows" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "follows_select_participant" ON "app"."follows" FOR SELECT TO "authenticated" USING (((( SELECT "auth"."uid"() AS "uid") = "follower_id") OR (( SELECT "auth"."uid"() AS "uid") = "followed_id")));



ALTER TABLE "app"."friend_requests" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "friend_requests_select_participant" ON "app"."friend_requests" FOR SELECT TO "authenticated" USING (((( SELECT "auth"."uid"() AS "uid") = "requester_id") OR (( SELECT "auth"."uid"() AS "uid") = "recipient_id")));



ALTER TABLE "app"."friendships" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "friendships_select_participant" ON "app"."friendships" FOR SELECT TO "authenticated" USING (((( SELECT "auth"."uid"() AS "uid") = "user_low_id") OR (( SELECT "auth"."uid"() AS "uid") = "user_high_id")));



ALTER TABLE "app"."profiles" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "profiles_select_own" ON "app"."profiles" FOR SELECT TO "authenticated" USING ((( SELECT "auth"."uid"() AS "uid") = "id"));



CREATE POLICY "profiles_update_own" ON "app"."profiles" FOR UPDATE TO "authenticated" USING ((( SELECT "auth"."uid"() AS "uid") = "id")) WITH CHECK ((( SELECT "auth"."uid"() AS "uid") = "id"));



CREATE POLICY "Anyone can view public posts" ON "public"."lifebree_posts" FOR SELECT TO "anon" USING (("visibility" = 'public'::"text"));



CREATE POLICY "Authors delete their own posts" ON "public"."lifebree_posts" FOR DELETE TO "authenticated" USING (("author_id" = ( SELECT "auth"."uid"() AS "uid")));



CREATE POLICY "Authors remove their comments" ON "public"."lifebree_post_comments" FOR DELETE TO "authenticated" USING (("author_id" = ( SELECT "auth"."uid"() AS "uid")));



CREATE POLICY "Authors update their own posts" ON "public"."lifebree_posts" FOR UPDATE TO "authenticated" USING (("author_id" = ( SELECT "auth"."uid"() AS "uid"))) WITH CHECK (("author_id" = ( SELECT "auth"."uid"() AS "uid")));



CREATE POLICY "Comments visible with public posts" ON "public"."lifebree_post_comments" FOR SELECT TO "authenticated", "anon" USING ((EXISTS ( SELECT 1
   FROM "public"."lifebree_posts" "p"
  WHERE (("p"."id" = "lifebree_post_comments"."post_id") AND ("p"."visibility" = 'public'::"text")))));



CREATE POLICY "Likes visible with visible posts" ON "public"."lifebree_post_likes" FOR SELECT TO "authenticated", "anon" USING ((EXISTS ( SELECT 1
   FROM "public"."lifebree_posts" "p"
  WHERE (("p"."id" = "lifebree_post_likes"."post_id") AND ("p"."visibility" = 'public'::"text")))));



CREATE POLICY "Public posts and own private posts are visible" ON "public"."lifebree_posts" FOR SELECT TO "authenticated" USING ((("visibility" = 'public'::"text") OR ("author_id" = ( SELECT "auth"."uid"() AS "uid"))));



CREATE POLICY "Reposts visible with public posts" ON "public"."lifebree_post_reposts" FOR SELECT TO "authenticated", "anon" USING ((EXISTS ( SELECT 1
   FROM "public"."lifebree_posts" "p"
  WHERE (("p"."id" = "lifebree_post_reposts"."post_id") AND ("p"."visibility" = 'public'::"text")))));



CREATE POLICY "Signed-in users comment on public posts" ON "public"."lifebree_post_comments" FOR INSERT TO "authenticated" WITH CHECK ((("author_id" = ( SELECT "auth"."uid"() AS "uid")) AND (EXISTS ( SELECT 1
   FROM "public"."lifebree_posts" "p"
  WHERE (("p"."id" = "lifebree_post_comments"."post_id") AND ("p"."visibility" = 'public'::"text"))))));



CREATE POLICY "Signed-in users repost public posts" ON "public"."lifebree_post_reposts" FOR INSERT TO "authenticated" WITH CHECK ((("user_id" = ( SELECT "auth"."uid"() AS "uid")) AND (EXISTS ( SELECT 1
   FROM "public"."lifebree_posts" "p"
  WHERE (("p"."id" = "lifebree_post_reposts"."post_id") AND ("p"."visibility" = 'public'::"text"))))));



CREATE POLICY "Users create their own posts" ON "public"."lifebree_posts" FOR INSERT TO "authenticated" WITH CHECK (("author_id" = ( SELECT "auth"."uid"() AS "uid")));



CREATE POLICY "Users like public posts" ON "public"."lifebree_post_likes" FOR INSERT TO "authenticated" WITH CHECK ((("user_id" = ( SELECT "auth"."uid"() AS "uid")) AND (EXISTS ( SELECT 1
   FROM "public"."lifebree_posts" "p"
  WHERE (("p"."id" = "lifebree_post_likes"."post_id") AND ("p"."visibility" = 'public'::"text"))))));



CREATE POLICY "Users remove their own likes" ON "public"."lifebree_post_likes" FOR DELETE TO "authenticated" USING (("user_id" = ( SELECT "auth"."uid"() AS "uid")));



CREATE POLICY "Users undo their own reposts" ON "public"."lifebree_post_reposts" FOR DELETE TO "authenticated" USING (("user_id" = ( SELECT "auth"."uid"() AS "uid")));



ALTER TABLE "public"."lifebree_post_comments" ENABLE ROW LEVEL SECURITY;


ALTER TABLE "public"."lifebree_post_likes" ENABLE ROW LEVEL SECURITY;


ALTER TABLE "public"."lifebree_post_reposts" ENABLE ROW LEVEL SECURITY;


ALTER TABLE "public"."lifebree_posts" ENABLE ROW LEVEL SECURITY;


ALTER TABLE "public"."memorial_candles" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "memorial_candles_owner_delete" ON "public"."memorial_candles" FOR DELETE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."memorials" "m"
  WHERE (("m"."id" = "memorial_candles"."memorial_id") AND ("m"."owner_id" = ( SELECT "auth"."uid"() AS "uid"))))));



CREATE POLICY "memorial_candles_owner_select" ON "public"."memorial_candles" FOR SELECT TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."memorials" "m"
  WHERE (("m"."id" = "memorial_candles"."memorial_id") AND ("m"."owner_id" = ( SELECT "auth"."uid"() AS "uid"))))));



CREATE POLICY "memorial_candles_public_insert" ON "public"."memorial_candles" FOR INSERT TO "authenticated", "anon" WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."memorials" "m"
  WHERE (("m"."id" = "memorial_candles"."memorial_id") AND ("m"."status" = 'published'::"public"."memorial_status") AND ("m"."privacy" = 'public'::"public"."memorial_privacy")))));



CREATE POLICY "memorial_candles_public_select" ON "public"."memorial_candles" FOR SELECT TO "authenticated", "anon" USING ((EXISTS ( SELECT 1
   FROM "public"."memorials" "m"
  WHERE (("m"."id" = "memorial_candles"."memorial_id") AND ("m"."status" = 'published'::"public"."memorial_status") AND ("m"."privacy" = 'public'::"public"."memorial_privacy")))));



ALTER TABLE "public"."memorial_events" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "memorial_events_anon_insert" ON "public"."memorial_events" FOR INSERT TO "anon" WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."memorials" "m"
  WHERE (("m"."id" = "memorial_events"."memorial_id") AND ("m"."status" = 'published'::"public"."memorial_status") AND ("m"."privacy" = 'public'::"public"."memorial_privacy")))));



CREATE POLICY "memorial_events_authenticated_insert" ON "public"."memorial_events" FOR INSERT TO "authenticated" WITH CHECK (((EXISTS ( SELECT 1
   FROM "public"."memorials" "m"
  WHERE (("m"."id" = "memorial_events"."memorial_id") AND ("m"."status" = 'published'::"public"."memorial_status") AND ("m"."privacy" = 'public'::"public"."memorial_privacy")))) OR (EXISTS ( SELECT 1
   FROM "public"."memorials" "m"
  WHERE (("m"."id" = "memorial_events"."memorial_id") AND ("m"."owner_id" = ( SELECT "auth"."uid"() AS "uid")))))));



CREATE POLICY "memorial_events_owner_delete" ON "public"."memorial_events" FOR DELETE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."memorials" "m"
  WHERE (("m"."id" = "memorial_events"."memorial_id") AND ("m"."owner_id" = ( SELECT "auth"."uid"() AS "uid"))))));



CREATE POLICY "memorial_events_owner_select" ON "public"."memorial_events" FOR SELECT TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."memorials" "m"
  WHERE (("m"."id" = "memorial_events"."memorial_id") AND ("m"."owner_id" = ( SELECT "auth"."uid"() AS "uid"))))));



ALTER TABLE "public"."memorial_sections" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "memorial_sections_owner_delete" ON "public"."memorial_sections" FOR DELETE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."memorials" "m"
  WHERE (("m"."id" = "memorial_sections"."memorial_id") AND ("m"."owner_id" = ( SELECT "auth"."uid"() AS "uid"))))));



CREATE POLICY "memorial_sections_owner_insert" ON "public"."memorial_sections" FOR INSERT TO "authenticated" WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."memorials" "m"
  WHERE (("m"."id" = "memorial_sections"."memorial_id") AND ("m"."owner_id" = ( SELECT "auth"."uid"() AS "uid"))))));



CREATE POLICY "memorial_sections_owner_select" ON "public"."memorial_sections" FOR SELECT TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."memorials" "m"
  WHERE (("m"."id" = "memorial_sections"."memorial_id") AND ("m"."owner_id" = ( SELECT "auth"."uid"() AS "uid"))))));



CREATE POLICY "memorial_sections_owner_update" ON "public"."memorial_sections" FOR UPDATE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."memorials" "m"
  WHERE (("m"."id" = "memorial_sections"."memorial_id") AND ("m"."owner_id" = ( SELECT "auth"."uid"() AS "uid")))))) WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."memorials" "m"
  WHERE (("m"."id" = "memorial_sections"."memorial_id") AND ("m"."owner_id" = ( SELECT "auth"."uid"() AS "uid"))))));



CREATE POLICY "memorial_sections_public_select" ON "public"."memorial_sections" FOR SELECT TO "authenticated", "anon" USING ((EXISTS ( SELECT 1
   FROM "public"."memorials" "m"
  WHERE (("m"."id" = "memorial_sections"."memorial_id") AND ("m"."status" = 'published'::"public"."memorial_status") AND ("m"."privacy" = 'public'::"public"."memorial_privacy")))));



ALTER TABLE "public"."memorial_tributes" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "memorial_tributes_anon_insert" ON "public"."memorial_tributes" FOR INSERT TO "anon" WITH CHECK ((("approved" = false) AND (EXISTS ( SELECT 1
   FROM "public"."memorials" "m"
  WHERE (("m"."id" = "memorial_tributes"."memorial_id") AND ("m"."status" = 'published'::"public"."memorial_status") AND ("m"."privacy" = 'public'::"public"."memorial_privacy"))))));



CREATE POLICY "memorial_tributes_authenticated_insert" ON "public"."memorial_tributes" FOR INSERT TO "authenticated" WITH CHECK (((("approved" = false) AND (EXISTS ( SELECT 1
   FROM "public"."memorials" "m"
  WHERE (("m"."id" = "memorial_tributes"."memorial_id") AND ("m"."status" = 'published'::"public"."memorial_status") AND ("m"."privacy" = 'public'::"public"."memorial_privacy"))))) OR (EXISTS ( SELECT 1
   FROM "public"."memorials" "m"
  WHERE (("m"."id" = "memorial_tributes"."memorial_id") AND ("m"."owner_id" = ( SELECT "auth"."uid"() AS "uid")))))));



CREATE POLICY "memorial_tributes_owner_delete" ON "public"."memorial_tributes" FOR DELETE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."memorials" "m"
  WHERE (("m"."id" = "memorial_tributes"."memorial_id") AND ("m"."owner_id" = ( SELECT "auth"."uid"() AS "uid"))))));



CREATE POLICY "memorial_tributes_owner_select" ON "public"."memorial_tributes" FOR SELECT TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."memorials" "m"
  WHERE (("m"."id" = "memorial_tributes"."memorial_id") AND ("m"."owner_id" = ( SELECT "auth"."uid"() AS "uid"))))));



CREATE POLICY "memorial_tributes_owner_update" ON "public"."memorial_tributes" FOR UPDATE TO "authenticated" USING ((EXISTS ( SELECT 1
   FROM "public"."memorials" "m"
  WHERE (("m"."id" = "memorial_tributes"."memorial_id") AND ("m"."owner_id" = ( SELECT "auth"."uid"() AS "uid")))))) WITH CHECK ((EXISTS ( SELECT 1
   FROM "public"."memorials" "m"
  WHERE (("m"."id" = "memorial_tributes"."memorial_id") AND ("m"."owner_id" = ( SELECT "auth"."uid"() AS "uid"))))));



CREATE POLICY "memorial_tributes_public_select" ON "public"."memorial_tributes" FOR SELECT TO "authenticated", "anon" USING ((("approved" = true) AND (EXISTS ( SELECT 1
   FROM "public"."memorials" "m"
  WHERE (("m"."id" = "memorial_tributes"."memorial_id") AND ("m"."status" = 'published'::"public"."memorial_status") AND ("m"."privacy" = 'public'::"public"."memorial_privacy"))))));



ALTER TABLE "public"."memorials" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "memorials_owner_delete" ON "public"."memorials" FOR DELETE TO "authenticated" USING (("owner_id" = ( SELECT "auth"."uid"() AS "uid")));



CREATE POLICY "memorials_owner_insert" ON "public"."memorials" FOR INSERT TO "authenticated" WITH CHECK (("owner_id" = ( SELECT "auth"."uid"() AS "uid")));



CREATE POLICY "memorials_owner_select" ON "public"."memorials" FOR SELECT TO "authenticated" USING (("owner_id" = ( SELECT "auth"."uid"() AS "uid")));



CREATE POLICY "memorials_owner_update" ON "public"."memorials" FOR UPDATE TO "authenticated" USING (("owner_id" = ( SELECT "auth"."uid"() AS "uid"))) WITH CHECK (("owner_id" = ( SELECT "auth"."uid"() AS "uid")));



CREATE POLICY "memorials_public_select" ON "public"."memorials" FOR SELECT TO "authenticated", "anon" USING ((("status" = 'published'::"public"."memorial_status") AND ("privacy" = 'public'::"public"."memorial_privacy")));



GRANT USAGE ON SCHEMA "app" TO "anon";
GRANT USAGE ON SCHEMA "app" TO "authenticated";
GRANT USAGE ON SCHEMA "app" TO "service_role";
GRANT ALL ON SCHEMA "app" TO "app_owner";



GRANT USAGE ON SCHEMA "app_private" TO "postgres";



GRANT USAGE ON SCHEMA "public" TO "postgres";
GRANT USAGE ON SCHEMA "public" TO "anon";
GRANT USAGE ON SCHEMA "public" TO "authenticated";
GRANT USAGE ON SCHEMA "public" TO "service_role";



REVOKE ALL ON FUNCTION "app"."accept_friend_request"("p_requester_id" "uuid") FROM PUBLIC;
GRANT ALL ON FUNCTION "app"."accept_friend_request"("p_requester_id" "uuid") TO "authenticated";



REVOKE ALL ON FUNCTION "app"."block_user"("p_blocked_id" "uuid") FROM PUBLIC;
GRANT ALL ON FUNCTION "app"."block_user"("p_blocked_id" "uuid") TO "authenticated";



REVOKE ALL ON FUNCTION "app"."cancel_friend_request"("p_recipient_id" "uuid") FROM PUBLIC;
GRANT ALL ON FUNCTION "app"."cancel_friend_request"("p_recipient_id" "uuid") TO "authenticated";



REVOKE ALL ON FUNCTION "app"."decline_friend_request"("p_requester_id" "uuid") FROM PUBLIC;
GRANT ALL ON FUNCTION "app"."decline_friend_request"("p_requester_id" "uuid") TO "authenticated";



REVOKE ALL ON FUNCTION "app"."follow_user"("p_followed_id" "uuid") FROM PUBLIC;
GRANT ALL ON FUNCTION "app"."follow_user"("p_followed_id" "uuid") TO "authenticated";



REVOKE ALL ON FUNCTION "app"."get_profile"("p_profile_id" "uuid") FROM PUBLIC;
GRANT ALL ON FUNCTION "app"."get_profile"("p_profile_id" "uuid") TO "anon";
GRANT ALL ON FUNCTION "app"."get_profile"("p_profile_id" "uuid") TO "authenticated";



REVOKE ALL ON FUNCTION "app"."send_friend_request"("p_recipient_id" "uuid") FROM PUBLIC;
GRANT ALL ON FUNCTION "app"."send_friend_request"("p_recipient_id" "uuid") TO "authenticated";



REVOKE ALL ON FUNCTION "app"."unblock_user"("p_blocked_id" "uuid") FROM PUBLIC;
GRANT ALL ON FUNCTION "app"."unblock_user"("p_blocked_id" "uuid") TO "authenticated";



REVOKE ALL ON FUNCTION "app"."unfollow_user"("p_followed_id" "uuid") FROM PUBLIC;
GRANT ALL ON FUNCTION "app"."unfollow_user"("p_followed_id" "uuid") TO "authenticated";



REVOKE ALL ON FUNCTION "app_private"."handle_new_auth_user"() FROM PUBLIC;
GRANT ALL ON FUNCTION "app_private"."handle_new_auth_user"() TO "postgres";



REVOKE ALL ON FUNCTION "app_private"."set_updated_at"() FROM PUBLIC;



REVOKE ALL ON FUNCTION "public"."create_memorial_idempotently"("p_creation_request_id" "uuid", "p_name" "text", "p_date_of_birth" "date", "p_date_of_death" "date", "p_biography" "text", "p_portrait_url" "text", "p_privacy" "public"."memorial_privacy", "p_family_access_code" "text", "p_status" "public"."memorial_status", "p_published_at" timestamp with time zone, "p_sections" "jsonb", "p_allow_search_indexing" boolean) FROM PUBLIC;
GRANT ALL ON FUNCTION "public"."create_memorial_idempotently"("p_creation_request_id" "uuid", "p_name" "text", "p_date_of_birth" "date", "p_date_of_death" "date", "p_biography" "text", "p_portrait_url" "text", "p_privacy" "public"."memorial_privacy", "p_family_access_code" "text", "p_status" "public"."memorial_status", "p_published_at" timestamp with time zone, "p_sections" "jsonb", "p_allow_search_indexing" boolean) TO "authenticated";
GRANT ALL ON FUNCTION "public"."create_memorial_idempotently"("p_creation_request_id" "uuid", "p_name" "text", "p_date_of_birth" "date", "p_date_of_death" "date", "p_biography" "text", "p_portrait_url" "text", "p_privacy" "public"."memorial_privacy", "p_family_access_code" "text", "p_status" "public"."memorial_status", "p_published_at" timestamp with time zone, "p_sections" "jsonb", "p_allow_search_indexing" boolean) TO "service_role";



REVOKE ALL ON FUNCTION "public"."get_my_profile_avatar"() FROM PUBLIC;
GRANT ALL ON FUNCTION "public"."get_my_profile_avatar"() TO "authenticated";



REVOKE ALL ON FUNCTION "public"."get_my_profile_preferences"() FROM PUBLIC;
GRANT ALL ON FUNCTION "public"."get_my_profile_preferences"() TO "authenticated";



REVOKE ALL ON FUNCTION "public"."get_social_author_profiles"("p_author_ids" "uuid"[]) FROM PUBLIC;
GRANT ALL ON FUNCTION "public"."get_social_author_profiles"("p_author_ids" "uuid"[]) TO "authenticated";



REVOKE ALL ON FUNCTION "public"."save_memorial_atomically"("p_memorial_id" "uuid", "p_name" "text", "p_date_of_birth" "date", "p_date_of_death" "date", "p_biography" "text", "p_portrait_url" "text", "p_privacy" "public"."memorial_privacy", "p_family_access_code" "text", "p_status" "public"."memorial_status", "p_published_at" timestamp with time zone, "p_sections" "jsonb", "p_allow_search_indexing" boolean) FROM PUBLIC;
GRANT ALL ON FUNCTION "public"."save_memorial_atomically"("p_memorial_id" "uuid", "p_name" "text", "p_date_of_birth" "date", "p_date_of_death" "date", "p_biography" "text", "p_portrait_url" "text", "p_privacy" "public"."memorial_privacy", "p_family_access_code" "text", "p_status" "public"."memorial_status", "p_published_at" timestamp with time zone, "p_sections" "jsonb", "p_allow_search_indexing" boolean) TO "authenticated";
GRANT ALL ON FUNCTION "public"."save_memorial_atomically"("p_memorial_id" "uuid", "p_name" "text", "p_date_of_birth" "date", "p_date_of_death" "date", "p_biography" "text", "p_portrait_url" "text", "p_privacy" "public"."memorial_privacy", "p_family_access_code" "text", "p_status" "public"."memorial_status", "p_published_at" timestamp with time zone, "p_sections" "jsonb", "p_allow_search_indexing" boolean) TO "service_role";



REVOKE ALL ON FUNCTION "public"."toggle_memorial_candle"("p_memorial_id" "uuid", "p_visitor_id" "uuid") FROM PUBLIC;
GRANT ALL ON FUNCTION "public"."toggle_memorial_candle"("p_memorial_id" "uuid", "p_visitor_id" "uuid") TO "anon";
GRANT ALL ON FUNCTION "public"."toggle_memorial_candle"("p_memorial_id" "uuid", "p_visitor_id" "uuid") TO "authenticated";
GRANT ALL ON FUNCTION "public"."toggle_memorial_candle"("p_memorial_id" "uuid", "p_visitor_id" "uuid") TO "service_role";



REVOKE ALL ON FUNCTION "public"."update_my_profile_avatar"("p_avatar_url" "text") FROM PUBLIC;
GRANT ALL ON FUNCTION "public"."update_my_profile_avatar"("p_avatar_url" "text") TO "authenticated";



REVOKE ALL ON FUNCTION "public"."update_my_profile_preferences"("p_profile_visibility" "text", "p_friend_request_policy" "text", "p_follow_policy" "text") FROM PUBLIC;
GRANT ALL ON FUNCTION "public"."update_my_profile_preferences"("p_profile_visibility" "text", "p_friend_request_policy" "text", "p_follow_policy" "text") TO "authenticated";



GRANT SELECT ON TABLE "app"."blocks" TO "authenticated";



GRANT SELECT ON TABLE "app"."follows" TO "authenticated";



GRANT SELECT ON TABLE "app"."friend_requests" TO "authenticated";



GRANT SELECT ON TABLE "app"."friendships" TO "authenticated";



GRANT SELECT ON TABLE "app"."profiles" TO "authenticated";



GRANT UPDATE("username") ON TABLE "app"."profiles" TO "authenticated";



GRANT UPDATE("display_name") ON TABLE "app"."profiles" TO "authenticated";



GRANT UPDATE("bio") ON TABLE "app"."profiles" TO "authenticated";



GRANT UPDATE("profile_visibility") ON TABLE "app"."profiles" TO "authenticated";



GRANT UPDATE("friend_request_policy") ON TABLE "app"."profiles" TO "authenticated";



GRANT UPDATE("follow_policy") ON TABLE "app"."profiles" TO "authenticated";



GRANT SELECT,REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."lifebree_post_comments" TO "anon";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."lifebree_post_comments" TO "authenticated";
GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."lifebree_post_comments" TO "service_role";



GRANT SELECT,REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."lifebree_post_likes" TO "anon";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."lifebree_post_likes" TO "authenticated";
GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."lifebree_post_likes" TO "service_role";



GRANT SELECT,REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."lifebree_post_reposts" TO "anon";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."lifebree_post_reposts" TO "authenticated";
GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."lifebree_post_reposts" TO "service_role";



GRANT SELECT,REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."lifebree_posts" TO "anon";
GRANT ALL ON TABLE "public"."lifebree_posts" TO "authenticated";
GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."lifebree_posts" TO "service_role";



GRANT SELECT,INSERT,REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."memorial_candles" TO "anon";
GRANT ALL ON TABLE "public"."memorial_candles" TO "authenticated";
GRANT ALL ON TABLE "public"."memorial_candles" TO "service_role";



GRANT INSERT,REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."memorial_events" TO "anon";
GRANT SELECT,INSERT,REFERENCES,DELETE,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."memorial_events" TO "authenticated";
GRANT ALL ON TABLE "public"."memorial_events" TO "service_role";



GRANT SELECT,USAGE ON SEQUENCE "public"."memorial_events_id_seq" TO "anon";
GRANT SELECT,USAGE ON SEQUENCE "public"."memorial_events_id_seq" TO "authenticated";
GRANT SELECT,USAGE ON SEQUENCE "public"."memorial_events_id_seq" TO "service_role";



GRANT SELECT,REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."memorial_sections" TO "anon";
GRANT ALL ON TABLE "public"."memorial_sections" TO "authenticated";
GRANT ALL ON TABLE "public"."memorial_sections" TO "service_role";



GRANT SELECT,INSERT,REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."memorial_tributes" TO "anon";
GRANT ALL ON TABLE "public"."memorial_tributes" TO "authenticated";
GRANT ALL ON TABLE "public"."memorial_tributes" TO "service_role";



GRANT SELECT,REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLE "public"."memorials" TO "anon";
GRANT ALL ON TABLE "public"."memorials" TO "authenticated";
GRANT ALL ON TABLE "public"."memorials" TO "service_role";

-- Remove broader local defaults for objects created by postgres.
ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public"
REVOKE ALL ON TABLES FROM "anon", "authenticated", "service_role";

ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public"
REVOKE ALL ON SEQUENCES FROM "anon", "authenticated", "service_role";

ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public"
REVOKE ALL ON FUNCTIONS FROM "anon", "authenticated", "service_role";

-- Match production's global function defaults for app_owner.
ALTER DEFAULT PRIVILEGES FOR ROLE "app_owner"
GRANT EXECUTE ON FUNCTIONS TO "app_owner";

ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT ALL ON SEQUENCES TO "postgres";






ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT ALL ON FUNCTIONS TO "postgres";






ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT ALL ON TABLES TO "postgres";
ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLES TO "anon";
ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLES TO "authenticated";
ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT REFERENCES,TRIGGER,TRUNCATE,MAINTAIN ON TABLES TO "service_role";









-- Restore the production Auth triggers. The handler function is defined above
-- in app_private and creates a profile for non-anonymous Auth users.
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
AFTER INSERT ON auth.users
FOR EACH ROW
WHEN (NEW.is_anonymous IS NOT TRUE)
EXECUTE FUNCTION app_private.handle_new_auth_user();

DROP TRIGGER IF EXISTS on_auth_user_became_permanent ON auth.users;
CREATE TRIGGER on_auth_user_became_permanent
AFTER UPDATE OF is_anonymous ON auth.users
FOR EACH ROW
WHEN (OLD.is_anonymous IS TRUE AND NEW.is_anonymous IS FALSE)
EXECUTE FUNCTION app_private.handle_new_auth_user();

-- Restore production Storage bucket metadata. This does not restore stored files.
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'profile-avatars',
  'profile-avatars',
  TRUE,
  2097152,
  ARRAY['image/jpeg', 'image/png', 'image/webp']
)
ON CONFLICT (id) DO UPDATE
SET name = EXCLUDED.name,
    public = EXCLUDED.public,
    file_size_limit = EXCLUDED.file_size_limit,
    allowed_mime_types = EXCLUDED.allowed_mime_types;

-- Restore the four production policies on storage.objects.
DROP POLICY IF EXISTS "Anyone can view Lifebree profile avatars" ON storage.objects;
CREATE POLICY "Anyone can view Lifebree profile avatars"
ON storage.objects FOR SELECT TO anon, authenticated
USING (bucket_id = 'profile-avatars');

DROP POLICY IF EXISTS "Users upload their own Lifebree profile avatar" ON storage.objects;
CREATE POLICY "Users upload their own Lifebree profile avatar"
ON storage.objects FOR INSERT TO authenticated
WITH CHECK (
  bucket_id = 'profile-avatars'
  AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
);

DROP POLICY IF EXISTS "Users update their own Lifebree profile avatar" ON storage.objects;
CREATE POLICY "Users update their own Lifebree profile avatar"
ON storage.objects FOR UPDATE TO authenticated
USING (
  bucket_id = 'profile-avatars'
  AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
)
WITH CHECK (
  bucket_id = 'profile-avatars'
  AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
);

DROP POLICY IF EXISTS "Users delete their own Lifebree profile avatar" ON storage.objects;
CREATE POLICY "Users delete their own Lifebree profile avatar"
ON storage.objects FOR DELETE TO authenticated
USING (
  bucket_id = 'profile-avatars'
  AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
);

-- ACL NORMALIZATION: MATCH PRODUCTION

-- Remove excess default table privileges.
ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public"
REVOKE INSERT, UPDATE, DELETE ON TABLES
FROM "anon", "authenticated", "service_role";

-- Remove excess default sequence privileges.
ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public"
REVOKE SELECT, USAGE, UPDATE ON SEQUENCES
FROM "anon", "authenticated", "service_role";

-- Remove excess default function privileges.
ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public"
REVOKE EXECUTE ON FUNCTIONS
FROM "anon", "authenticated", "service_role";

-- Match production's global app_owner function defaults.
ALTER DEFAULT PRIVILEGES FOR ROLE "app_owner"
GRANT EXECUTE ON FUNCTIONS TO "app_owner";


-- Remove excess explicit function grants.

REVOKE EXECUTE ON FUNCTION public.create_memorial_idempotently(
    uuid, text, date, date, text, text,
    public.memorial_privacy, text, public.memorial_status,
    timestamptz, jsonb, boolean
) FROM anon;

REVOKE EXECUTE ON FUNCTION public.save_memorial_atomically(
    uuid, text, date, date, text, text,
    public.memorial_privacy, text, public.memorial_status,
    timestamptz, jsonb, boolean
) FROM anon;

REVOKE EXECUTE ON FUNCTION public.get_my_profile_avatar()
FROM anon, service_role;

REVOKE EXECUTE ON FUNCTION public.get_my_profile_preferences()
FROM anon, service_role;

REVOKE EXECUTE ON FUNCTION public.get_social_author_profiles(uuid[])
FROM anon, service_role;

REVOKE EXECUTE ON FUNCTION public.update_my_profile_avatar(text)
FROM anon, service_role;

REVOKE EXECUTE ON FUNCTION public.update_my_profile_preferences(text, text, text)
FROM anon, service_role;


-- TRIGGER FUNCTION ACL NORMALIZATION
-- Preserve production's default PUBLIC privilege.
-- Remove additional role-specific grants from the trigger function.

REVOKE EXECUTE ON FUNCTION public.set_lifebree_post_author_name()
FROM anon, authenticated, service_role;

-- EXISTING OBJECT ACL NORMALIZATION: MATCH PRODUCTION
-- Remove only excess privileges; preserve production's other grants.

-- Social comments, likes and reposts.
REVOKE INSERT, UPDATE, DELETE
ON TABLE public.lifebree_post_comments
FROM anon, service_role;

REVOKE UPDATE
ON TABLE public.lifebree_post_comments
FROM authenticated;

REVOKE INSERT, UPDATE, DELETE
ON TABLE public.lifebree_post_likes
FROM anon, service_role;

REVOKE UPDATE
ON TABLE public.lifebree_post_likes
FROM authenticated;

REVOKE INSERT, UPDATE, DELETE
ON TABLE public.lifebree_post_reposts
FROM anon, service_role;

REVOKE UPDATE
ON TABLE public.lifebree_post_reposts
FROM authenticated;


-- Lifebree posts.
REVOKE INSERT, UPDATE, DELETE
ON TABLE public.lifebree_posts
FROM anon, service_role;


-- Memorial candles.
REVOKE UPDATE, DELETE
ON TABLE public.memorial_candles
FROM anon;


-- Memorial events.
REVOKE SELECT, UPDATE, DELETE
ON TABLE public.memorial_events
FROM anon;

REVOKE UPDATE
ON TABLE public.memorial_events
FROM authenticated;


-- Memorial sections.
REVOKE INSERT, UPDATE, DELETE
ON TABLE public.memorial_sections
FROM anon;


-- Memorial tributes.
REVOKE UPDATE, DELETE
ON TABLE public.memorial_tributes
FROM anon;


-- Memorials.
REVOKE INSERT, UPDATE, DELETE
ON TABLE public.memorials
FROM anon;


-- Memorial events sequence.
REVOKE UPDATE
ON SEQUENCE public.memorial_events_id_seq
FROM anon, authenticated, service_role;


-- SERVICE ROLE SELECT ACL CORRECTION
-- Production does not grant SELECT on these tables to service_role.

REVOKE SELECT ON TABLE public.lifebree_post_comments FROM service_role;
REVOKE SELECT ON TABLE public.lifebree_post_likes FROM service_role;
REVOKE SELECT ON TABLE public.lifebree_post_reposts FROM service_role;
REVOKE SELECT ON TABLE public.lifebree_posts FROM service_role;
