"use client";

import { useEffect, useState } from "react";
import Link from "next/link";
import { useParams } from "next/navigation";
import { loadPublicProfile, type LifebreeProfile } from "@/lib/profileRepository";

function initials(name: string) {
  const parts = name.trim().split(/\s+/).filter(Boolean);
  return (parts.length > 1 ? parts[0][0] + parts[parts.length - 1][0] : parts[0]?.slice(0, 2) || "L").toUpperCase();
}

export default function PublicProfilePage() {
  const params = useParams<{ username: string }>();
  const [profile, setProfile] = useState<LifebreeProfile | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");

  useEffect(() => {
    let cancelled = false;
    loadPublicProfile(params.username).then((result) => {
      if (!cancelled) setProfile(result);
    }).catch((cause) => {
      if (!cancelled) setError(cause instanceof Error ? cause.message : "Unable to load this profile.");
    }).finally(() => {
      if (!cancelled) setLoading(false);
    });
    return () => { cancelled = true; };
  }, [params.username]);

  if (loading) return <main className="mx-auto max-w-2xl p-6 text-sm text-[#817B72]">Loading profile…</main>;
  if (error || !profile) return (
    <main className="mx-auto max-w-2xl p-6">
      <div className="rounded-2xl border border-[#E9E2D8] bg-white p-8 text-center">
        <h1 className="text-xl font-semibold text-[#302F2B]">Profile unavailable</h1>
        <p className="mt-2 text-sm text-[#817B72]">{error || "This profile may be private or may no longer exist."}</p>
        <Link href="/home" className="mt-5 inline-flex rounded-xl bg-[#302F2B] px-4 py-2 text-sm text-white">Back to Lifebree</Link>
      </div>
    </main>
  );

  return (
    <main className="mx-auto max-w-2xl p-4 sm:p-6">
      <div className="overflow-hidden rounded-2xl border border-[#E9E2D8] bg-white shadow-sm">
        <div className="h-28 bg-[#F1EBDD]" />
        <div className="px-6 pb-7">
          <div className="-mt-12 flex h-24 w-24 items-center justify-center overflow-hidden rounded-full border-4 border-white bg-[#F7F4EF] text-2xl font-semibold text-[#8B7443]">
            {profile.avatar_url ? <img src={profile.avatar_url} alt="" className="h-full w-full object-cover" /> : initials(profile.display_name || "Lifebree member")}
          </div>
          <h1 className="mt-4 text-2xl font-semibold text-[#302F2B]">{profile.display_name || "Lifebree member"}</h1>
          <p className="mt-1 text-sm text-[#918A80]">@{profile.username}</p>
          {profile.bio && <p className="mt-4 whitespace-pre-wrap text-sm leading-7 text-[#514C45]">{profile.bio}</p>}
          <div className="mt-6 border-t border-[#EEE9E1] pt-4 text-xs text-[#918A80]">A member of Lifebree · The Library of Life</div>
        </div>
      </div>
    </main>
  );
}
