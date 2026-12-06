-- Lifebree account profile avatars and safe author-avatar lookup for social feeds.
ALTER TABLE app.profiles
  ADD COLUMN IF NOT EXISTS avatar_url text;

INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'profile-avatars',
  'profile-avatars',
  true,
  2097152,
  ARRAY['image/jpeg', 'image/png', 'image/webp']
)
ON CONFLICT (id) DO UPDATE
SET
  public = EXCLUDED.public,
  file_size_limit = EXCLUDED.file_size_limit,
  allowed_mime_types = EXCLUDED.allowed_mime_types;

CREATE POLICY "Anyone can view Lifebree profile avatars"
ON storage.objects FOR SELECT
TO anon, authenticated
USING (bucket_id = 'profile-avatars');

CREATE POLICY "Users upload their own Lifebree profile avatar"
ON storage.objects FOR INSERT
TO authenticated
WITH CHECK (
  bucket_id = 'profile-avatars'
  AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
);

CREATE POLICY "Users update their own Lifebree profile avatar"
ON storage.objects FOR UPDATE
TO authenticated
USING (
  bucket_id = 'profile-avatars'
  AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
)
WITH CHECK (
  bucket_id = 'profile-avatars'
  AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
);

CREATE POLICY "Users delete their own Lifebree profile avatar"
ON storage.objects FOR DELETE
TO authenticated
USING (
  bucket_id = 'profile-avatars'
  AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
);

CREATE OR REPLACE FUNCTION public.get_my_profile_avatar()
RETURNS TABLE (avatar_url text)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT p.avatar_url
  FROM app.profiles AS p
  WHERE p.id = (SELECT auth.uid());
$$;

REVOKE ALL ON FUNCTION public.get_my_profile_avatar() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_my_profile_avatar() TO authenticated;

CREATE OR REPLACE FUNCTION public.update_my_profile_avatar(p_avatar_url text)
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

  IF p_avatar_url IS NOT NULL AND (
    length(p_avatar_url) > 2048
    OR p_avatar_url NOT LIKE '%/storage/v1/object/public/profile-avatars/' || v_user_id::text || '/%'
  ) THEN
    RAISE EXCEPTION 'Invalid profile avatar URL'
      USING ERRCODE = '22023';
  END IF;

  UPDATE app.profiles
  SET avatar_url = p_avatar_url,
      updated_at = pg_catalog.now()
  WHERE id = v_user_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Profile not found'
      USING ERRCODE = 'P0002';
  END IF;
END;
$$;

REVOKE ALL ON FUNCTION public.update_my_profile_avatar(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.update_my_profile_avatar(text) TO authenticated;

CREATE OR REPLACE FUNCTION public.get_social_author_profiles(p_author_ids uuid[])
RETURNS TABLE (
  id uuid,
  display_name text,
  username text,
  avatar_url text
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT
    p.id,
    p.display_name,
    p.username,
    p.avatar_url
  FROM app.profiles AS p
  WHERE p.id = ANY(COALESCE(p_author_ids, ARRAY[]::uuid[]))
    AND (p.profile_visibility = 'public' OR p.id = (SELECT auth.uid()));
$$;

REVOKE ALL ON FUNCTION public.get_social_author_profiles(uuid[]) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_social_author_profiles(uuid[]) TO authenticated;
