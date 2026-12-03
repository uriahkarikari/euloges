"use client";

import { useEffect, useState } from "react";

import {
  loadProfilePreferences,
  saveProfilePreferences,
  type ProfilePreferences,
} from "@/lib/profilePreferencesRepository";

const defaultPreferences: ProfilePreferences = {
  profile_visibility: "public",
  friend_request_policy: "anyone",
  follow_policy: "anyone",
};

export default function SettingsPage() {
  const [preferences, setPreferences] =
    useState<ProfilePreferences>(defaultPreferences);
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState("");
  const [success, setSuccess] = useState("");

  useEffect(() => {
    let cancelled = false;

    async function loadPreferences() {
      try {
        const data = await loadProfilePreferences();

        if (!cancelled) {
          setPreferences(data);
        }
     console.error("Unable to load profile preferences:", {
       message: error instanceof Error ? error.message : String(error),
       code: (error as { code?: string })?.code,
       details: (error as { details?: string })?.details,
       hint: (error as { hint?: string })?.hint,
       status: (error as { status?: number })?.status,
     });

        if (!cancelled) {
          setError("Unable to load your privacy preferences.");
        }
      } finally {
        if (!cancelled) {
          setLoading(false);
        }
      }
    }

    void loadPreferences();

    return () => {
      cancelled = true;
    };
  }, []);

  function updatePreference<K extends keyof ProfilePreferences>(
    key: K,
    value: ProfilePreferences[K],
  ) {
    setPreferences((current) => ({ ...current, [key]: value }));
    setSuccess("");
  }

  async function handleSave() {
    try {
      setSaving(true);
      setError("");
      setSuccess("");

      await saveProfilePreferences(preferences);
      setSuccess("Your privacy preferences have been saved.");
    } catch (error) {
      console.error("Unable to save profile preferences:", error);
      setError("Unable to save your preferences. Please try again.");
    } finally {
      setSaving(false);
    }
  }

  if (loading) {
    return (
      <main className="p-6">
        <p className="text-sm text-black/50">Loading settings...</p>
      </main>
    );
  }

  return (
    <main className="p-6">
      <div className="mx-auto max-w-3xl">
        <div className="mb-8">
          <p className="text-xs font-medium uppercase tracking-[0.18em] text-black/40">
            Account
          </p>
          <h1 className="mt-2 text-3xl font-semibold text-[#2F2F2F]">
            Settings
          </h1>
          <p className="mt-2 max-w-2xl text-sm leading-6 text-black/50">
            Choose who can see your profile and contact you.
          </p>
        </div>

        <section className="space-y-6 rounded-2xl border border-black/10 bg-white p-5 sm:p-6">
          <div>
            <label
              htmlFor="profile-visibility"
              className="block text-sm font-medium text-[#2F2F2F]"
            >
              Profile visibility
            </label>
            <p className="mt-1 text-sm text-black/50">
              Choose who can view your profile.
            </p>
            <select
              id="profile-visibility"
              value={preferences.profile_visibility}
              onChange={(event) =>
                updatePreference(
                  "profile_visibility",
                  event.target.value as ProfilePreferences["profile_visibility"],
                )
              }
              className="mt-3 w-full rounded-xl border border-black/15 bg-white px-3 py-3 text-sm text-[#2F2F2F]"
            >
              <option value="public">Public — anyone can view it</option>
              <option value="friends_only">Friends only</option>
              <option value="private">Private — only you</option>
            </select>
          </div>

          <div className="border-t border-black/10 pt-6">
            <label
              htmlFor="friend-request-policy"
              className="block text-sm font-medium text-[#2F2F2F]"
            >
              Friend requests
            </label>
            <p className="mt-1 text-sm text-black/50">
              Choose who can send you a friend request.
            </p>
            <select
              id="friend-request-policy"
              value={preferences.friend_request_policy}
              onChange={(event) =>
                updatePreference(
                  "friend_request_policy",
                  event.target.value as ProfilePreferences["friend_request_policy"],
                )
              }
              className="mt-3 w-full rounded-xl border border-black/15 bg-white px-3 py-3 text-sm text-[#2F2F2F]"
            >
              <option value="anyone">Anyone</option>
              <option value="no_one">No one</option>
            </select>
          </div>

          <div className="border-t border-black/10 pt-6">
            <label
              htmlFor="follow-policy"
              className="block text-sm font-medium text-[#2F2F2F]"
            >
              Following
            </label>
            <p className="mt-1 text-sm text-black/50">
              Choose who can follow your profile.
            </p>
            <select
              id="follow-policy"
              value={preferences.follow_policy}
              onChange={(event) =>
                updatePreference(
                  "follow_policy",
                  event.target.value as ProfilePreferences["follow_policy"],
                )
              }
              className="mt-3 w-full rounded-xl border border-black/15 bg-white px-3 py-3 text-sm text-[#2F2F2F]"
            >
              <option value="anyone">Anyone</option>
              <option value="no_one">No one</option>
            </select>
          </div>

          {error && <p className="text-sm text-red-600">{error}</p>}
          {success && <p className="text-sm text-green-700">{success}</p>}

          <div className="border-t border-black/10 pt-6">
            <button
              type="button"
              onClick={handleSave}
              disabled={saving}
              className="rounded-xl bg-[#2F2F2F] px-5 py-3 text-sm font-medium text-white transition hover:bg-black disabled:cursor-not-allowed disabled:opacity-50"
            >
              {saving ? "Saving..." : "Save preferences"}
            </button>
          </div>
        </section>
      </div>
    </main>
  );
}
