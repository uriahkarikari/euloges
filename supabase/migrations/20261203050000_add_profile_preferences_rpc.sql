-- Expose narrowly scoped profile-preference operations through public RPC.
-- The underlying profiles table remains in the non-exposed app schema.
-- Each function is restricted to the authenticated caller's own profile.

CREATE OR REPLACE FUNCTION public.get_my_profile_preferences()
RETURNS TABLE (
  profile_visibility text,
  friend_request_policy text,
  follow_policy text
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT
    p.profile_visibility,
    p.friend_request_policy,
    p.follow_policy
  FROM app.profiles AS p
  WHERE p.id = (SELECT auth.uid());
$$;

-- SECURITY DEFINER is intentional: app.profiles is in a private schema.
-- Keep the RPC callable only by signed-in users, and scope rows to auth.uid().
REVOKE ALL ON FUNCTION public.get_my_profile_preferences() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_my_profile_preferences() TO authenticated;

CREATE OR REPLACE FUNCTION public.update_my_profile_preferences(
  p_profile_visibility text,
  p_friend_request_policy text,
  p_follow_policy text
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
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

REVOKE ALL ON FUNCTION public.update_my_profile_preferences(text, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.update_my_profile_preferences(text, text, text) TO authenticated;
