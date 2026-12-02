import Link from "next/link";
import { notFound, redirect } from "next/navigation";
import { ArrowLeft } from "lucide-react";
import { z } from "zod";
import { effectiveStatus, issueNumber } from "@/lib/model";
import { adminRecipe } from "@/lib/recipes";
import { tableSession } from "@/lib/supabase";
import { JournalEditor } from "./editor";

export default async function EditJournal({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  if (!z.uuid().safeParse(id).success) notFound();
  const session = await tableSession();
  if (!session) redirect(`/admin/login?next=${encodeURIComponent(`/admin/recipes/${id}/journal`)}`);
  const recipe = await adminRecipe(session.client, id);
  if (!recipe || effectiveStatus(recipe) !== "published") notFound();
  const { kitchen } = session;
  return <>
    <Link className="text-link" href={`/recipes/${recipe.slug}`}><ArrowLeft size={17} aria-hidden="true" /> Back to the recipe</Link>
    <header className="admin-title editor-title">
      <div><p className="eyebrow section-kicker"><span /> Week {issueNumber(recipe.issue)} · {recipe.title}</p><h1>{kitchen.name}’s kitchen<span className="red">.</span></h1></div>
    </header>
    <JournalEditor id={id} version={recipe.version} initial={recipe.submissions.find((entry) => entry.kitchen === kitchen.id)
      ?? { kitchen: kitchen.id, cookedOn: null, comment: "", photos: [] }} />
  </>;
}
