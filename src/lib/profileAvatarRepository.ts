import { createClient } from "@/lib/supabase/client";

const BUCKET = "profile-avatars";
const MAX_FILE_SIZE = 2 * 1024 * 1024;

export async function loadMyProfileAvatar(): Promise<string | null> {
  const supabase = createClient();
  const { data: { user }, error: authError } = await supabase.auth.getUser();
  if (authError) throw authError;
  if (!user) throw new Error("Please sign in to manage your profile picture.");

  const { data, error } = await supabase.rpc("get_my_profile_avatar").maybeSingle();
  if (error) throw error;
  const profile = data as { avatar_url: string | null } | null;
  return profile?.avatar_url ?? null;
}

export async function saveProfileAvatar(file: File): Promise<string> {
  if (!["image/jpeg", "image/png", "image/webp"].includes(file.type)) {
    throw new Error("Choose a JPG, PNG or WebP image.");
  }
  if (file.size > MAX_FILE_SIZE) {
    throw new Error("Your profile picture must be 2 MB or smaller.");
  }

  const supabase = createClient();
  const { data: { user }, error: authError } = await supabase.auth.getUser();
  if (authError) throw authError;
  if (!user) throw new Error("Please sign in to upload a profile picture.");

  const oldUrl = await loadMyProfileAvatar();
  const extension = file.type === "image/jpeg" ? "jpg" : file.type === "image/png" ? "png" : "webp";
  const path = `${user.id}/avatar-${crypto.randomUUID()}.${extension}`;

  const { error: uploadError } = await supabase.storage.from(BUCKET).upload(path, file, {
    cacheControl: "3600",
    upsert: false,
    contentType: file.type,
  });
  if (uploadError) throw uploadError;

  const { data: publicData } = supabase.storage.from(BUCKET).getPublicUrl(path);
  const avatarUrl = publicData.publicUrl;

  const { error: updateError } = await supabase.rpc("update_my_profile_avatar", {
    p_avatar_url: avatarUrl,
  });
  if (updateError) {
    await supabase.storage.from(BUCKET).remove([path]);
    throw updateError;
  }

  const oldPath = getOwnAvatarPath(oldUrl, user.id);
  if (oldPath) await supabase.storage.from(BUCKET).remove([oldPath]);
  return avatarUrl;
}

export async function removeProfileAvatar(): Promise<void> {
  const supabase = createClient();
  const { data: { user }, error: authError } = await supabase.auth.getUser();
  if (authError) throw authError;
  if (!user) throw new Error("Please sign in to manage your profile picture.");

  const oldUrl = await loadMyProfileAvatar();
  const { error } = await supabase.rpc("update_my_profile_avatar", { p_avatar_url: null });
  if (error) throw error;

  const oldPath = getOwnAvatarPath(oldUrl, user.id);
  if (oldPath) {
    const { error: removeError } = await supabase.storage.from(BUCKET).remove([oldPath]);
    if (removeError) throw removeError;
  }
}

function getOwnAvatarPath(url: string | null, userId: string): string | null {
  if (!url) return null;
  const marker = `/storage/v1/object/public/${BUCKET}/`;
  const index = url.indexOf(marker);
  if (index < 0) return null;
  const path = decodeURIComponent(url.slice(index + marker.length));
  return path.startsWith(`${userId}/`) ? path : null;
}
