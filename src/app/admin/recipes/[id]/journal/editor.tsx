"use client";

import { useState, useTransition, type FormEvent } from "react";
import type { Submission } from "@/lib/model";
import { saveSubmission } from "../../../actions";
import { SubmissionFields } from "../../submission-fields";

export function JournalEditor({ id, version, initial }: { id: string; version: number; initial: Submission }) {
  const [entry, setEntry] = useState(initial);
  const [savedVersion, setSavedVersion] = useState(version);
  const [uploading, setUploading] = useState(false);
  const [saving, startSaving] = useTransition();
  const [error, setError] = useState("");
  const [notice, setNotice] = useState("");

  function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (uploading || saving) return;
    setError("");
    setNotice("");
    startSaving(async () => {
      try {
        const result = await saveSubmission(id, savedVersion, entry);
        if (!result.saved) return setError(result.error);
        setSavedVersion(result.version);
        setNotice("Kitchen entry saved.");
      } catch {
        setError("The save couldn’t be confirmed. Check your connection and reload the entry.");
      }
    });
  }

  return <form className="admin-editor" onSubmit={submit}>
    <fieldset className="editor-fields" disabled={saving}>
      <section className="editor-panel" aria-label="Your kitchen entry">
        <SubmissionFields recipeId={id} entry={entry} disabled={uploading || saving} onBusy={setUploading} onChange={setEntry} />
        {error && <p className="form-error" role="alert">{error}</p>}
        {notice && <p className="admin-notice" role="status">{notice}</p>}
        <button type="submit" className="button button-red" disabled={uploading || saving}>{saving ? "Saving…" : uploading ? "Uploading photos…" : "Save kitchen entry"}</button>
      </section>
    </fieldset>
  </form>;
}
