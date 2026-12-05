import { createClient } from "@/lib/supabase/client";

export type SocialChannel = "legacy" | "lifestyle";
export type SocialPost = {
  id: string;
  authorId: string;
  authorName: string;
  authorUsername: string | null;
  authorAvatarUrl: string | null;
  channel: SocialChannel;
  content: string;
  mediaUrl: string | null;
  mediaUrls: string[];
  mediaType: "image" | "video" | null;
  mediaTypes: Array<"image" | "video">;
  location: string | null;
  taggedUsernames: string[];
  postKind: "post" | "life_moment";
  visibility: "public" | "private";
  createdAt: string;
  likeCount: number;
  commentCount: number;
  repostCount: number;
  likedByMe: boolean;
  repostedByMe: boolean;
};

export type SocialComment = {
  id: string;
  authorName: string;
  content: string;
  createdAt: string;
};

export async function uploadSocialMedia(file: File): Promise<string> {
  const supabase = createClient();
  const { data: { user }, error: authError } = await supabase.auth.getUser();
  if (authError) throw authError;
  if (!user) throw new Error("Please sign in to upload media.");

  const allowed = ["image/jpeg", "image/png", "image/webp", "image/gif", "video/mp4", "video/webm", "video/quicktime"];
  if (!allowed.includes(file.type)) throw new Error("Choose a JPG, PNG, WebP, GIF, MP4, WebM or MOV file.");
  if (file.size > 50 * 1024 * 1024) throw new Error("Media must be 50 MB or smaller.");

  const safeName = file.name.replace(/[^a-zA-Z0-9._-]/g, "-");
  const path = `${user.id}/${crypto.randomUUID()}-${safeName}`;
  const { error } = await supabase.storage.from("lifebree-post-media").upload(path, file, {
    contentType: file.type,
    upsert: false,
  });
  if (error) throw error;
  return path;
}

export async function createSocialPost(input: {
  channel: SocialChannel;
  content: string;
  visibility: "public" | "private";
  mediaUrl?: string | null;
  mediaUrls?: string[];
  mediaType?: "image" | "video" | null;
  mediaTypes?: Array<"image" | "video">;
  location?: string | null;
  taggedUsernames?: string[];
  postKind?: "post" | "life_moment";
}) {
  const supabase = createClient();
  const { data: { user }, error: authError } = await supabase.auth.getUser();
  if (authError) throw authError;
  if (!user) throw new Error("Please sign in to publish a post.");
  if (!input.content.trim() && !input.mediaUrl && !(input.mediaUrls?.length)) throw new Error("Add some text or media before publishing.");

  const { error } = await supabase.from("lifebree_posts").insert({
    author_id: user.id,
    channel: input.channel,
    content: input.content.trim(),
    visibility: input.visibility,
    media_url: input.mediaUrl ?? input.mediaUrls?.[0] ?? null,
    media_urls: input.mediaUrls ?? (input.mediaUrl ? [input.mediaUrl] : []),
    media_type: input.mediaType ?? null,
    media_types: input.mediaTypes ?? (input.mediaType ? [input.mediaType] : []),
    location: input.location?.trim() || null,
    tagged_usernames: input.taggedUsernames ?? [],
    post_kind: input.postKind ?? "post",
  });
  if (error) throw error;
}

export async function togglePostLike(postId: string, liked: boolean) {
  const supabase = createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) throw new Error("Sign in to like posts.");

  const result = liked
    ? await supabase.from("lifebree_post_likes").delete().eq("post_id", postId).eq("user_id", user.id)
    : await supabase.from("lifebree_post_likes").insert({ post_id: postId, user_id: user.id });
  if (result.error) throw result.error;
}

export async function togglePostRepost(postId: string, reposted: boolean) {
  const supabase = createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) throw new Error("Sign in to repost.");

  const result = reposted
    ? await supabase.from("lifebree_post_reposts").delete().eq("post_id", postId).eq("user_id", user.id)
    : await supabase.from("lifebree_post_reposts").insert({ post_id: postId, user_id: user.id });
  if (result.error) throw result.error;
}

export async function loadPostComments(postId: string): Promise<SocialComment[]> {
  const { data, error } = await createClient()
    .from("lifebree_post_comments")
    .select("id,author_name,content,created_at")
    .eq("post_id", postId)
    .order("created_at", { ascending: true });
  if (error) throw error;
  return (data ?? []).map((row) => ({
    id: row.id,
    authorName: row.author_name,
    content: row.content,
    createdAt: row.created_at,
  }));
}

export async function addPostComment(postId: string, content: string) {
  const supabase = createClient();
  const { data: { user }, error: authError } = await supabase.auth.getUser();
  if (authError) throw authError;
  if (!user) throw new Error("Sign in to comment.");

  const { error } = await supabase.from("lifebree_post_comments").insert({
    post_id: postId,
    author_id: user.id,
    content: content.trim(),
  });
  if (error) throw error;
}

export async function sharePost(postId: string, channel: SocialChannel, content: string) {
  const url = `${window.location.origin}/home?channel=${channel}&post=${postId}`;
  if (navigator.share) {
    await navigator.share({ title: "A story on Lifebree", text: content, url });
  } else {
    await navigator.clipboard.writeText(url);
  }
}

export async function loadSocialFeed(channel: SocialChannel): Promise<SocialPost[]> {
  const supabase = createClient();
  const { data: { user } } = await supabase.auth.getUser();
  const { data, error } = await supabase
    .from("lifebree_posts")
    .select("id,author_id,author_name,channel,content,media_url,media_urls,media_type,media_types,location,tagged_usernames,post_kind,visibility,created_at")
    .eq("channel", channel)
    .order("created_at", { ascending: false })
    .limit(30);
  if (error) throw error;

  const rows = data ?? [];
  const authorIds = [...new Set(rows.map((row) => row.author_id))];
  const { data: authorProfiles, error: profilesError } = authorIds.length
    ? await supabase.rpc("get_social_author_profiles", { p_author_ids: authorIds })
    : { data: [], error: null };
  if (profilesError) throw profilesError;

  type AuthorProfile = { id: string; display_name: string | null; username: string | null; avatar_url: string | null };
  const profiles = (authorProfiles ?? []) as unknown as AuthorProfile[];
  const profileByAuthor = new Map(profiles.map((profile) => [profile.id, profile]));

  return Promise.all(rows.map(async (row) => {
    const authorProfile = profileByAuthor.get(row.author_id);
    const mediaPaths: string[] = row.media_urls?.length ? row.media_urls : row.media_url ? [row.media_url] : [];
    const [likes, comments, reposts, myLike, myRepost, mediaResults] = await Promise.all([
      supabase.from("lifebree_post_likes").select("id", { count: "exact", head: true }).eq("post_id", row.id),
      supabase.from("lifebree_post_comments").select("id", { count: "exact", head: true }).eq("post_id", row.id),
      supabase.from("lifebree_post_reposts").select("id", { count: "exact", head: true }).eq("post_id", row.id),
      user ? supabase.from("lifebree_post_likes").select("id").eq("post_id", row.id).eq("user_id", user.id).maybeSingle() : Promise.resolve({ data: null, error: null }),
      user ? supabase.from("lifebree_post_reposts").select("id").eq("post_id", row.id).eq("user_id", user.id).maybeSingle() : Promise.resolve({ data: null, error: null }),
      Promise.all(mediaPaths.map((path: string) => path.startsWith("http")
        ? Promise.resolve({ data: { signedUrl: path }, error: null })
        : supabase.storage.from("lifebree-post-media").createSignedUrl(path, 3600))),
    ]);
    for (const result of [likes, comments, reposts, myLike, myRepost, ...mediaResults]) {
      if (result.error) throw result.error;
    }

    return {
      id: row.id,
      authorId: row.author_id,
      authorName: authorProfile?.display_name?.trim() || row.author_name,
      authorUsername: authorProfile?.username ?? null,
      authorAvatarUrl: authorProfile?.avatar_url ?? null,
      channel: row.channel as SocialChannel,
      content: row.content,
      mediaUrl: mediaResults[0]?.data?.signedUrl ?? null,
      mediaUrls: mediaResults.map((result) => result.data?.signedUrl).filter((url): url is string => !!url),
      mediaType: (row.media_type ?? null) as "image" | "video" | null,
      mediaTypes: (row.media_types ?? []) as Array<"image" | "video">,
      location: row.location ?? null,
      taggedUsernames: row.tagged_usernames ?? [],
      postKind: (row.post_kind ?? "post") as "post" | "life_moment",
      visibility: row.visibility as "public" | "private",
      createdAt: row.created_at,
      likeCount: likes.count ?? 0,
      commentCount: comments.count ?? 0,
      repostCount: reposts.count ?? 0,
      likedByMe: !!myLike.data,
      repostedByMe: !!myRepost.data,
    };
  }));
}
