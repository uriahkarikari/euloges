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

      <div className="mt-3 grid gap-2 sm:grid-cols-2">
        <label className="text-xs text-[#817B72]">
          Tag people
          <input value={tagInput} onChange={(event) => setTagInput(event.target.value)} placeholder="@username, @anotherperson" className="mt-1 w-full rounded-lg border border-[#E5DED3] px-3 py-2 text-sm text-[#514C45] outline-none focus:border-[#B99A5A]" />
        </label>
        <label className="text-xs text-[#817B72]">
          Add a location
          <input value={location} onChange={(event) => setLocation(event.target.value)} maxLength={160} placeholder="Where did this happen?" className="mt-1 w-full rounded-lg border border-[#E5DED3] px-3 py-2 text-sm text-[#514C45] outline-none focus:border-[#B99A5A]" />
        </label>
      </div>
      {taggedUsernames.length > 0 && <p className="mt-2 text-[11px] text-[#918A80]">Tagged: {taggedUsernames.map((name) => `@${name}`).join(", ")}</p>}

      <div className="mt-4 flex flex-wrap items-center justify-between gap-3 border-t border-[#EEE9E1] pt-3">
        <div className="flex flex-wrap items-center gap-2">
          <input ref={fileInput} type="file" accept="image/jpeg,image/png,image/webp,image/gif,video/mp4,video/webm,video/quicktime" multiple className="sr-only" onChange={(event) => chooseFiles(event.target.files)} />
          <button type="button" onClick={() => fileInput.current?.click()} className="rounded-full border border-[#E5DED3] px-3 py-2 text-xs font-medium text-[#625D55] transition hover:bg-[#F7F4EF]">＋ Photo / video</button>
          <label className="flex items-center gap-2 rounded-full border border-[#E5DED3] px-3 py-2 text-xs text-[#625D55]">
            <input type="checkbox" checked={lifeMoment} onChange={(event) => setLifeMoment(event.target.checked)} className="accent-[#A17D32]" />
            Life Moment
          </label>
        </div>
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
