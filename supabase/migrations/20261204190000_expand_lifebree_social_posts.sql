-- Lifebree social composer: media, mentions, location and preserved Life Moments.
-- Apply to a development database first. This migration is intentionally not applied here.

alter table public.lifebree_posts
  add column if not exists media_urls text[] not null default '{}',
  add column if not exists media_types text[] not null default '{}',
  add column if not exists media_type text
    check (media_type in ('image', 'video')),
  add column if not exists location text
    check (location is null or char_length(location) <= 160),
  add column if not exists tagged_usernames text[] not null default '{}',
  add column if not exists post_kind text not null default 'post'
    check (post_kind in ('post', 'life_moment'));

create index if not exists lifebree_posts_life_moments_idx
  on public.lifebree_posts(created_at desc)
  where post_kind = 'life_moment';

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'lifebree-post-media',
  'lifebree-post-media',
  false,
  52428800,
  array['image/jpeg','image/png','image/webp','image/gif','video/mp4','video/webm','video/quicktime']
)
on conflict (id) do update
set public = excluded.public,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "Members upload their own Lifebree post media" on storage.objects;
create policy "Members upload their own Lifebree post media"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'lifebree-post-media'
  and (storage.foldername(name))[1] = (select auth.uid())::text
);

drop policy if exists "Members read media attached to visible Lifebree posts" on storage.objects;
create policy "Members read media attached to visible Lifebree posts"
on storage.objects for select to authenticated
using (
  bucket_id = 'lifebree-post-media'
  and exists (
    select 1
    from public.lifebree_posts p
    where (p.media_url = storage.objects.name or p.media_urls @> array[storage.objects.name])
      and (p.visibility = 'public' or p.author_id = (select auth.uid()))
  )
);

drop policy if exists "Members update their own Lifebree post media" on storage.objects;
create policy "Members update their own Lifebree post media"
on storage.objects for update to authenticated
using (
  bucket_id = 'lifebree-post-media'
  and (storage.foldername(name))[1] = (select auth.uid())::text
)
with check (
  bucket_id = 'lifebree-post-media'
  and (storage.foldername(name))[1] = (select auth.uid())::text
);

drop policy if exists "Members delete their own Lifebree post media" on storage.objects;
create policy "Members delete their own Lifebree post media"
on storage.objects for delete to authenticated
using (
  bucket_id = 'lifebree-post-media'
  and (storage.foldername(name))[1] = (select auth.uid())::text
);
