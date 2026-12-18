import { getViewer } from "@/lib/auth";

export async function GET() {
  const { supabase, user, profile } = await getViewer();
  if (!user || profile?.status !== "approved" || profile?.role !== "admin") return Response.json({ jobs: [] }, { status: 403 });
  const since = new Date(Date.now() - 2 * 24 * 3600 * 1000).toISOString();
  const { data } = await supabase.from("ingest_jobs").select("id, status, label, url, message, article_id, created_at")
    .gte("created_at", since).order("id", { ascending: false }).limit(40);
  // Totals across the whole recent batch (the list below is only the newest 40, which hides most of a big upload).
  const counts = {};
  await Promise.all(["queued", "running", "done", "failed"].map(async (st) => {
    const { count } = await supabase.from("ingest_jobs").select("id", { count: "exact", head: true }).eq("status", st).gte("created_at", since);
    counts[st] = count ?? 0;
  }));
  const { data: live } = await supabase.from("ingest_jobs").select("id, status, label, url, message, article_id, created_at")
    .eq("status", "running").gte("created_at", since).order("id");
  const { data: runs } = await supabase.from("cite_runs").select("id, status, phase, message, scanned, processed, added, how_many, created_at")
    .gte("created_at", since).order("id", { ascending: false }).limit(1);   // null/empty if the table isn't set up
  const { data: bg } = await supabase.from("bg_runs").select("id, kind, status, phase, message, progress, created_at")
    .gte("created_at", since).order("id", { ascending: false }).limit(4);   // null/empty if the table isn't set up
  // How many articles wait in Review, so the panel can refresh the header's counter when background work adds some.
  const { count: pending } = await supabase.from("articles").select("id", { count: "exact", head: true }).eq("status", "pending");
  const seen = new Set((data ?? []).map((j) => j.id));
  const jobs = [...(live ?? []).filter((j) => !seen.has(j.id)), ...(data ?? [])];
  return Response.json({ counts, jobs, cite: runs?.[0] ?? null, bg: bg ?? [], pending: pending ?? null });
}
