-- Migration: Add supporting document upload support for Practitioner and Supplier accreditations
-- Run this in your Supabase SQL Editor before testing file uploads.

-- 1. Add document_url columns to herbalist_profiles and supplier_profiles
ALTER TABLE public.herbalist_profiles
  ADD COLUMN IF NOT EXISTS document_url TEXT;

ALTER TABLE public.supplier_profiles
  ADD COLUMN IF NOT EXISTS document_url TEXT;

-- 2. Create private storage bucket for accreditation documents (10 MB limit, PDF/images)
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'accreditation-docs',
  'accreditation-docs',
  false,
  10485760,
  ARRAY['application/pdf', 'image/jpeg', 'image/png', 'image/webp']
)
ON CONFLICT (id) DO NOTHING;

-- 3. Storage RLS policies:
-- Applicants can upload/update their own files under <folder>/<user_id>/...
DROP POLICY IF EXISTS "Applicants can upload own accreditation docs" ON storage.objects;
CREATE POLICY "Applicants can upload own accreditation docs"
ON storage.objects
FOR INSERT
TO authenticated
WITH CHECK (
  bucket_id = 'accreditation-docs'
  AND (storage.foldername(name))[2] = auth.uid()::text
);

DROP POLICY IF EXISTS "Applicants can update own accreditation docs" ON storage.objects;
CREATE POLICY "Applicants can update own accreditation docs"
ON storage.objects
FOR UPDATE
TO authenticated
USING (
  bucket_id = 'accreditation-docs'
  AND (storage.foldername(name))[2] = auth.uid()::text
);

-- Applicants can view their own docs; admins/moderators can view all accreditation docs
DROP POLICY IF EXISTS "Applicants and staff can view accreditation docs" ON storage.objects;
CREATE POLICY "Applicants and staff can view accreditation docs"
ON storage.objects
FOR SELECT
TO authenticated
USING (
  bucket_id = 'accreditation-docs'
  AND (
    (storage.foldername(name))[2] = auth.uid()::text
    OR EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid()
        AND (up.is_admin = true OR up.is_moderator = true)
    )
  )
);
