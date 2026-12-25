-- ============================================================================
-- Migration: Multi-Herb & Multi-Remedy Links for Marketplace Products
-- Purpose:
--   1. Create junction tables `product_herbs` and `product_remedies` so every
--      marketplace product can link to 1+ herbs and/or 1+ remedies.
--   2. Enable RLS matching `public.products` permissions.
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.product_herbs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  product_id UUID NOT NULL REFERENCES public.products(id) ON DELETE CASCADE,
  herb_id UUID NOT NULL REFERENCES public.herbs(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
  CONSTRAINT uq_product_herbs UNIQUE (product_id, herb_id)
);

CREATE INDEX IF NOT EXISTS idx_product_herbs_product_id ON public.product_herbs(product_id);
CREATE INDEX IF NOT EXISTS idx_product_herbs_herb_id ON public.product_herbs(herb_id);

CREATE TABLE IF NOT EXISTS public.product_remedies (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  product_id UUID NOT NULL REFERENCES public.products(id) ON DELETE CASCADE,
  remedy_id UUID NOT NULL REFERENCES public.remedies(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
  CONSTRAINT uq_product_remedies UNIQUE (product_id, remedy_id)
);

CREATE INDEX IF NOT EXISTS idx_product_remedies_product_id ON public.product_remedies(product_id);
CREATE INDEX IF NOT EXISTS idx_product_remedies_remedy_id ON public.product_remedies(remedy_id);

-- RLS Policies
ALTER TABLE public.product_herbs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.product_remedies ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Public can view product herbs" ON public.product_herbs;
CREATE POLICY "Public can view product herbs"
  ON public.product_herbs FOR SELECT
  USING (true);

DROP POLICY IF EXISTS "Staff and owning suppliers can manage product herbs" ON public.product_herbs;
CREATE POLICY "Staff and owning suppliers can manage product herbs"
  ON public.product_herbs FOR ALL
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid() AND (up.is_admin = true OR up.is_moderator = true)
    )
    OR EXISTS (
      SELECT 1 FROM public.products p
      WHERE p.id = product_herbs.product_id
        AND (p.supplier_id = auth.uid() OR p.created_by = auth.uid())
    )
  )
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid() AND (up.is_admin = true OR up.is_moderator = true)
    )
    OR EXISTS (
      SELECT 1 FROM public.products p
      WHERE p.id = product_herbs.product_id
        AND (p.supplier_id = auth.uid() OR p.created_by = auth.uid())
    )
  );

DROP POLICY IF EXISTS "Public can view product remedies" ON public.product_remedies;
CREATE POLICY "Public can view product remedies"
  ON public.product_remedies FOR SELECT
  USING (true);

DROP POLICY IF EXISTS "Staff and owning suppliers can manage product remedies" ON public.product_remedies;
CREATE POLICY "Staff and owning suppliers can manage product remedies"
  ON public.product_remedies FOR ALL
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid() AND (up.is_admin = true OR up.is_moderator = true)
    )
    OR EXISTS (
      SELECT 1 FROM public.products p
      WHERE p.id = product_remedies.product_id
        AND (p.supplier_id = auth.uid() OR p.created_by = auth.uid())
    )
  )
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid() AND (up.is_admin = true OR up.is_moderator = true)
    )
    OR EXISTS (
      SELECT 1 FROM public.products p
      WHERE p.id = product_remedies.product_id
        AND (p.supplier_id = auth.uid() OR p.created_by = auth.uid())
    )
  );
