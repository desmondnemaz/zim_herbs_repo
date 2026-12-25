# Zim Herbs RAG Chatbot — Supabase Setup & Deployment Guide

Follow these 4 steps to activate the Gemini-powered Relational RAG Chatbot on your Supabase project.

## Step 1: Run the SQL Migration
1. Open your **Supabase Dashboard -> SQL Editor**.
2. Paste and execute [`docs/migrations/setup_rag_knowledge_base.sql`](file:///d:/software_projects/flutterApps/zim_herbs_repo/docs/migrations/setup_rag_knowledge_base.sql).
3. Verify the joined view works:
   ```sql
   SELECT doc_type, metadata->>'title' AS title, left(content, 120) AS preview
   FROM public.rag_knowledge_source_v
   LIMIT 5;
   ```

## Step 2: Set Your Gemini API Key Secret
Get a free or paid API key from [Google AI Studio](https://aistudio.google.com/apikey), then set it as a Supabase Edge Function secret:

```bash
supabase secrets set GEMINI_API_KEY=your_gemini_api_key_here
```

## Step 3: Deploy the Two Edge Functions
```bash
supabase functions deploy sync-rag-embeddings
supabase functions deploy herb-rag-chat --no-verify-jwt
```
*(Note: `--no-verify-jwt` on `herb-rag-chat` lets both guest/public visitors and signed-in users ask the chatbot questions, while `sync-rag-embeddings` keeps JWT verification enabled so only signed-in Admins/Moderators can trigger indexing.)*

## Step 4: Index Your Published Knowledge Base
1. Sign in to the **Admin Console** in Zim Herbs.
2. In **Quick Actions**, click **Sync AI Knowledge**.
3. Wait a few seconds for the summary toast (e.g., *"AI Knowledge synced: 48 indexed, 0 skipped, 0 removed"*).
4. Open **AI Chatbot** from the public Dashboard or Sidebar and start asking questions in English, Shona, or Ndebele!
