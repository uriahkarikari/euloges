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
    .rpc("get_my_profile_preferences")
    .single();

  if (error) throw error;
  if (!data) throw new Error("Your profile preferences could not be found.");

  return data as ProfilePreferences;
}

export async function saveProfilePreferences(
  preferences: ProfilePreferences,
): Promise<void> {
  const supabase = createClient();
  const { data: { user }, error: authError } = await supabase.auth.getUser();

  if (authError) throw authError;
  if (!user) throw new Error("Please sign in to manage your profile.");

  const { error } = await supabase.rpc("update_my_profile_preferences", {
    p_profile_visibility: preferences.profile_visibility,
    p_friend_request_policy: preferences.friend_request_policy,
    p_follow_policy: preferences.follow_policy,
  });

  if (error) throw error;
}
