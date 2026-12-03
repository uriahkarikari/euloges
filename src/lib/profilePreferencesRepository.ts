import { createClient } from "@/lib/supabase/client";

export type ProfilePreferences = {
  profile_visibility: "public" | "friends_only" | "private";
  friend_request_policy: "anyone" | "no_one";
  follow_policy: "anyone" | "no_one";
};

export async function loadProfilePreferences(): Promise<ProfilePreferences> {
  const supabase = createClient();
  const { data: { user }, error: authError } = await supabase.auth.getUser();

  if (authError) throw authError;
  if (!user) throw new Error("Please sign in to manage your profile.");

  const { data, error } = await supabase
    .schema("public")
    .from("profiles")
    .select("profile_visibility,friend_request_policy,follow_policy")
    .eq("id", user.id)
    .single();

  if (error) throw error;
  return data as ProfilePreferences;
}

export async function saveProfilePreferences(
  preferences: ProfilePreferences,
): Promise<void> {
  const supabase = createClient();
  const { data: { user }, error: authError } = await supabase.auth.getUser();

  if (authError) throw authError;
  if (!user) throw new Error("Please sign in to manage your profile.");

  const { error } = await supabase
    .schema("public")
    .from("profiles")
    .update(preferences)
    .eq("id", user.id);

  if (error) throw error;
}
