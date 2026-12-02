"use client";

import type { Submission } from "@/lib/model";
import { PhotoEditor } from "./photo-editor";

export function SubmissionFields({ entry, onChange, ...upload }: {
  entry: Submission;
  onChange: (update: (entry: Submission) => Submission) => void;
  recipeId: string;
  disabled: boolean;
  onBusy: (busy: boolean) => void;
}) {
  return <>
    <div className="form-grid">
      <label>Cook date<input type="date" value={entry.cookedOn ?? ""} onChange={(event) => onChange((current) => ({ ...current, cookedOn: event.target.value || null }))} /></label>
      <label className="full-width">Comment<textarea value={entry.comment} maxLength={4000} rows={3} onChange={(event) => onChange((current) => ({ ...current, comment: event.target.value }))} /></label>
    </div>
    <PhotoEditor {...upload} label="Finished dish photos" photos={entry.photos} limit={16} onChange={(update) => onChange((current) => ({ ...current, photos: update(current.photos) }))} />
  </>;
}
