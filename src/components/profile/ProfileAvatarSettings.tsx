"use client";

import { useEffect, useRef, useState } from "react";
import { loadMyProfileAvatar, removeProfileAvatar, saveProfileAvatar } from "@/lib/profileAvatarRepository";

function initialsFromName(name: string): string {
  const parts = name.trim().split(/\\s+/).filter(Boolean);
  return (parts.length > 1 ? parts[0][0] + parts[parts.length - 1][0] : parts[0]?.slice(0, 2) || "L").toUpperCase();
}

export default function ProfileAvatarSettings() {
  const inputRef = useRef<HTMLInputElement>(null);
  const [avatarUrl, setAvatarUrl] = useState<string | null>(null);
  const [displayName, setDisplayName] = useState("Lifebree member");
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState("");
  const [notice, setNotice] = useState("");

  useEffect(() => {
    let cancelled = false;
    async function load() {
      try {
        const [url, { createClient }] = await Promise.all([
          loadMyProfileAvatar(),
          import("@/lib/supabase/client"),
        ]);
        const supabase = createClient();
        const { data: { user } } = await supabase.auth.getUser();
        const name = user?.user_metadata?.full_name || user?.user_metadata?.name || user?.email?.split("@")[0] || "Lifebree member";
        if (!cancelled) {
          setAvatarUrl(url);
          setDisplayName(name);
        }
      } catch (cause) {
        if (!cancelled) setError(cause instanceof Error ? cause.message : "Unable to load your profile picture.");
      } finally {
        if (!cancelled) setLoading(false);
      }
    }
    void load();
    return () => { cancelled = true; };
  }, []);

  async function handleFile(file?: File) {
    if (!file) return;
    setSaving(true);
    setError("");
    setNotice("");
    try {
      const url = await saveProfileAvatar(file);
      setAvatarUrl(url);
      setNotice("Your profile picture has been updated.");
    } catch (cause) {
      setError(cause instanceof Error ? cause.message : "Unable to upload your profile picture.");
    } finally {
      setSaving(false);
      if (inputRef.current) inputRef.current.value = "";
    }
  }

  async function handleRemove() {
    setSaving(true);
    setError("");
    setNotice("");
    try {
      await removeProfileAvatar();
      setAvatarUrl(null);
      setNotice("Your profile picture has been removed.");
    } catch (cause) {
      setError(cause instanceof Error ? cause.message : "Unable to remove your profile picture.");
    } finally {
      setSaving(false);
    }
  }

  return (
    <section className="mb-6 rounded-2xl border border-black/10 bg-white p-5 sm:p-6">
      <div>
        <h2 className="text-base font-semibold text-[#2F2F2F]">Profile picture</h2>
        <p className="mt-1 text-sm text-black/50">This picture appears beside your posts and comments across Lifebree.</p>
      </div>
      <div className="mt-5 flex flex-wrap items-center gap-4">
        <div className="flex h-20 w-20 shrink-0 items-center justify-center overflow-hidden rounded-full border border-[#E9E2D8] bg-[#F7F4EF] text-lg font-semibold text-[#8B7443]">
          {avatarUrl ? <img src={avatarUrl} alt={`${displayName}'s profile`} className="h-full w-full object-cover" /> : initialsFromName(displayName)}
        </div>
        <div className="flex flex-wrap gap-2">
          <input ref={inputRef} type="file" accept="image/jpeg,image/png,image/webp" className="hidden" onChange={(event) => void handleFile(event.target.files?.[0])} />
          <button type="button" onClick={() => inputRef.current?.click()} disabled={loading || saving} className="rounded-xl bg-[#302F2B] px-4 py-2.5 text-sm font-medium text-white disabled:opacity-50">
            {saving ? "Saving…" : avatarUrl ? "Change picture" : "Upload picture"}
          </button>
          {avatarUrl && <button type="button" onClick={() => void handleRemove()} disabled={loading || saving} className="rounded-xl border border-[#E5DED3] px-4 py-2.5 text-sm text-[#625D55] disabled:opacity-50">Remove</button>}
        </div>
      </div>
      <p className="mt-3 text-xs text-[#918A80]">JPG, PNG or WebP. Maximum file size: 2 MB.</p>
      {error && <p role="alert" className="mt-3 text-sm text-red-600">{error}</p>}
      {notice && <p role="status" className="mt-3 text-sm text-green-700">{notice}</p>}
    </section>
  );
}
