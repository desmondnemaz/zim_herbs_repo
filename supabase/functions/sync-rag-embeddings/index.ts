import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

interface SourceRow {
  doc_type: "remedy_case" | "herb_profile";
  source_id: string;
  content: string;
  metadata: Record<string, unknown>;
}

async function sha256Hex(text: string): Promise<string> {
  const bytes = new TextEncoder().encode(text);
  const hashBuffer = await crypto.subtle.digest("SHA-256", bytes);
  return Array.from(new Uint8Array(hashBuffer))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

async function batchGenerateGeminiEmbeddings(
  apiKey: string,
  texts: string[],
): Promise<number[][]> {
  const url =
    `https://generativelanguage.googleapis.com/v1beta/models/gemini-embedding-001:batchEmbedContents?key=${apiKey}`;

  const requests = texts.map((text) => ({
    model: "models/gemini-embedding-001",
    content: { parts: [{ text }] },
    taskType: "RETRIEVAL_DOCUMENT",
    outputDimensionality: 768,
  }));

  const response = await fetch(url, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ requests }),
  });

  if (!response.ok) {
    const errText = await response.text();
    throw new Error(`Gemini Batch Embedding API error (${response.status}): ${errText}`);
  }

  const data = await response.json();
  const embeddings = data?.embeddings;
  if (!Array.isArray(embeddings) || embeddings.length !== texts.length) {
    throw new Error("Gemini Batch Embedding API returned unexpected count.");
  }

  return embeddings.map((e: { values?: number[] }) => {
    if (!Array.isArray(e?.values) || e.values.length === 0) {
      throw new Error("Gemini Batch Embedding API returned an empty vector.");
    }
    return e.values;
  });
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    const geminiApiKey = Deno.env.get("GEMINI_API_KEY");

    if (!supabaseUrl || !serviceRoleKey || !geminiApiKey) {
      throw new Error(
        "Missing required secrets: SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, or GEMINI_API_KEY.",
      );
    }

    const adminClient = createClient(supabaseUrl, serviceRoleKey);

    // Authorize caller: must be service_role OR an authenticated admin/moderator
    const authHeader = req.headers.get("Authorization") ?? "";
    const token = authHeader.replace(/^Bearer\s+/i, "").trim();
    if (!token) {
      return new Response(
        JSON.stringify({ error: "Missing authorization token." }),
        { status: 401, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    if (token !== serviceRoleKey) {
      const { data: userData, error: userErr } = await adminClient.auth.getUser(token);
      if (userErr || !userData?.user) {
        return new Response(
          JSON.stringify({ error: `Invalid user session: ${userErr?.message ?? "unknown"}` }),
          { status: 401, headers: { ...corsHeaders, "Content-Type": "application/json" } },
        );
      }

      const { data: profile, error: profileErr } = await adminClient
        .from("user_profiles")
        .select("*")
        .eq("id", userData.user.id)
        .maybeSingle();

      if (profileErr) {
        throw new Error(`Failed to verify user profile: ${profileErr.message}`);
      }

      const role = (profile?.role ?? profile?.primary_role ?? "").toString().toLowerCase();
      const isStaff =
        profile?.is_admin === true ||
        profile?.is_moderator === true ||
        ["admin", "super_admin", "moderator"].includes(role);

      if (!isStaff) {
        return new Response(
          JSON.stringify({ error: "Forbidden: Admin or Moderator privileges required." }),
          { status: 403, headers: { ...corsHeaders, "Content-Type": "application/json" } },
        );
      }
    }

    // 1. Read all published records from the relational RAG view
    const { data: sourceRows, error: viewError } = await adminClient
      .from("rag_knowledge_source_v")
      .select("doc_type, source_id, content, metadata");

    if (viewError) {
      throw new Error(`Failed to query rag_knowledge_source_v: ${viewError.message}`);
    }

    const rows = (sourceRows ?? []) as SourceRow[];

    // 2. Read existing hashes so we only re-embed new or modified rows
    const { data: existingRows, error: existingErr } = await adminClient
      .from("knowledge_embeddings")
      .select("id, doc_type, source_id, content_hash");

    if (existingErr) {
      throw new Error(`Failed to query knowledge_embeddings: ${existingErr.message}`);
    }

    const existingMap = new Map<string, { id: string; content_hash: string }>();
    for (const row of existingRows ?? []) {
      existingMap.set(`${row.doc_type}:${row.source_id}`, {
        id: row.id,
        content_hash: row.content_hash,
      });
    }

    const activeKeys = new Set<string>();
    const toEmbed: Array<{ row: SourceRow; contentHash: string }> = [];
    let skipped = 0;

    for (const row of rows) {
      const key = `${row.doc_type}:${row.source_id}`;
      activeKeys.add(key);

      const contentHash = await sha256Hex(row.content);
      const existing = existingMap.get(key);

      if (existing && existing.content_hash === contentHash) {
        skipped++;
        continue;
      }

      toEmbed.push({ row, contentHash });
    }

    // 3. Batch embed & upsert in chunks of 40, capped at 80 per run
    //    so Gemini Free Tier (100 embed requests/min) is never exceeded.
    const BATCH_SIZE = 40;
    const MAX_PER_RUN = 80;
    const runSlice = toEmbed.slice(0, MAX_PER_RUN);
    const remaining = Math.max(0, toEmbed.length - runSlice.length);
    let synced = 0;

    for (let i = 0; i < runSlice.length; i += BATCH_SIZE) {
      const chunk = runSlice.slice(i, i + BATCH_SIZE);
      const vectors = await batchGenerateGeminiEmbeddings(
        geminiApiKey,
        chunk.map((item) => item.row.content),
      );

      const upsertPayload = chunk.map((item, idx) => ({
        doc_type: item.row.doc_type,
        source_id: item.row.source_id,
        content: item.row.content,
        content_hash: item.contentHash,
        metadata: item.row.metadata ?? {},
        embedding: vectors[idx],
        updated_at: new Date().toISOString(),
      }));

      const { error: upsertErr } = await adminClient
        .from("knowledge_embeddings")
        .upsert(upsertPayload, { onConflict: "doc_type,source_id" });

      if (upsertErr) {
        throw new Error(`Batch upsert failed: ${upsertErr.message}`);
      }
      synced += chunk.length;
    }

    // 4. Remove stale embeddings for unpublished/deleted records
    const staleIds: string[] = [];
    for (const [key, val] of existingMap.entries()) {
      if (!activeKeys.has(key)) {
        staleIds.push(val.id);
      }
    }

    let deleted = 0;
    if (staleIds.length > 0) {
      const { error: delErr } = await adminClient
        .from("knowledge_embeddings")
        .delete()
        .in("id", staleIds);

      if (delErr) {
        throw new Error(`Failed to delete stale embeddings: ${delErr.message}`);
      }
      deleted = staleIds.length;
    }

    return new Response(
      JSON.stringify({
        success: true,
        total_published: rows.length,
        synced,
        skipped,
        deleted,
        remaining,
      }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } },
    );
  } catch (err) {
    const message = err instanceof Error ? err.message : String(err);
    console.error("[sync-rag-embeddings]", message);
    return new Response(
      JSON.stringify({ error: message }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } },
    );
  }
});
