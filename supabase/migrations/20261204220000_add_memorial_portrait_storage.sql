-- Public memorial portraits are displayed on published memorial pages.
-- Upload and deletion are restricted to each authenticated user's own folder.
INSERT INTO storage.buckets (
  id,
  name,
  public,
  file_size_limit,
  allowed_mime_types
)
VALUES (
  'memorial-portraits',
  'memorial-portraits',
  true,
  5242880,
  ARRAY['image/jpeg', 'image/png', 'image/webp']
)
ON CONFLICT (id) DO UPDATE
SET
  public = EXCLUDED.public,
  file_size_limit = EXCLUDED.file_size_limit,
  allowed_mime_types = EXCLUDED.allowed_mime_types;

CREATE POLICY "Users upload their own memorial portraits"
ON storage.objects
FOR INSERT
TO authenticated
WITH CHECK (
  bucket_id = 'memorial-portraits'
  AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
);

CREATE POLICY "Users update their own memorial portraits"
ON storage.objects
FOR UPDATE
TO authenticated
USING (
  bucket_id = 'memorial-portraits'
  AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
)
WITH CHECK (
  bucket_id = 'memorial-portraits'
  AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
);

CREATE POLICY "Users delete their own memorial portraits"
ON storage.objects
FOR DELETE
TO authenticated
USING (
  bucket_id = 'memorial-portraits'
  AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
);
