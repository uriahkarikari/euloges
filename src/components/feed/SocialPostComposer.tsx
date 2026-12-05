"use client";

import { useEffect, useRef, useState } from "react";
import { createSocialPost, uploadSocialMedia, type SocialChannel } from "@/lib/socialFeedRepository";

type Props = {
  channel: SocialChannel;
  onPosted: () => void;
  allowChannelChange?: boolean;
};

type Attachment = { file: File; previewUrl: string };

export default function SocialPostComposer({ channel, onPosted, allowChannelChange = false }: Props) {
  const [destination, setDestination] = useState<SocialChannel>(channel);
  const [content, setContent] = useState("");
  const [visibility, setVisibility] = useState<"public" | "private">(channel === "legacy" ? "private" : "public");
  const [tagInput, setTagInput] = useState("");
  const [location, setLocation] = useState("");
  const [showTagInput, setShowTagInput] = useState(false);
  const [showLocationInput, setShowLocationInput] = useState(false);
  const [lifeMoment, setLifeMoment] = useState(false);
  const [attachments, setAttachments] = useState<Attachment[]>([]);
  const [posting, setPosting] = useState(false);
  const [error, setError] = useState("");
  const [notice, setNotice] = useState("");
  const fileInput = useRef<HTMLInputElement>(null);
  const objectUrls = useRef<string[]>([]);

  useEffect(() => () => objectUrls.current.forEach((url) => URL.revokeObjectURL(url)), []);

  const taggedUsernames = tagInput
    .split(/[\s,]+/)
    .map((name) => name.trim().replace(/^@/, "").toLowerCase())
    .filter((name) => /^[a-z0-9_]{3,30}$/.test(name));

  function chooseFiles(fileList: FileList | null) {
    const files = Array.from(fileList ?? []);
    const next = files.map((file) => {
      const previewUrl = URL.createObjectURL(file);
      objectUrls.current.push(previewUrl);
      return { file, previewUrl };
    });
    setAttachments(next);
  }

  function removeAttachment(index: number) {
    const target = attachments[index];
    if (target) {
      URL.revokeObjectURL(target.previewUrl);
      objectUrls.current = objectUrls.current.filter((url) => url !== target.previewUrl);
    }
    setAttachments((current) => current.filter((_, itemIndex) => itemIndex !== index));
  }

  async function submit() {
    setError("");
    setNotice("");
    if (!content.trim() && attachments.length === 0) {
      setError("Write something or attach a photo or video.");
      return;
    }
    setPosting(true);
    try {
      const files = attachments.map((attachment) => attachment.file);
      const mediaUrls = files.length ? await Promise.all(files.map(uploadSocialMedia)) : [];
      await createSocialPost({
        channel: destination,
        content,
        visibility,
        mediaUrl: mediaUrls[0] ?? null,
        mediaUrls,
        mediaType: files[0] ? (files[0].type.startsWith("video/") ? "video" : "image") : null,
        mediaTypes: files.map((file) => file.type.startsWith("video/") ? "video" : "image"),
        location,
        taggedUsernames,
        postKind: lifeMoment ? "life_moment" : "post",
      });
      attachments.forEach((attachment) => URL.revokeObjectURL(attachment.previewUrl));
      objectUrls.current = objectUrls.current.filter((url) => !attachments.some((attachment) => attachment.previewUrl === url));
      setContent("");
      setAttachments([]);
      setTagInput("");
      setLocation("");
      setLifeMoment(false);
      if (fileInput.current) fileInput.current.value = "";
      setNotice(lifeMoment ? "Your Life Moment has been preserved." : "Your post has been published.");
      onPosted();
    } catch (cause) {
      setError(cause instanceof Error ? cause.message : "Unable to publish this post.");
    } finally {
      setPosting(false);
    }
  }

  return (
    <section className="rounded-2xl border border-[#E9E2D8] bg-white p-4 shadow-sm sm:p-5">
      <div className="flex items-center justify-between gap-3">
        <div>
          <p className="text-xs font-semibold uppercase tracking-[0.16em] text-[#A17D32]">Create</p>
          <h2 className="mt-1 font-semibold text-[#302F2B]">{lifeMoment ? "Capture a Life Moment" : destination === "legacy" ? "Preserve a story" : "Share a moment"}</h2>
        </div>
        {allowChannelChange ? (
          <select aria-label="Post destination" value={destination} onChange={(event) => setDestination(event.target.value as SocialChannel)} className="rounded-full border border-[#E5DED3] bg-white px-3 py-2 text-xs font-medium text-[#514C45]">
            <option value="lifestyle">Lifestyle</option>
            <option value="legacy">Legacy</option>
          </select>
        ) : (
          <span className="rounded-full bg-[#F7F4EF] px-3 py-1.5 text-xs text-[#817B72]">{destination === "legacy" ? "Legacy" : "Lifestyle"}</span>
        )}
      </div>

      <textarea
        value={content}
        onChange={(event) => setContent(event.target.value)}
        maxLength={5000}
        rows={4}
        placeholder={destination === "legacy" ? "Share a family story, a lesson, a memory or a piece of history..." : "What would you like to share about life today?"}
        className="mt-4 w-full resize-y rounded-xl border border-[#E5DED3] bg-[#FCFBF9] p-3 text-sm leading-6 text-[#302F2B] outline-none placeholder:text-[#AAA399] focus:border-[#B99A5A]"
      />
      <div className="mt-1 flex justify-end text-[11px] text-[#A39D94]">{content.length}/5000</div>

      {attachments.length > 0 && (
        <div className="mt-3 grid gap-2 sm:grid-cols-2">
          {attachments.map((attachment, index) => <div key={attachment.previewUrl} className="relative overflow-hidden rounded-xl border border-[#EEE9E1] bg-[#F7F4EF]">
            {attachment.file.type.startsWith("video/")
              ? <video src={attachment.previewUrl} controls className="h-48 w-full object-contain" />
              : <img src={attachment.previewUrl} alt={`Selected upload ${index + 1}`} className="h-48 w-full object-contain" />}
            <button type="button" onClick={() => removeAttachment(index)} className="absolute right-2 top-2 rounded-full bg-black/70 px-3 py-1.5 text-xs text-white hover:bg-black">Remove</button>
          </div>)}
        </div>
      )}

      <div className="mt-3 flex flex-wrap items-center gap-2 border-t border-[#EEE9E1] pt-3">
        <input ref={fileInput} type="file" accept="image/jpeg,image/png,image/webp,image/gif,video/mp4,video/webm,video/quicktime" multiple className="sr-only" onChange={(event) => chooseFiles(event.target.files)} />
        <button type="button" onClick={() => setShowTagInput((open) => !open)} aria-label="Tag people" aria-pressed={showTagInput} title="Tag people" className={`flex h-9 w-9 items-center justify-center rounded-full border transition hover:bg-[#F7F4EF] ${showTagInput || tagInput ? "border-[#B99A5A] bg-[#F7F4EF] text-[#8B6B2C]" : "border-[#E5DED3] text-[#625D55]"}`}>
          <svg viewBox="0 0 24 24" aria-hidden="true" className="h-[18px] w-[18px]" fill="none" stroke="currentColor" strokeWidth="1.7" strokeLinecap="round" strokeLinejoin="round"><circle cx="9" cy="8" r="3.2"/><path d="M3.5 19c.5-3 2.5-4.7 5.5-4.7 1.5 0 2.7.4 3.7 1.2M18 8v6m-3-3h6"/></svg>
        </button>
        <button type="button" onClick={() => setShowLocationInput((open) => !open)} aria-label="Add location" aria-pressed={showLocationInput} title="Add location" className={`flex h-9 w-9 items-center justify-center rounded-full border transition hover:bg-[#F7F4EF] ${showLocationInput || location ? "border-[#B99A5A] bg-[#F7F4EF] text-[#8B6B2C]" : "border-[#E5DED3] text-[#625D55]"}`}>
          <svg viewBox="0 0 24 24" aria-hidden="true" className="h-[18px] w-[18px]" fill="none" stroke="currentColor" strokeWidth="1.7" strokeLinecap="round" strokeLinejoin="round"><path d="M19 10c0 5-7 11-7 11S5 15 5 10a7 7 0 1 1 14 0Z"/><circle cx="12" cy="10" r="2.2"/></svg>
        </button>
        <button type="button" onClick={() => fileInput.current?.click()} aria-label="Add photo or video" title="Add photo or video" className="flex h-9 w-9 items-center justify-center rounded-full border border-[#E5DED3] text-[#625D55] transition hover:bg-[#F7F4EF]">
          <svg viewBox="0 0 24 24" aria-hidden="true" className="h-[18px] w-[18px]" fill="none" stroke="currentColor" strokeWidth="1.7" strokeLinecap="round" strokeLinejoin="round"><rect x="3" y="4" width="18" height="16" rx="2.5"/><circle cx="8.5" cy="9" r="1.5"/><path d="m21 15-5-5L5 20"/></svg>
        </button>
        <button type="button" onClick={() => setLifeMoment((active) => !active)} aria-label="Mark as Life Moment" aria-pressed={lifeMoment} title="Life Moment" className={`flex h-9 w-9 items-center justify-center rounded-full border transition hover:bg-[#F7F4EF] ${lifeMoment ? "border-[#B99A5A] bg-[#F7F4EF] text-[#8B6B2C]" : "border-[#E5DED3] text-[#625D55]"}`}>
          <svg viewBox="0 0 24 24" aria-hidden="true" className="h-[18px] w-[18px]" fill="none" stroke="currentColor" strokeWidth="1.7" strokeLinecap="round" strokeLinejoin="round"><path d="m12 2 1.8 6.2L20 10l-6.2 1.8L12 18l-1.8-6.2L4 10l6.2-1.8L12 2Z"/><path d="m19 16 .8 2.2L22 19l-2.2.8L19 22l-.8-2.2L16 19l2.2-.8L19 16Z"/></svg>
        </button>
        {attachments.length > 0 && <span className="text-[11px] text-[#817B72]">{attachments.length} attached</span>}
        {lifeMoment && <span className="rounded-full bg-[#F7F4EF] px-2.5 py-1 text-[11px] font-medium text-[#8B6B2C]">Life Moment</span>}
      </div>

      {(showTagInput || showLocationInput) && <div className="mt-3 grid gap-2 sm:grid-cols-2">
        {showTagInput && <label className="text-xs text-[#817B72]">
          Tag people
          <input value={tagInput} onChange={(event) => setTagInput(event.target.value)} placeholder="@username, @anotherperson" className="mt-1 w-full rounded-lg border border-[#E5DED3] px-3 py-2 text-sm text-[#514C45] outline-none focus:border-[#B99A5A]" />
        </label>}
        {showLocationInput && <label className="text-xs text-[#817B72]">
          Add a location
          <input value={location} onChange={(event) => setLocation(event.target.value)} maxLength={160} placeholder="Where did this happen?" className="mt-1 w-full rounded-lg border border-[#E5DED3] px-3 py-2 text-sm text-[#514C45] outline-none focus:border-[#B99A5A]" />
        </label>}
      </div>}
      {taggedUsernames.length > 0 && <p className="mt-2 text-[11px] text-[#918A80]">Tagged: {taggedUsernames.map((name) => `@${name}`).join(", ")}</p>}

      <div className="mt-3 flex flex-wrap items-center justify-between gap-3">
        <div className="flex flex-wrap items-center gap-2">
        <div className="flex items-center gap-2">
          <label className="sr-only" htmlFor="lifebree-post-visibility">Post audience</label>
          <select id="lifebree-post-visibility" value={visibility} onChange={(event) => setVisibility(event.target.value as "public" | "private")} className="rounded-lg border border-[#E5DED3] bg-white px-2 py-2 text-xs text-[#514C45]">
            <option value="private">Only me</option>
            <option value="public">Public</option>
          </select>
          <button type="button" onClick={() => void submit()} disabled={posting || (!content.trim() && attachments.length === 0)} className="rounded-full bg-[#302F2B] px-5 py-2.5 text-sm font-medium text-white transition hover:bg-black disabled:cursor-not-allowed disabled:opacity-50">
            {posting ? "Publishing…" : lifeMoment ? "Preserve moment" : "Post"}
          </button>
        </div>
      </div>
      <p className="mt-2 text-[11px] text-[#A39D94]">Add multiple photos or videos; each file can be up to 50 MB. Use @usernames to identify people; tagging does not notify them yet.</p>
      {error && <p role="alert" className="mt-3 text-sm text-red-600">{error}</p>}
      {notice && <p role="status" className="mt-3 text-sm text-green-700">{notice}</p>}
    </section>
  );
}
