import Link from "next/link";
import { redirect } from "next/navigation";
import { tableSession } from "@/lib/supabase";
import { hasSupabase } from "@/lib/config";
import { journalReturnPath } from "@/lib/editor-schema";
import LoginForm from "./form";

export default async function Login({ searchParams }: { searchParams: Promise<{ next?: string }> }) {
  const next = journalReturnPath((await searchParams).next);
  if (await tableSession()) redirect(next);
  return <section className="admin-login">
    <p className="eyebrow section-kicker"><span /> The Tuesday Table</p>
    <h1>Sign in<span className="red">.</span></h1>
    {hasSupabase ? <LoginForm next={next} /> : <p className="admin-notice">This is the sample journal. Connect Supabase using the setup steps in the README to create and publish your own recipes.</p>}
    <Link className="text-link" href="/">Back to the journal</Link>
  </section>;
}
