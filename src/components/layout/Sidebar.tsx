"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import LogoutButton from "@/components/auth/LogoutButton";

const navClass = "flex items-center gap-3 rounded-xl px-3 py-2.5 text-sm text-[#625D55] transition hover:bg-[#F7F4EF] hover:text-[#302F2B]";
const subNavClass = "block rounded-lg px-3 py-2 text-sm text-[#817B72] transition hover:bg-[#F7F4EF] hover:text-[#302F2B]";

export default function Sidebar() {
  const router = useRouter();
  function createNewMemorial() {
    router.push(`/create-brochure?new=${crypto.randomUUID()}`);
  }

  return (
    <aside className="sticky top-4 rounded-2xl border border-[#E9E2D8] bg-white p-5 shadow-sm">
      <Link href="/home" className="block">
        <span className="text-2xl font-semibold tracking-tight text-[#302F2B]">Lifebree<span className="text-[#C9A44C]">.</span></span>
        <span className="mt-1 block text-xs text-[#918A80]">The Library of Life</span>
      </Link>

      <nav className="mt-8 space-y-1" aria-label="Main navigation">
        <Link href="/home" className={navClass}><span>⌂</span> Home</Link>
        <p className="px-3 pt-4 pb-1 text-[10px] font-semibold uppercase tracking-[0.18em] text-[#A17D32]">My Life</p>
        <Link href="/home?channel=lifestyle" className={navClass}><span>◉</span> Lifestyle</Link>
        <Link href="/home?channel=legacy" className={navClass}><span>▤</span> Legacy</Link>

        <details className="group rounded-xl" open>
          <summary className={navClass + " cursor-pointer list-none"}>
            <span>♡</span><span className="flex-1">Euloges</span><span className="text-xs text-[#A39D94] transition group-open:rotate-180">⌄</span>
          </summary>
          <div className="ml-7 mt-1 border-l border-[#EEE9E1] pl-2">
            <Link href="/memorials" className={subNavClass}>My Memorials</Link>
            <Link href="/create-brochure" className={subNavClass}>Create Brochure</Link>
            <button type="button" onClick={createNewMemorial} className={subNavClass + " w-full text-left"}>Create Memorial</button>
            <Link href="/condolence-books" className={subNavClass}>Book of Condolence</Link>
            <Link href="/invitations" className={subNavClass}>Invitations</Link>
          </div>
        </details>

        <p className="px-3 pt-4 pb-1 text-[10px] font-semibold uppercase tracking-[0.18em] text-[#A17D32]">Your Circle</p>
        <div className={navClass + " cursor-default opacity-60"}><span>♧</span><span className="flex-1">Connections</span><span className="text-[9px] uppercase tracking-wide">Soon</span></div>
        <div className={navClass + " cursor-default opacity-60"}><span>☆</span><span className="flex-1">Saved</span><span className="text-[9px] uppercase tracking-wide">Soon</span></div>
        <Link href="/analytics" className={navClass}><span>▥</span> Insights</Link>
        <Link href="/settings" className={navClass}><span>⚙</span> Settings</Link>
      </nav>

      <div className="mt-8 border-t border-[#EEE9E1] pt-6">
        <p className="px-3 text-[10px] font-semibold uppercase tracking-[0.18em] text-[#A17D32]">Create something</p>
        <div className="mt-3 space-y-1">
          <Link href="/home?channel=lifestyle" className={navClass}><span>＋</span> Share a post</Link>
          <Link href="/home?channel=legacy" className={navClass}><span>✧</span> Add to Legacy</Link>
          <Link href="/create-brochure" className={navClass}><span>▧</span> Create a brochure</Link>
          <button type="button" onClick={createNewMemorial} className={navClass + " w-full text-left"}><span>♡</span> Create a memorial</button>
        </div>
      </div>

      <div className="mt-8 rounded-xl bg-[#F7F4EF] p-4">
        <p className="text-sm font-semibold text-[#514C45]">Your stories, your choices.</p>
        <p className="mt-1 text-xs leading-5 text-[#817B72]">Share what you want. Preserve what matters. Keep control of your memories.</p>
      </div>

      <div className="mt-6 border-t border-[#EEE9E1] pt-5"><LogoutButton /></div>
    </aside>
  );
}
