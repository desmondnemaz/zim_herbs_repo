-- ============================================================================
-- Migration: Strict Approved-Supplier-Only Rules on Marketplace
-- Purpose:
--   1. EVERY product in `public.products` MUST belong to a registered & approved
--      supplier (`supplier_id IS NOT NULL` and `supplier_profiles.verification_status = 'verified'`).
--   2. Admins/Moderators can create/update/publish products ONLY for verified suppliers.
--   3. Verified suppliers can submit/edit ONLY their own products as 'draft'/'submitted'
--      (only Admins/Moderators can set 'validated' or 'published').
-- ============================================================================

DROP POLICY IF EXISTS "Staff and verified suppliers can insert products" ON public.products;
CREATE POLICY "Staff and verified suppliers can insert products"
  ON public.products FOR INSERT
  TO authenticated
  WITH CHECK (
    supplier_id IS NOT NULL
    AND EXISTS (
      SELECT 1 FROM public.supplier_profiles sp
      WHERE sp.id = products.supplier_id
        AND sp.verification_status = 'verified'
    )
    AND (
      EXISTS (
        SELECT 1 FROM public.user_profiles up
        WHERE up.id = auth.uid()
          AND (up.is_admin = true OR up.is_moderator = true)
      )
      OR (
        supplier_id = auth.uid()
        AND validation_status IN ('draft', 'submitted')
        AND EXISTS (
          SELECT 1 FROM public.user_profiles up
          WHERE up.id = auth.uid()
            AND up.is_supplier = true
        )
      )
    )
  );

DROP POLICY IF EXISTS "Staff and owning suppliers can update products" ON public.products;
CREATE POLICY "Staff and owning suppliers can update products"
  ON public.products FOR UPDATE
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid() AND (up.is_admin = true OR up.is_moderator = true)
    )
    OR (
      (created_by = auth.uid() OR supplier_id = auth.uid())
      AND EXISTS (
        SELECT 1 FROM public.user_profiles up
        JOIN public.supplier_profiles sp ON sp.id = up.id
        WHERE up.id = auth.uid()
          AND up.is_supplier = true
          AND sp.verification_status = 'verified'
      )
    )
  )
  WITH CHECK (
    supplier_id IS NOT NULL
    AND EXISTS (
      SELECT 1 FROM public.supplier_profiles sp
      WHERE sp.id = products.supplier_id
        AND sp.verification_status = 'verified'
    )
    AND (
      EXISTS (
        SELECT 1 FROM public.user_profiles up
        WHERE up.id = auth.uid() AND (up.is_admin = true OR up.is_moderator = true)
      )
      OR (
        validation_status IN ('draft', 'submitted')
        AND (created_by = auth.uid() OR supplier_id = auth.uid())
      )
    )
  );
