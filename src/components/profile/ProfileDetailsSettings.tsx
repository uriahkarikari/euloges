"use client";

import { useEffect, useState } from "react";
import { loadMyProfileDetails, saveMyProfileDetails } from "@/lib/profileRepository";

export default function ProfileDetailsSettings() {
  const [displayName, setDisplayName] = useState("");
  const [username, setUsername] = useState("");
  const [bio, setBio] = useState("");
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState("");
  const [notice, setNotice] = useState("");

  useEffect(() => {
    let cancelled = false;
    loadMyProfileDetails().then((profile) => {
      if (cancelled) return;
      setDisplayName(profile.display_name ?? "");
      setUsername(profile.username ?? "");
      setBio(profile.bio ?? "");
    }).catch((cause) => {
      if (!cancelled) setError(cause instanceof Error ? cause.message : "Unable to load profile details.");
    }).finally(() => {
      if (!cancelled) setLoading(false);
    });
    return () => { cancelled = true; };
  }, []);

  async function handleSave(event: React.FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setSaving(true);
    setError("");
    setNotice("");
    try {
      await saveMyProfileDetails({ display_name: displayName, username, bio });
      setUsername(username.trim().toLowerCase().replace(/^@/, ""));
      setNotice("Your profile has been updated.");
    } catch (cause) {
      setError(cause instanceof Error ? cause.message : "Unable to update your profile.");
    } finally {
      setSaving(false);
    }
  }

  return (
    <section className="mb-6 rounded-2xl border border-black/10 bg-white p-5 sm:p-6">
      <div>
        <h2 className="text-base font-semibold text-[#2F2F2F]">Profile details</h2>
        <p className="mt-1 text-sm text-black/50">Choose how people see and identify you on Lifebree.</p>
      </div>
      <form onSubmit={(event) => void handleSave(event)} className="mt-5 space-y-4">
        <div>
          <label htmlFor="lifebree-display-name" className="block text-sm font-medium text-[#2F2F2F]">Display name</label>
          <input id="lifebree-display-name" value={displayName} onChange={(event) => setDisplayName(event.target.value)} maxLength={80} required disabled={loading || saving} className="mt-2 w-full rounded-xl border border-black/15 px-3 py-3 text-sm outline-none focus:border-[#B99A5A]" placeholder="Your name" />
          <p className="mt-1 text-xs text-black/40">Up to 80 characters.</p>
        </div>
        <div>
          <label htmlFor="lifebree-username" className="block text-sm font-medium text-[#2F2F2F]">Username</label>
          <div className="mt-2 flex items-center rounded-xl border border-black/15 px-3 focus-within:border-[#B99A5A]">
            <span className="text-sm text-black/40">@</span>
            <input id="lifebree-username" value={username} onChange={(event) => setUsername(event.target.value.toLowerCase().replace(/^@/, ""))} minLength={3} maxLength={20} pattern="[a-z0-9_]{3,20}" required disabled={loading || saving} className="w-full border-0 px-2 py-3 text-sm outline-none" placeholder="username" />
          </div>
          <p className="mt-1 text-xs text-black/40">3–20 characters: lowercase letters, numbers and underscores. Usernames must be unique.</p>
        </div>
        <div>
          <label htmlFor="lifebree-bio" className="block text-sm font-medium text-[#2F2F2F]">Bio</label>
          <textarea id="lifebree-bio" value={bio} onChange={(event) => setBio(event.target.value)} maxLength={160} rows={3} disabled={loading || saving} className="mt-2 w-full resize-y rounded-xl border border-black/15 px-3 py-3 text-sm outline-none focus:border-[#B99A5A]" placeholder="A little about you…" />
          <div className="mt-1 text-right text-xs text-black/40">{bio.length}/160</div>
        </div>
        {error && <p role="alert" className="text-sm text-red-600">{error}</p>}
        {notice && <p role="status" className="text-sm text-green-700">{notice}</p>}
        <button type="submit" disabled={loading || saving || !displayName.trim() || !username.trim()} className="rounded-xl bg-[#2F2F2F] px-5 py-3 text-sm font-medium text-white transition hover:bg-black disabled:opacity-50">{saving ? "Saving…" : "Save profile"}</button>
      </form>
    </section>
  );
}
