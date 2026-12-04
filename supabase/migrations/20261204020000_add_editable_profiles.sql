-- Editable Lifebree identity and safe public profile lookup.
-- Give existing accounts a unique handle before requiring username edits.
UPDATE app.profiles
SET username = pg_catalog.left(
  pg_catalog.trim(both '_' from pg_catalog.regexp_replace(
    pg_catalog.lower(COALESCE(NULLIF(display_name, ''), 'member')),
    '[^a-z0-9]+', '_', 'g'
  )),
  12
) || '_' || pg_catalog.left(id::text, 6)
WHERE username IS NULL OR pg_catalog.btrim(username) = '';

CREATE OR REPLACE FUNCTION public.get_my_profile_details()
RETURNS TABLE (
  display_name text,
  username text,
  bio text,
  avatar_url text
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT p.display_name, p.username, p.bio, p.avatar_url
  FROM app.profiles AS p
  WHERE p.id = (SELECT auth.uid());
$$;

CREATE OR REPLACE FUNCTION public.update_my_profile_details(
  p_display_name text,
  p_username text,
  p_bio text
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_user_id uuid := (SELECT auth.uid());
  v_username text := pg_catalog.lower(pg_catalog.btrim(COALESCE(p_username, '')));
  v_display_name text := pg_catalog.btrim(COALESCE(p_display_name, ''));
  v_bio text := pg_catalog.btrim(COALESCE(p_bio, ''));
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE = '28000';
  END IF;
  IF v_display_name = '' OR pg_catalog.length(v_display_name) > 80 THEN
    RAISE EXCEPTION 'Display name must contain 1 to 80 characters' USING ERRCODE = '22023';
  END IF;
  IF v_username !~ '^[a-z0-9_]{3,20}$' THEN
    RAISE EXCEPTION 'Username must be 3 to 20 characters using letters, numbers or underscores' USING ERRCODE = '22023';
  END IF;
  IF pg_catalog.length(v_bio) > 160 THEN
    RAISE EXCEPTION 'Bio must be 160 characters or fewer' USING ERRCODE = '22023';
  END IF;

  UPDATE app.profiles
  SET display_name = v_display_name,
      username = v_username,
      bio = NULLIF(v_bio, ''),
      updated_at = pg_catalog.now()
  WHERE id = v_user_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Profile not found' USING ERRCODE = 'P0002';
  END IF;
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'That username is already taken' USING ERRCODE = '23505';
END;
$$;

CREATE OR REPLACE FUNCTION public.get_public_profile(p_username text)
RETURNS TABLE (
  id uuid,
  display_name text,
  username text,
  bio text,
  avatar_url text,
  profile_visibility text
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT p.id, p.display_name, p.username, p.bio, p.avatar_url, p.profile_visibility
  FROM app.profiles AS p
  WHERE pg_catalog.lower(p.username) = pg_catalog.lower(pg_catalog.btrim(p_username))
    AND (p.profile_visibility = 'public' OR p.id = (SELECT auth.uid()));
$$;

REVOKE ALL ON FUNCTION public.get_my_profile_details() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_my_profile_details() TO authenticated;
REVOKE ALL ON FUNCTION public.update_my_profile_details(text, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.update_my_profile_details(text, text, text) TO authenticated;
REVOKE ALL ON FUNCTION public.get_public_profile(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_public_profile(text) TO authenticated;
