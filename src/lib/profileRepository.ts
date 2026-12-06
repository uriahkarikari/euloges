import { createClient } from "@/lib/supabase/client";

export type LifebreeProfile = {
  id: string;
  display_name: string;
  username: string;
  bio: string | null;
  avatar_url: string | null;
  profile_visibility?: string;
};

export async function loadMyProfileDetails(): Promise<LifebreeProfile> {
  const supabase = createClient();
  const { data: { user }, error: authError } = await supabase.auth.getUser();
  if (authError) throw authError;
  if (!user) throw new Error("Please sign in to edit your profile.");
  const { data, error } = await supabase.rpc("get_my_profile_details").maybeSingle();
  if (error) throw error;
  if (!data) throw new Error("Your profile could not be found.");
  return data as LifebreeProfile;
}

export async function saveMyProfileDetails(input: {
  display_name: string;
  username: string;
  bio: string;
}): Promise<void> {
  const supabase = createClient();
  const { data: { user }, error: authError } = await supabase.auth.getUser();
  if (authError) throw authError;
  if (!user) throw new Error("Please sign in to edit your profile.");
  const { error } = await supabase.rpc("update_my_profile_details", {
    p_display_name: input.display_name.trim(),
    p_username: input.username.trim().toLowerCase().replace(/^@/, ""),
    p_bio: input.bio.trim(),
  });
  if (error) throw error;
}

export async function loadPublicProfile(username: string): Promise<LifebreeProfile | null> {
  const { data, error } = await createClient()
    .rpc("get_public_profile", { p_username: username.replace(/^@/, "") })
    .maybeSingle();
  if (error) throw error;
  return data as LifebreeProfile | null;
}
