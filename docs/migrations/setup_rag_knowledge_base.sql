-- ============================================================================
-- Migration: Relational RAG Knowledge Base (pgvector + Hybrid Search)
-- Target Provider: Google Gemini (gemini-embedding-001 @ 768 dimensions)
-- Governance: Strictly indexes ONLY `validation_status = 'published'` records.
-- ============================================================================

-- 1. Enable pgvector extension
CREATE EXTENSION IF NOT EXISTS vector;

-- 2. Create Unified Relational RAG Source View
--    Combines:
--      (A) `remedy_case`: remedies + ailments + remedy_herbs + herbs
--      (B) `herb_profile`: published herbs + herb_other_uses
CREATE OR REPLACE VIEW public.rag_knowledge_source_v AS
-- ── (A) Complete Clinical/Ethnobotanical Remedy Use Cases ──
SELECT
  'remedy_case'::text AS doc_type,
  r.id AS source_id,
  trim(
    concat_ws(
      E'\n',
      'Type: Herbal Remedy Use Case',
      'Remedy Name: ' || COALESCE(r.name, 'Unnamed Remedy'),
      CASE WHEN a.name IS NOT NULL THEN
        'Treats Ailment: ' || a.name ||
        CASE WHEN a.ailment_category IS NOT NULL THEN ' (Category: ' || a.ailment_category || ')' ELSE '' END
      END,
      CASE WHEN a.description IS NOT NULL AND a.description <> '' THEN
        'Ailment Description: ' || a.description
      END,
      CASE WHEN a.symptoms IS NOT NULL AND array_length(a.symptoms, 1) > 0 THEN
        'Symptoms: ' || array_to_string(a.symptoms, ', ')
      END,
      CASE WHEN herb_agg.herb_lines IS NOT NULL AND herb_agg.herb_lines <> '' THEN
        E'Herbs Used:\n' || herb_agg.herb_lines
      END,
      CASE WHEN r.method_of_use IS NOT NULL AND r.method_of_use <> '' THEN
        'Method of Use: ' || r.method_of_use
      END,
      CASE WHEN r.preparation IS NOT NULL AND r.preparation <> '' THEN
        'Preparation: ' || r.preparation
      END,
      CASE WHEN r.dosage_adults IS NOT NULL AND r.dosage_adults <> '' THEN
        'Adult Dosage: ' || r.dosage_adults
      END,
      CASE WHEN r.dosage_infants IS NOT NULL AND r.dosage_infants <> '' THEN
        'Infant/Child Dosage: ' || r.dosage_infants
      END,
      CASE WHEN r.frequency IS NOT NULL AND r.frequency <> '' THEN
        'Frequency: ' || r.frequency
      END,
      CASE WHEN r.duration IS NOT NULL AND r.duration <> '' THEN
        'Duration: ' || r.duration
      END,
      CASE WHEN r.notes IS NOT NULL AND r.notes <> '' THEN
        'Additional Notes: ' || r.notes
      END,
      CASE WHEN r.precautions IS NOT NULL AND r.precautions <> '' THEN
        'Remedy Precautions: ' || r.precautions
      END,
      CASE WHEN r.side_effects IS NOT NULL AND r.side_effects <> '' THEN
        'Possible Side Effects: ' || r.side_effects
      END,
      CASE WHEN a.precautions IS NOT NULL AND array_length(a.precautions, 1) > 0 THEN
        'Ailment Precautions: ' || array_to_string(a.precautions, '; ')
      END,
      CASE WHEN herb_agg.herb_cautions IS NOT NULL AND herb_agg.herb_cautions <> '' THEN
        'Herb Safety Cautions: ' || herb_agg.herb_cautions
      END,
      CASE WHEN r.disclaimer IS NOT NULL AND r.disclaimer <> '' THEN
        'Disclaimer: ' || r.disclaimer
      END
    )
  ) AS content,
  jsonb_build_object(
    'title', COALESCE(r.name, 'Unnamed Remedy'),
    'subtitle', COALESCE(a.name, 'Traditional Remedy'),
    'remedy_id', r.id,
    'ailment_id', a.id,
    'ailment_name', a.name,
    'ailment_category', a.ailment_category,
    'herb_ids', COALESCE(herb_agg.herb_ids, '[]'::jsonb),
    'herb_names', COALESCE(herb_agg.herb_names, '[]'::jsonb)
  ) AS metadata
FROM public.remedies r
LEFT JOIN public.ailments a ON a.id = r.ailment_id
LEFT JOIN LATERAL (
  SELECT
    string_agg(
      '- ' || h.name_en
        || COALESCE(' / Shona: ' || NULLIF(h.name_sn, ''), '')
        || COALESCE(' / Ndebele: ' || NULLIF(h.name_nd, ''), '')
        || COALESCE(' [' || NULLIF(h.scientific_name, '') || ']', '')
        || CASE WHEN rh.is_main THEN ' (Main Herb)' ELSE '' END
        || CASE
             WHEN rh.quantity IS NOT NULL AND rh.quantity <> ''
             THEN ' — Qty: ' || rh.quantity || COALESCE(' ' || NULLIF(rh.unit, ''), '')
             ELSE ''
           END
        || CASE
             WHEN rh.preparation IS NOT NULL AND rh.preparation <> ''
             THEN ' (Herb prep: ' || rh.preparation || ')'
             ELSE ''
           END,
      E'\n'
      ORDER BY rh.is_main DESC, h.name_en ASC
    ) AS herb_lines,
    string_agg(
      DISTINCT h.name_en || ': ' || h.caution,
      '; '
    ) FILTER (WHERE h.caution IS NOT NULL AND h.caution <> '') AS herb_cautions,
    jsonb_agg(DISTINCT h.id) FILTER (WHERE h.id IS NOT NULL) AS herb_ids,
    jsonb_agg(DISTINCT h.name_en) FILTER (WHERE h.name_en IS NOT NULL) AS herb_names
  FROM public.remedy_herbs rh
  JOIN public.herbs h ON h.id = rh.herb_id
  WHERE rh.remedy_id = r.id
    AND h.validation_status = 'published'
) herb_agg ON true
WHERE r.validation_status = 'published'

UNION ALL

-- ── (B) Standalone Published Botanical Herb Profiles ──
SELECT
  'herb_profile'::text AS doc_type,
  h.id AS source_id,
  trim(
    concat_ws(
      E'\n',
      'Type: Botanical Herb Profile',
      'English Name: ' || h.name_en,
      CASE WHEN h.name_sn IS NOT NULL AND h.name_sn <> '' THEN 'Shona Name: ' || h.name_sn END,
      CASE WHEN h.name_nd IS NOT NULL AND h.name_nd <> '' THEN 'Ndebele Name: ' || h.name_nd END,
      CASE WHEN h.scientific_name IS NOT NULL AND h.scientific_name <> '' THEN 'Scientific Name: ' || h.scientific_name END,
      CASE WHEN h.family IS NOT NULL AND h.family <> '' THEN 'Plant Family: ' || h.family END,
      CASE WHEN h.growth_habit IS NOT NULL AND h.growth_habit <> '' THEN 'Growth Habit: ' || h.growth_habit END,
      CASE WHEN h.exotic_status IS NOT NULL AND h.exotic_status <> '' THEN 'Origin Status: ' || h.exotic_status END,
      CASE WHEN h.parts_used IS NOT NULL AND array_length(h.parts_used, 1) > 0 THEN
        'Parts Used: ' || array_to_string(h.parts_used, ', ')
      END,
      CASE WHEN h.places_found IS NOT NULL AND h.places_found <> '' THEN 'Places Found: ' || h.places_found END,
      CASE WHEN h.description IS NOT NULL AND h.description <> '' THEN 'Description: ' || h.description END,
      CASE WHEN h.caution IS NOT NULL AND h.caution <> '' THEN 'Safety Caution: ' || h.caution END,
      CASE WHEN h.other_uses_notes IS NOT NULL AND h.other_uses_notes <> '' THEN 'Other Uses Notes: ' || h.other_uses_notes END,
      CASE WHEN uses_agg.other_uses_text IS NOT NULL AND uses_agg.other_uses_text <> '' THEN
        'Non-Medicinal Uses: ' || uses_agg.other_uses_text
      END,
      CASE WHEN h.source IS NOT NULL AND h.source <> '' THEN 'Reference Source: ' || h.source END
    )
  ) AS content,
  jsonb_build_object(
    'title', h.name_en,
    'subtitle', COALESCE(NULLIF(h.scientific_name, ''), NULLIF(h.name_sn, ''), 'Indigenous Herb'),
    'herb_id', h.id,
    'name_sn', h.name_sn,
    'name_nd', h.name_nd,
    'scientific_name', h.scientific_name
  ) AS metadata
FROM public.herbs h
LEFT JOIN LATERAL (
  SELECT string_agg(
    u.category || COALESCE(' (' || NULLIF(u.title, '') || ')', '') || ': ' || u.description,
    '; '
  ) AS other_uses_text
  FROM public.herb_other_uses u
  WHERE u.herb_id = h.id
) uses_agg ON true
WHERE h.validation_status = 'published';

-- 3. Create Vector Embeddings Table with Full-Text Search (simple config preserves Shona/Ndebele terms)
CREATE TABLE IF NOT EXISTS public.knowledge_embeddings (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  doc_type TEXT NOT NULL CHECK (doc_type IN ('remedy_case', 'herb_profile')),
  source_id UUID NOT NULL,
  content TEXT NOT NULL,
  content_hash TEXT NOT NULL,
  metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
  embedding vector(768) NOT NULL,
  fts tsvector GENERATED ALWAYS AS (to_tsvector('simple', content)) STORED,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
  CONSTRAINT uq_knowledge_embeddings_source UNIQUE (doc_type, source_id)
);

-- 4. Indexes for Fast Hybrid Retrieval (HNSW Cosine + GIN Full-Text)
CREATE INDEX IF NOT EXISTS idx_knowledge_embeddings_hnsw
  ON public.knowledge_embeddings
  USING hnsw (embedding vector_cosine_ops);

CREATE INDEX IF NOT EXISTS idx_knowledge_embeddings_fts
  ON public.knowledge_embeddings
  USING gin (fts);

CREATE INDEX IF NOT EXISTS idx_knowledge_embeddings_doc_type
  ON public.knowledge_embeddings (doc_type);

-- 5. Row-Level Security (RLS)
ALTER TABLE public.knowledge_embeddings ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Public can read published knowledge embeddings" ON public.knowledge_embeddings;
CREATE POLICY "Public can read published knowledge embeddings"
  ON public.knowledge_embeddings
  FOR SELECT
  USING (true);

-- Note: INSERT / UPDATE / DELETE are only permitted via service_role (Edge Functions).

-- 6. Hybrid Search RPC using Reciprocal Rank Fusion (Vector + Exact Vernacular Keyword Match)
CREATE OR REPLACE FUNCTION public.match_knowledge_hybrid(
  query_text TEXT,
  query_embedding vector(768),
  match_count INT DEFAULT 5,
  full_text_weight FLOAT DEFAULT 1.0,
  semantic_weight FLOAT DEFAULT 1.2,
  rrf_k INT DEFAULT 50
)
RETURNS TABLE (
  id UUID,
  doc_type TEXT,
  source_id UUID,
  content TEXT,
  metadata JSONB,
  similarity FLOAT,
  rrf_score FLOAT
)
LANGUAGE sql
STABLE
AS $$
WITH full_text AS (
  SELECT
    ke.id,
    row_number() OVER (
      ORDER BY ts_rank_cd(ke.fts, websearch_to_tsquery('simple', query_text)) DESC
    ) AS rank_ix
  FROM public.knowledge_embeddings ke
  WHERE ke.fts @@ websearch_to_tsquery('simple', query_text)
  ORDER BY rank_ix
  LIMIT LEAST(match_count, 20) * 2
),
semantic AS (
  SELECT
    ke.id,
    1.0 - (ke.embedding <=> query_embedding) AS cosine_sim,
    row_number() OVER (ORDER BY ke.embedding <=> query_embedding) AS rank_ix
  FROM public.knowledge_embeddings ke
  ORDER BY ke.embedding <=> query_embedding
  LIMIT LEAST(match_count, 20) * 2
)
SELECT
  ke.id,
  ke.doc_type,
  ke.source_id,
  ke.content,
  ke.metadata,
  COALESCE(semantic.cosine_sim, 1.0 - (ke.embedding <=> query_embedding))::FLOAT AS similarity,
  (
    COALESCE(1.0 / (rrf_k + full_text.rank_ix), 0.0) * full_text_weight +
    COALESCE(1.0 / (rrf_k + semantic.rank_ix), 0.0) * semantic_weight
  )::FLOAT AS rrf_score
FROM full_text
FULL OUTER JOIN semantic ON full_text.id = semantic.id
JOIN public.knowledge_embeddings ke ON COALESCE(full_text.id, semantic.id) = ke.id
ORDER BY rrf_score DESC
LIMIT LEAST(match_count, 20);
$$;
