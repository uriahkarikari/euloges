"use client";

import { useState } from "react";
import Link from "next/link";
import {
  addPostComment,
  loadPostComments,
  sharePost,
  togglePostLike,
  togglePostRepost,
  type SocialComment,
  type SocialPost,
} from "@/lib/socialFeedRepository";

function authorInitials(name: string): string {
  const parts = name.trim().split(/\\s+/).filter(Boolean);
  return (parts.length > 1 ? parts[0][0] + parts[parts.length - 1][0] : parts[0]?.slice(0, 2) || "L").toUpperCase();
}

export default function SocialPostCard({ post, onChanged }: { post: SocialPost; onChanged: () => void }) {
  const [liked, setLiked] = useState(post.likedByMe);
  const [likes, setLikes] = useState(post.likeCount);
  const [reposted, setReposted] = useState(post.repostedByMe);
  const [reposts, setReposts] = useState(post.repostCount);
  const [commentsOpen, setCommentsOpen] = useState(false);
  const [comments, setComments] = useState<SocialComment[]>([]);
  const [comment, setComment] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const date = new Date(post.createdAt);
  const timestamp = Number.isNaN(date.getTime()) ? "Recently" : date.toLocaleString(undefined, { dateStyle: "medium", timeStyle: "short" });

  async function handleLike() {
    setError("");
    setBusy(true);
    try {
      await togglePostLike(post.id, liked);
      setLiked(!liked);
      setLikes((value) => Math.max(0, value + (liked ? -1 : 1)));
    } catch (cause) {
      setError(cause instanceof Error ? cause.message : "Unable to update like.");
    } finally { setBusy(false); }
  }

  async function handleRepost() {
    setError("");
    setBusy(true);
    try {
      await togglePostRepost(post.id, reposted);
      setReposted(!reposted);
      setReposts((value) => Math.max(0, value + (reposted ? -1 : 1)));
    } catch (cause) {
      setError(cause instanceof Error ? cause.message : "Unable to repost.");
    } finally { setBusy(false); }
  }

  async function toggleComments() {
    const next = !commentsOpen;
    setCommentsOpen(next);
    if (next && comments.length === 0) {
      try { setComments(await loadPostComments(post.id)); }
      catch (cause) { setError(cause instanceof Error ? cause.message : "Unable to load comments."); }
    }
  }

  async function submitComment() {
    if (!comment.trim()) return;
    setBusy(true);
    setError("");
    try {
      await addPostComment(post.id, comment);
      setComment("");
      setComments(await loadPostComments(post.id));
      onChanged();
    } catch (cause) {
      setError(cause instanceof Error ? cause.message : "Unable to add comment.");
    } finally { setBusy(false); }
  }

  return (
    <article className="rounded-2xl border border-[#E9E2D8] bg-white p-5 shadow-sm">
      {post.visibility === "private" && <p className="mb-3 text-[10px] font-semibold uppercase tracking-wider text-[#9A762F]">Private · Only you</p>}
      <header className="flex items-start justify-between gap-3">
        <div className="flex min-w-0 items-center gap-3">
          <div className="flex h-11 w-11 shrink-0 items-center justify-center overflow-hidden rounded-full border border-[#E9E2D8] bg-[#F7F4EF] text-sm font-semibold text-[#8B7443]">
            {post.authorAvatarUrl
              ? <img src={post.authorAvatarUrl} alt={`${post.authorName}'s profile`} className="h-full w-full object-cover" />
              : authorInitials(post.authorName)}
          </div>
          <div className="min-w-0">
            {post.authorUsername ? (
              <Link href={`/profile/${post.authorUsername}`} className="truncate font-semibold text-[#302F2B] hover:underline">{post.authorName}</Link>
            ) : <p className="truncate font-semibold text-[#302F2B]">{post.authorName}</p>}
            <p className="mt-1 text-xs text-[#918A80]">{post.authorUsername ? `@${post.authorUsername} · ` : ""}{post.channel === "legacy" ? "Legacy" : "Lifestyle"} · {timestamp}</p>
          </div>
        </div>
        <span className="shrink-0 rounded-full bg-[#F7F4EF] px-3 py-1 text-[10px] text-[#817B72]">{post.channel}</span>
      </header>
      {post.postKind === "life_moment" && <p className="mt-4 inline-flex rounded-full bg-[#F7F1E3] px-3 py-1 text-[10px] font-semibold uppercase tracking-wider text-[#8C6B2C]">Life Moment</p>}
      <p className="mt-3 whitespace-pre-wrap text-sm leading-7 text-[#514C45]">{post.content}</p>
      {post.location && <p className="mt-2 text-xs text-[#918A80]">⌖ {post.location}</p>}
      {post.taggedUsernames.length > 0 && <p className="mt-2 text-xs text-[#918A80]">With {post.taggedUsernames.map((name) => `@${name}`).join(", ")}</p>}
      {post.mediaUrls.length > 0 && <div className={`mt-4 grid gap-2 ${post.mediaUrls.length > 1 ? "sm:grid-cols-2" : "grid-cols-1"}`}>
        {post.mediaUrls.map((url, index) => (post.mediaTypes[index] ?? post.mediaType) === "video"
          ? <video key={url} src={url} controls playsInline className="max-h-[480px] w-full rounded-xl bg-[#F7F4EF]" />
          : <img key={url} src={url} alt={`Post attachment ${index + 1}`} className="max-h-[480px] w-full rounded-xl object-contain bg-[#F7F4EF]" />)}
      </div>}
      <div className="mt-5 flex flex-wrap gap-4 text-xs text-[#817B72]">
        <span>{likes} {likes === 1 ? "like" : "likes"}</span>
        <span>{comments.length || post.commentCount} comments</span>
        <span>{reposts} reposts</span>
      </div>
      <div className="mt-4 grid grid-cols-4 border-t border-[#EEE9E1] pt-2">
        <button type="button" aria-label={liked ? "Unlike post" : "Like post"} title={liked ? "Unlike" : "Like"} disabled={busy || post.visibility !== "public"} onClick={() => void handleLike()} className={`flex items-center justify-center gap-2 rounded-lg py-2.5 text-xs transition hover:bg-[#F7F4EF] ${liked ? "font-semibold text-[#A17D32]" : "text-[#817B72]"} disabled:opacity-40`}>
          <svg viewBox="0 0 24 24" className="h-5 w-5" fill={liked ? "currentColor" : "none"} stroke="currentColor" strokeWidth="1.8" aria-hidden="true"><path strokeLinecap="round" strokeLinejoin="round" d="M20.8 8.8c0 5.2-8.8 10-8.8 10s-8.8-4.8-8.8-10A4.8 4.8 0 0 1 12 6.5a4.8 4.8 0 0 1 8.8 2.3Z"/></svg><span>{likes}</span>
        </button>
        <button type="button" aria-label="Comment on post" title="Comment" onClick={() => void toggleComments()} className="flex items-center justify-center gap-2 rounded-lg py-2.5 text-xs text-[#817B72] transition hover:bg-[#F7F4EF]">
          <svg viewBox="0 0 24 24" className="h-5 w-5" fill="none" stroke="currentColor" strokeWidth="1.8" aria-hidden="true"><path strokeLinecap="round" strokeLinejoin="round" d="M20 11.5a7.5 7.5 0 0 1-7.5 7.5H5l1.8-3.1A7.5 7.5 0 1 1 20 11.5Z"/></svg><span>{post.commentCount}</span>
        </button>
        <button type="button" aria-label={reposted ? "Undo repost" : "Repost"} title={reposted ? "Undo repost" : "Repost"} disabled={busy || post.visibility !== "public"} onClick={() => void handleRepost()} className={`flex items-center justify-center gap-2 rounded-lg py-2.5 text-xs transition hover:bg-[#F7F4EF] ${reposted ? "font-semibold text-[#16845B]" : "text-[#817B72]"} disabled:opacity-40`}>
          <svg viewBox="0 0 24 24" className="h-5 w-5" fill="none" stroke="currentColor" strokeWidth="1.8" aria-hidden="true"><path strokeLinecap="round" strokeLinejoin="round" d="m17 3 4 4-4 4M3 7h18M7 21l-4-4 4-4m14 4H3"/></svg><span>{reposts}</span>
        </button>
        <button type="button" aria-label="Share post" title="Share" onClick={() => void sharePost(post.id, post.channel, post.content).catch((cause) => setError(cause instanceof Error ? cause.message : "Unable to share post."))} className="flex items-center justify-center rounded-lg py-2.5 text-[#817B72] transition hover:bg-[#F7F4EF]">
          <svg viewBox="0 0 24 24" className="h-5 w-5" fill="none" stroke="currentColor" strokeWidth="1.8" aria-hidden="true"><path strokeLinecap="round" strokeLinejoin="round" d="M12 16V3m0 0L7 8m5-5 5 5M5 13v6a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2v-6"/></svg>
        </button>
      </div>
      {commentsOpen && (
        <div className="mt-3 border-t border-[#EEE9E1] pt-4">
          <div className="space-y-3">
            {comments.map((entry) => <div key={entry.id} className="rounded-xl bg-[#FAF8F5] p-3"><p className="text-xs font-semibold text-[#514C45]">{entry.authorName}</p><p className="mt-1 whitespace-pre-wrap text-sm text-[#625D55]">{entry.content}</p></div>)}
            {comments.length === 0 && <p className="text-xs text-[#918A80]">No comments yet. Start the conversation.</p>}
          </div>
          <div className="mt-3 flex gap-2">
            <input value={comment} onChange={(event) => setComment(event.target.value)} maxLength={2000} placeholder="Write a comment…" className="min-w-0 flex-1 rounded-xl border border-[#E5DED3] px-3 py-2 text-sm outline-none focus:border-[#B99A5A]" />
            <button type="button" disabled={busy || !comment.trim() || post.visibility !== "public"} onClick={() => void submitComment()} className="rounded-xl bg-[#302F2B] px-4 py-2 text-xs text-white disabled:opacity-40">Reply</button>
          </div>
        </div>
      )}
      {error && <p role="alert" className="mt-3 text-xs text-red-600">{error}</p>}
    </article>
  );
}
