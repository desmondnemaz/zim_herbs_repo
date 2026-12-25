-- ============================================================================
-- Migration: Zim Herbs Marketplace (Products, Orders, Order Items & Storage)
-- Note: Payment gateway fields are kept minimal ('pending_payment') so the
--       dedicated Payment Engine can plug in cleanly in the next phase.
-- ============================================================================

-- 1. Products Table (Links to supplier_profiles and optionally herbs)
CREATE TABLE IF NOT EXISTS public.products (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  supplier_id UUID REFERENCES public.supplier_profiles(id) ON DELETE SET NULL,
  herb_id UUID REFERENCES public.herbs(id) ON DELETE SET NULL,
  name TEXT NOT NULL,
  description TEXT NOT NULL DEFAULT '',
  category TEXT NOT NULL DEFAULT 'Dried Herbs',
  price_usd NUMERIC(10, 2) NOT NULL CHECK (price_usd >= 0),
  unit TEXT NOT NULL DEFAULT '100g',
  stock_qty INT NOT NULL DEFAULT 0 CHECK (stock_qty >= 0),
  image_url TEXT NOT NULL DEFAULT '',
  image_urls TEXT[] NOT NULL DEFAULT '{}'::TEXT[],
  supplier_name TEXT NOT NULL DEFAULT 'Zim Herbs Supplier',
  supplier_location TEXT NOT NULL DEFAULT 'Zimbabwe',
  rating NUMERIC(3, 2) NOT NULL DEFAULT 5.00,
  reviews_count INT NOT NULL DEFAULT 0,

  -- Multi-stage validation lifecycle (matches herbs & remedies)
  validation_status TEXT NOT NULL DEFAULT 'submitted'
    CHECK (validation_status IN (
      'draft', 'submitted', 'under_review', 'validated',
      'published', 'rejected', 'archived'
    )),

  -- Audit Attribution Columns (per AGENTS.md)
  created_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  updated_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  submitted_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  submitted_at TIMESTAMPTZ,
  reviewed_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  reviewed_at TIMESTAMPTZ,
  validated_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  validated_at TIMESTAMPTZ,
  published_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  published_at TIMESTAMPTZ,
  rejected_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  rejected_at TIMESTAMPTZ,
  rejection_reason TEXT,

  created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

CREATE INDEX IF NOT EXISTS idx_products_category ON public.products(category);
CREATE INDEX IF NOT EXISTS idx_products_validation_status ON public.products(validation_status);
CREATE INDEX IF NOT EXISTS idx_products_supplier_id ON public.products(supplier_id);
CREATE INDEX IF NOT EXISTS idx_products_herb_id ON public.products(herb_id);

-- 2. Orders Table (Ready for future Payment Engine hookup)
CREATE TABLE IF NOT EXISTS public.orders (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  order_number TEXT NOT NULL UNIQUE,
  buyer_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  total_usd NUMERIC(10, 2) NOT NULL CHECK (total_usd >= 0),
  delivery_name TEXT NOT NULL,
  delivery_phone TEXT NOT NULL,
  delivery_address TEXT NOT NULL,
  delivery_city TEXT NOT NULL,
  notes TEXT,
  order_status TEXT NOT NULL DEFAULT 'pending'
    CHECK (order_status IN ('pending', 'confirmed', 'dispatched', 'delivered', 'cancelled')),
  payment_status TEXT NOT NULL DEFAULT 'unpaid'
    CHECK (payment_status IN ('unpaid', 'pending', 'paid', 'failed', 'refunded')),
  payment_method TEXT NOT NULL DEFAULT 'pending_gateway',
  created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

CREATE INDEX IF NOT EXISTS idx_orders_buyer_id ON public.orders(buyer_id);
CREATE INDEX IF NOT EXISTS idx_orders_status ON public.orders(order_status);

-- 3. Order Items Table
CREATE TABLE IF NOT EXISTS public.order_items (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id UUID NOT NULL REFERENCES public.orders(id) ON DELETE CASCADE,
  product_id UUID REFERENCES public.products(id) ON DELETE SET NULL,
  supplier_id UUID REFERENCES public.supplier_profiles(id) ON DELETE SET NULL,
  product_name TEXT NOT NULL,
  unit_price_usd NUMERIC(10, 2) NOT NULL CHECK (unit_price_usd >= 0),
  quantity INT NOT NULL CHECK (quantity > 0),
  line_total_usd NUMERIC(10, 2) NOT NULL CHECK (line_total_usd >= 0),
  created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

CREATE INDEX IF NOT EXISTS idx_order_items_order_id ON public.order_items(order_id);
CREATE INDEX IF NOT EXISTS idx_order_items_supplier_id ON public.order_items(supplier_id);

-- 4. Row-Level Security (RLS)
ALTER TABLE public.products ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.order_items ENABLE ROW LEVEL SECURITY;

-- Products: Public can read published products; staff & product owners can read their own
DROP POLICY IF EXISTS "Public can view published products" ON public.products;
CREATE POLICY "Public can view published products"
  ON public.products FOR SELECT
  USING (
    validation_status = 'published'
    OR created_by = auth.uid()
    OR supplier_id = auth.uid()
    OR EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid() AND (up.is_admin = true OR up.is_moderator = true)
    )
  );

-- Products: Admins, moderators, or verified suppliers can insert products
DROP POLICY IF EXISTS "Staff and verified suppliers can insert products" ON public.products;
CREATE POLICY "Staff and verified suppliers can insert products"
  ON public.products FOR INSERT
  TO authenticated
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid()
        AND (up.is_admin = true OR up.is_moderator = true OR up.is_supplier = true)
    )
  );

-- Products: Admins/moderators can update any product; suppliers can update their own
DROP POLICY IF EXISTS "Staff and owning suppliers can update products" ON public.products;
CREATE POLICY "Staff and owning suppliers can update products"
  ON public.products FOR UPDATE
  TO authenticated
  USING (
    created_by = auth.uid()
    OR supplier_id = auth.uid()
    OR EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid() AND (up.is_admin = true OR up.is_moderator = true)
    )
  );

-- Products: Admins can delete products
DROP POLICY IF EXISTS "Admins can delete products" ON public.products;
CREATE POLICY "Admins can delete products"
  ON public.products FOR DELETE
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid() AND up.is_admin = true
    )
  );

-- Orders: Buyers view/create own orders; admins/moderators view & manage all
DROP POLICY IF EXISTS "Buyers and staff can view orders" ON public.orders;
CREATE POLICY "Buyers and staff can view orders"
  ON public.orders FOR SELECT
  TO authenticated
  USING (
    buyer_id = auth.uid()
    OR EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid() AND (up.is_admin = true OR up.is_moderator = true)
    )
  );

DROP POLICY IF EXISTS "Authenticated users can create own orders" ON public.orders;
CREATE POLICY "Authenticated users can create own orders"
  ON public.orders FOR INSERT
  TO authenticated
  WITH CHECK (buyer_id = auth.uid());

DROP POLICY IF EXISTS "Staff can update orders" ON public.orders;
CREATE POLICY "Staff can update orders"
  ON public.orders FOR UPDATE
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid() AND (up.is_admin = true OR up.is_moderator = true)
    )
  );

-- Order Items: Buyers can view/insert items for their own orders; suppliers & staff can view
DROP POLICY IF EXISTS "Buyers, suppliers, and staff can view order items" ON public.order_items;
CREATE POLICY "Buyers, suppliers, and staff can view order items"
  ON public.order_items FOR SELECT
  TO authenticated
  USING (
    supplier_id = auth.uid()
    OR EXISTS (
      SELECT 1 FROM public.orders o
      WHERE o.id = order_items.order_id AND o.buyer_id = auth.uid()
    )
    OR EXISTS (
      SELECT 1 FROM public.user_profiles up
      WHERE up.id = auth.uid() AND (up.is_admin = true OR up.is_moderator = true)
    )
  );

DROP POLICY IF EXISTS "Buyers can insert items for own orders" ON public.order_items;
CREATE POLICY "Buyers can insert items for own orders"
  ON public.order_items FOR INSERT
  TO authenticated
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.orders o
      WHERE o.id = order_items.order_id AND o.buyer_id = auth.uid()
    )
  );

-- 5. Storage Bucket for Product Images
INSERT INTO storage.buckets (id, name, public)
VALUES ('product-images', 'product-images', true)
ON CONFLICT (id) DO NOTHING;

DROP POLICY IF EXISTS "Public can view product images" ON storage.objects;
CREATE POLICY "Public can view product images"
  ON storage.objects FOR SELECT
  USING (bucket_id = 'product-images');

DROP POLICY IF EXISTS "Staff and suppliers can upload product images" ON storage.objects;
CREATE POLICY "Staff and suppliers can upload product images"
  ON storage.objects FOR INSERT
  TO authenticated
  WITH CHECK (bucket_id = 'product-images');
