import 'dart:math';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zim_herbs_repo/core/utils/enums.dart';
import '../models/cart_item_model.dart';
import '../models/order_model.dart';
import '../models/product_model.dart';

class VerifiedSupplierOption {
  final String id;
  final String supplierName;
  final String location;

  const VerifiedSupplierOption({
    required this.id,
    required this.supplierName,
    required this.location,
  });

  factory VerifiedSupplierOption.fromJson(Map<String, dynamic> json) {
    return VerifiedSupplierOption(
      id: json['id'] as String,
      supplierName:
          (json['supplier_name'] as String?)?.trim().isNotEmpty == true
              ? (json['supplier_name'] as String).trim()
              : 'Verified Supplier',
      location: (json['location'] as String?)?.trim().isNotEmpty == true
          ? (json['location'] as String).trim()
          : 'Zimbabwe',
    );
  }
}

class StoreRepository {
  final SupabaseClient _client;

  StoreRepository({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  static const List<String> defaultCategories = [
    'All',
    'Dried Herbs',
    'Tinctures',
    'Essential Oils',
    'Supplements',
    'Teas & Infusions',
    'Seeds & Seedlings',
  ];

  static const String _productSelect = '''
    *,
    product_herbs(herb_id, herbs(id, name_en)),
    product_remedies(remedy_id, remedies(id, name))
  ''';

  // ===========================================================================
  // PUBLIC STOREFRONT QUERIES (Published Only)
  // ===========================================================================

  Future<List<ProductModel>> getProducts({
    String? category,
    String? searchQuery,
  }) async {
    var query = _client
        .from('products')
        .select(_productSelect)
        .eq('validation_status', RecordValidationStatus.published.dbValue);

    if (category != null && category.isNotEmpty && category != 'All') {
      query = query.eq('category', category);
    }

    if (searchQuery != null && searchQuery.trim().isNotEmpty) {
      final q = searchQuery.trim();
      query = query.or(
        'name.ilike.%$q%,description.ilike.%$q%,supplier_name.ilike.%$q%',
      );
    }

    final response = await query.order('created_at', ascending: false);
    return (response as List<dynamic>)
        .map((json) => ProductModel.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  Future<List<ProductModel>> getLatestProducts({int limit = 5}) async {
    final response = await _client
        .from('products')
        .select(_productSelect)
        .eq('validation_status', RecordValidationStatus.published.dbValue)
        .order('created_at', ascending: false)
        .limit(limit);

    return (response as List<dynamic>)
        .map((json) => ProductModel.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  Future<ProductModel?> getProductById(String id) async {
    final response = await _client
        .from('products')
        .select(_productSelect)
        .eq('id', id)
        .maybeSingle();

    if (response == null) return null;
    return ProductModel.fromJson(response);
  }

  // ===========================================================================
  // ADMIN & SUPPLIER PRODUCT MANAGEMENT
  // ===========================================================================

  Future<List<VerifiedSupplierOption>> getVerifiedSuppliers() async {
    final response = await _client
        .from('supplier_profiles')
        .select('id, supplier_name, location')
        .eq('verification_status', 'verified')
        .order('supplier_name');

    return (response as List<dynamic>)
        .map(
          (json) =>
              VerifiedSupplierOption.fromJson(json as Map<String, dynamic>),
        )
        .toList();
  }

  Future<VerifiedSupplierOption?> getVerifiedSupplierById(String userId) async {
    final response = await _client
        .from('supplier_profiles')
        .select('id, supplier_name, location')
        .eq('id', userId)
        .eq('verification_status', 'verified')
        .maybeSingle();

    if (response == null) return null;
    return VerifiedSupplierOption.fromJson(response);
  }

  Future<List<({String id, String name})>> getRemediesForLinking() async {
    final response = await _client
        .from('remedies')
        .select('id, name')
        .order('name');
    return (response as List<dynamic>)
        .map(
          (row) => (
            id: row['id'].toString(),
            name: (row['name'] as String? ?? 'Unnamed Remedy').trim(),
          ),
        )
        .toList();
  }

  Future<List<ProductModel>> getAllProductsForManagement({
    String? supplierId,
  }) async {
    var query = _client.from('products').select(_productSelect);
    if (supplierId != null && supplierId.isNotEmpty) {
      query = query.eq('supplier_id', supplierId);
    }
    final response = await query.order('created_at', ascending: false);
    return (response as List<dynamic>)
        .map((json) => ProductModel.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  Future<String> uploadProductImage(XFile file, {String? folderId}) async {
    final bytes = await file.readAsBytes();
    final ext = file.name.contains('.')
        ? file.name.split('.').last.toLowerCase()
        : 'jpg';
    final prefix = folderId ?? 'general';
    final path =
        '$prefix/${DateTime.now().millisecondsSinceEpoch}_${Random().nextInt(9999)}.$ext';

    await _client.storage.from('product-images').uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: 'image/$ext', upsert: true),
        );

    return _client.storage.from('product-images').getPublicUrl(path);
  }

  Future<void> _syncProductLinks(
    String productId,
    List<String> herbIds,
    List<String> remedyIds,
  ) async {
    await _client.from('product_herbs').delete().eq('product_id', productId);
    if (herbIds.isNotEmpty) {
      await _client.from('product_herbs').insert(
            herbIds
                .toSet()
                .map((hid) => {'product_id': productId, 'herb_id': hid})
                .toList(),
          );
    }

    await _client.from('product_remedies').delete().eq('product_id', productId);
    if (remedyIds.isNotEmpty) {
      await _client.from('product_remedies').insert(
            remedyIds
                .toSet()
                .map((rid) => {'product_id': productId, 'remedy_id': rid})
                .toList(),
          );
    }
  }

  Future<ProductModel> createProduct(ProductModel product) async {
    final userId = _client.auth.currentUser?.id;
    final now = DateTime.now().toIso8601String();
    final payload = product.toJson();
    payload.remove('id');
    if (product.herbIds.isNotEmpty) {
      payload['herb_id'] = product.herbIds.first;
    }
    if (userId != null) {
      payload['created_by'] = userId;
      payload['updated_by'] = userId;
      payload['submitted_by'] ??= userId;
      payload['submitted_at'] ??= now;
      if (product.validationStatus == RecordValidationStatus.published) {
        payload['published_by'] = userId;
        payload['published_at'] = now;
      }
    }

    final response =
        await _client.from('products').insert(payload).select().single();
    final createdId = response['id'] as String;
    await _syncProductLinks(createdId, product.herbIds, product.remedyIds);
    return (await getProductById(createdId)) ?? ProductModel.fromJson(response);
  }

  Future<ProductModel> updateProduct(ProductModel product) async {
    final userId = _client.auth.currentUser?.id;
    final now = DateTime.now().toIso8601String();
    final payload = product.toJson();
    payload['updated_at'] = now;
    if (product.herbIds.isNotEmpty) {
      payload['herb_id'] = product.herbIds.first;
    }
    if (userId != null) {
      payload['updated_by'] = userId;
    }

    final response = await _client
        .from('products')
        .update(payload)
        .eq('id', product.id)
        .select()
        .single();
    await _syncProductLinks(product.id, product.herbIds, product.remedyIds);
    return (await getProductById(product.id)) ??
        ProductModel.fromJson(response);
  }

  Future<void> updateProductValidationStatus(
    String productId,
    RecordValidationStatus status, {
    String? reason,
  }) async {
    final userId = _client.auth.currentUser?.id;
    final now = DateTime.now().toIso8601String();
    final updates = <String, dynamic>{
      'validation_status': status.dbValue,
      'updated_at': now,
      if (userId != null) 'updated_by': userId,
    };

    switch (status) {
      case RecordValidationStatus.published:
        if (userId != null) {
          updates['published_by'] = userId;
          updates['validated_by'] = userId;
        }
        updates['published_at'] = now;
        updates['validated_at'] = now;
        break;
      case RecordValidationStatus.rejected:
        if (userId != null) updates['rejected_by'] = userId;
        updates['rejected_at'] = now;
        if (reason != null) updates['rejection_reason'] = reason;
        break;
      case RecordValidationStatus.underReview:
        if (userId != null) updates['reviewed_by'] = userId;
        updates['reviewed_at'] = now;
        break;
      case RecordValidationStatus.validated:
        if (userId != null) updates['validated_by'] = userId;
        updates['validated_at'] = now;
        break;
      case RecordValidationStatus.draft:
      case RecordValidationStatus.submitted:
      case RecordValidationStatus.archived:
        break;
    }

    await _client.from('products').update(updates).eq('id', productId);
  }

  Future<void> deleteProduct(String productId) async {
    await _client.from('products').delete().eq('id', productId);
  }

  // ===========================================================================
  // ORDERS (Without Payment Gateway Yet — Ready for Payment Engine Hookup)
  // ===========================================================================

  Future<OrderModel> placeOrder({
    required List<CartItemModel> items,
    required double totalUsd,
    required String deliveryName,
    required String deliveryPhone,
    required String deliveryAddress,
    required String deliveryCity,
    String? notes,
  }) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw Exception('Please sign in to place an order.');
    }

    final now = DateTime.now();
    final rand = Random().nextInt(9000) + 1000;
    final orderNumber = 'ZH-${now.year}-$rand';

    final orderRow = await _client
        .from('orders')
        .insert({
          'order_number': orderNumber,
          'buyer_id': userId,
          'total_usd': totalUsd,
          'delivery_name': deliveryName.trim(),
          'delivery_phone': deliveryPhone.trim(),
          'delivery_address': deliveryAddress.trim(),
          'delivery_city': deliveryCity.trim(),
          if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
          'order_status': 'pending',
          'payment_status': 'unpaid',
          'payment_method': 'pending_gateway',
        })
        .select()
        .single();

    final orderId = orderRow['id'] as String;
    final itemRows = items.map((item) {
      final unitPrice = item.product.priceUsd;
      return {
        'order_id': orderId,
        'product_id': item.product.id,
        'supplier_id': item.product.supplierId,
        'product_name': item.product.name,
        'unit_price_usd': unitPrice,
        'quantity': item.quantity,
        'line_total_usd': unitPrice * item.quantity,
      };
    }).toList();

    final insertedItems =
        await _client.from('order_items').insert(itemRows).select();

    return OrderModel.fromJson({
      ...orderRow,
      'order_items': insertedItems,
    });
  }

  Future<List<OrderModel>> getMyOrders() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return [];

    final response = await _client
        .from('orders')
        .select('*, order_items(*)')
        .eq('buyer_id', userId)
        .order('created_at', ascending: false);

    return (response as List<dynamic>)
        .map((json) => OrderModel.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  Future<List<OrderModel>> getAllOrders({String? supplierId}) async {
    final response = await _client
        .from('orders')
        .select('*, order_items(*)')
        .order('created_at', ascending: false);

    final orders = (response as List<dynamic>)
        .map((json) => OrderModel.fromJson(json as Map<String, dynamic>))
        .toList();

    if (supplierId != null && supplierId.isNotEmpty) {
      return orders
          .where((o) => o.items.any((item) => item.supplierId == supplierId))
          .toList();
    }
    return orders;
  }

  Future<void> updateOrderStatus(String orderId, String newStatus) async {
    await _client.from('orders').update({
      'order_status': newStatus,
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', orderId);
  }
}
