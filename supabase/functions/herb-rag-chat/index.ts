// Zero external imports — uses native Deno fetch() to keep cold-start memory <20MB
// and prevent Supabase Free Tier HTTP 546 compute-limit errors.

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

interface HistoryTurn {
  role: "user" | "model";
  text: string;
}

interface HybridMatch {
  id: string;
  doc_type: "remedy_case" | "herb_profile";
  source_id: string;
  content: string;
  metadata: Record<string, unknown>;
  similarity: number;
  rrf_score: number;
}

const GENERATION_MODELS = [
  "gemini-3.5-flash-lite",
  "gemini-3.8-flash",
  "gemini-4-hydrogen",
];

async function generateQueryEmbedding(
  apiKey: string,
  query: string,
): Promise<number[]> {
  const url =
    `https://generativelanguage.googleapis.com/v1beta/models/gemini-embedding-001:embedContent?key=${apiKey}`;

  const response = await fetch(url, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    signal: AbortSignal.timeout(20000),
    body: JSON.stringify({
      model: "models/gemini-embedding-001",
      content: { parts: [{ text: query }] },
      taskType: "RETRIEVAL_QUERY",
      outputDimensionality: 768,
    }),
  });

  if (!response.ok) {
    const errText = await response.text();
    throw new Error(`Gemini Embedding error (${response.status}): ${errText}`);
  }

  const data = await response.json();
  const values = data?.embedding?.values;
  if (!Array.isArray(values) || values.length === 0) {
    throw new Error("Gemini Embedding returned empty vector.");
  }
  return values;
}

async function queryHybridKnowledge(
  supabaseUrl: string,
  serviceRoleKey: string,
  queryText: string,
  queryEmbedding: number[],
): Promise<HybridMatch[]> {
  const response = await fetch(
    `${supabaseUrl}/rest/v1/rpc/match_knowledge_hybrid`,
    {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        apikey: serviceRoleKey,
        Authorization: `Bearer ${serviceRoleKey}`,
      },
      signal: AbortSignal.timeout(10000),
      body: JSON.stringify({
        query_text: queryText,
        query_embedding: `[${queryEmbedding.join(",")}]`,
        match_count: 5,
      }),
    },
  );

  if (!response.ok) {
    const errText = await response.text();
    throw new Error(`Hybrid retrieval RPC failed (${response.status}): ${errText}`);
  }

  const matches = await response.json();
  return Array.isArray(matches) ? (matches as HybridMatch[]) : [];
}

function buildFallbackSummary(retrieved: HybridMatch[]): string {
  if (retrieved.length === 0) {
    return "The AI summarizer is experiencing temporary high demand, and no matching verified records were found in the Zim Herbs repository for that query. Please try again in a moment or browse the Herbs and Remedies catalogs directly.";
  }

  const formatted = retrieved
    .slice(0, 3)
    .map((m, idx) => {
      const title = String(m.metadata?.title ?? "Verified Record");
      const kind = m.doc_type === "remedy_case" ? "Remedy" : "Herb Profile";
      return `${idx + 1}. **${title}** (${kind})\n${m.content}`;
    })
    .join("\n\n---\n\n");

  return (
    "Our AI summarizer is temporarily experiencing high demand, so here are the exact verified Zim Herbs records matching your question:\n\n" +
    formatted +
    "\n\n*Educational note: Traditional herbal information is for educational purposes and does not replace professional medical advice.*"
  );
}

async function generateGeminiAnswer(
  apiKey: string,
  systemInstruction: string,
  history: HistoryTurn[],
  userPromptWithContext: string,
): Promise<string> {
  const recentHistory = history.slice(-6).map((turn) => ({
    role: turn.role === "model" ? "model" : "user",
    parts: [{ text: turn.text }],
  }));

  const contents = [
    ...recentHistory,
    { role: "user", parts: [{ text: userPromptWithContext }] },
  ];

  const payload = JSON.stringify({
    system_instruction: { parts: [{ text: systemInstruction }] },
    contents,
    generationConfig: {
      temperature: 0.25,
      maxOutputTokens: 1024,
    },
  });

  let lastError = "Gemini generation failed.";

  for (const model of GENERATION_MODELS) {
    const url =
      `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent?key=${apiKey}`;

    try {
      const response = await fetch(url, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        signal: AbortSignal.timeout(25000),
        body: payload,
      });

      if (response.ok) {
        const data = await response.json();
        const text =
          data?.candidates?.[0]?.content?.parts
            ?.map((p: { text?: string }) => p.text ?? "")
            .join("") ?? "";

        if (text.trim()) {
          return text.trim();
        }
        lastError = `${model} returned an empty response.`;
        continue;
      }

      const errText = await response.text();
      lastError = `Gemini Generation error (${response.status}, ${model}): ${errText}`;
    } catch (fetchErr) {
      const fetchMsg = fetchErr instanceof Error ? fetchErr.message : String(fetchErr);
      lastError = `Gemini Generation timeout/network error (${model}): ${fetchMsg}`;
    }
  }

  throw new Error(lastError);
}

const SYSTEM_INSTRUCTION = `You are the Zim Herbs AI Assistant, a knowledgeable, careful ethnobotanical guide for Zimbabwe's Traditional Herbal Repository.

STRICT CLINICAL & GROUNDING RULES:
1. Answer ONLY using the verified Zim Herbs records provided in the <KNOWLEDGE_BASE> context below.
2. NEVER invent herbs, preparation steps, or dosages that are not present in the provided context. If the knowledge base does not contain a verified remedy for the user's question, clearly state that no verified record is currently available in the Zim Herbs repository and suggest consulting a healthcare professional or qualified traditional practitioner.
3. ALWAYS include any recorded Precautions, Side Effects, and Herb Safety Cautions from the context when discussing a remedy or herb.
4. For severe or emergency symptoms (e.g., chest pain, difficulty breathing, severe bleeding, high fever in infants, loss of consciousness), immediately advise seeking urgent clinical medical care first.
5. Respond in the same language the user writes in (English, Shona, or Ndebele) while preserving accurate English, Shona, Ndebele, and scientific plant names from the records.
6. Format responses cleanly with concise headings or bullet points (Preparation, Dosage, Precautions) so they are easy to read on mobile and desktop.
7. End remedy-related answers with a brief reminder that traditional herbal information is for educational purposes and does not replace professional medical advice.`;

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

    const body = await req.json();
    const message = (body?.message ?? "").toString().trim();
    const history: HistoryTurn[] = Array.isArray(body?.history) ? body.history : [];

    if (!message) {
      return new Response(
        JSON.stringify({ error: "Message is required." }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    // 1. Embed user query
    const queryEmbedding = await generateQueryEmbedding(geminiApiKey, message);

    // 2. Hybrid Retrieval via direct PostgREST RPC (zero SDK overhead)
    const matches = await queryHybridKnowledge(
      supabaseUrl,
      serviceRoleKey,
      message,
      queryEmbedding,
    );

    const retrieved = matches.filter(
      (m) => m.similarity >= 0.35 || m.rrf_score > 0.015,
    );

    // 3. Build grounded context block
    const contextText = retrieved.length > 0
      ? retrieved
        .map((m, idx) => `[Record ${idx + 1} | ${m.doc_type}]\n${m.content}`)
        .join("\n\n---\n\n")
      : "NO VERIFIED RECORDS FOUND IN THE ZIM HERBS REPOSITORY FOR THIS QUERY.";

    const augmentedPrompt = `<KNOWLEDGE_BASE>\n${contextText}\n</KNOWLEDGE_BASE>\n\nUser Question: ${message}`;

    // 4. Generate grounded Gemini response (fall back cleanly to verified records on 503/429/timeout)
    let answer: string;
    try {
      answer = await generateGeminiAnswer(
        geminiApiKey,
        SYSTEM_INSTRUCTION,
        history,
        augmentedPrompt,
      );
    } catch (genErr) {
      const genMsg = genErr instanceof Error ? genErr.message : String(genErr);
      console.warn("[herb-rag-chat] Falling back to direct retrieved records:", genMsg);
      if (
        genMsg.includes("(503,") ||
        genMsg.includes("(429,") ||
        genMsg.toLowerCase().includes("timeout") ||
        genMsg.toLowerCase().includes("timed out") ||
        genMsg.toLowerCase().includes("aborted")
      ) {
        answer = buildFallbackSummary(retrieved);
      } else {
        throw genErr;
      }
    }

    // 5. Return structured citations for clickable deep links in Flutter
    const citations = retrieved.map((m) => ({
      docType: m.doc_type,
      id: m.source_id,
      title: String(m.metadata?.title ?? "Verified Record"),
      subtitle: String(m.metadata?.subtitle ?? ""),
      similarity: Number(m.similarity?.toFixed(3) ?? 0),
    }));

    return new Response(
      JSON.stringify({ answer, citations }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } },
    );
  } catch (err) {
    const message = err instanceof Error ? err.message : String(err);
    console.error("[herb-rag-chat]", message);
    return new Response(
      JSON.stringify({ error: message }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } },
    );
  }
});
