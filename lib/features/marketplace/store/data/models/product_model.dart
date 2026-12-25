import 'package:zim_herbs_repo/core/models/record_audit_entry.dart';
import 'package:zim_herbs_repo/core/utils/enums.dart';

class ProductModel {
  final String id;
  final String? supplierId;
  final String? herbId;
  final List<String> herbIds;
  final List<String> herbNames;
  final List<String> remedyIds;
  final List<String> remedyNames;
  final String name;
  final double priceUsd;
  final String unit;
  final int stockQty;
  final String imageUrl;
  final List<String> imageUrls;
  final String description;
  final String category;
  final String supplierName;
  final String supplierLocation;
  final double rating;
  final int reviewsCount;

  // Validation Pipeline Fields
  final RecordValidationStatus validationStatus;
  final String? createdBy;
  final String? updatedBy;
  final String? submittedBy;
  final DateTime? submittedAt;
  final String? reviewedBy;
  final DateTime? reviewedAt;
  final String? validatedBy;
  final DateTime? validatedAt;
  final String? publishedBy;
  final DateTime? publishedAt;
  final String? rejectedBy;
  final DateTime? rejectedAt;
  final String? rejectionReason;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  ProductModel({
    required this.id,
    this.supplierId,
    this.herbId,
    this.herbIds = const [],
    this.herbNames = const [],
    this.remedyIds = const [],
    this.remedyNames = const [],
    required this.name,
    double? priceUsd,
    String? price,
    this.unit = '100g',
    this.stockQty = 0,
    required this.imageUrl,
    this.imageUrls = const [],
    required this.description,
    required this.category,
    required this.supplierName,
    required this.supplierLocation,
    this.rating = 5.0,
    this.reviewsCount = 0,
    this.validationStatus = RecordValidationStatus.published,
    this.createdBy,
    this.updatedBy,
    this.submittedBy,
    this.submittedAt,
    this.reviewedBy,
    this.reviewedAt,
    this.validatedBy,
    this.validatedAt,
    this.publishedBy,
    this.publishedAt,
    this.rejectedBy,
    this.rejectedAt,
    this.rejectionReason,
    this.createdAt,
    this.updatedAt,
  }) : priceUsd = priceUsd ??
            (double.tryParse((price ?? '0').replaceAll('\$', '').trim()) ??
                0.0);

  /// Formatted USD price string for UI widgets.
  String get price => '\$${priceUsd.toStringAsFixed(2)}';

  bool get isInStock => stockQty > 0;
  bool get isPublished => validationStatus == RecordValidationStatus.published;

  String get primaryImageUrl {
    if (imageUrl.trim().isNotEmpty) return imageUrl.trim();
    if (imageUrls.isNotEmpty) return imageUrls.first;
    return '';
  }

  factory ProductModel.fromJson(Map<String, dynamic> json) {
    final rawUrls = (json['image_urls'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .where((e) => e.trim().isNotEmpty)
            .toList() ??
        const <String>[];
    final singleUrl = (json['image_url'] as String? ?? '').trim();

    final parsedHerbIds = <String>[];
    final parsedHerbNames = <String>[];
    final rawProductHerbs = json['product_herbs'] as List<dynamic>?;
    if (rawProductHerbs != null) {
      for (final item in rawProductHerbs) {
        if (item is Map<String, dynamic>) {
          final hid = item['herb_id']?.toString();
          if (hid != null && hid.isNotEmpty) parsedHerbIds.add(hid);
          final herbObj = item['herbs'] as Map<String, dynamic>?;
          final hName = herbObj?['name_en']?.toString().trim();
          if (hName != null && hName.isNotEmpty) parsedHerbNames.add(hName);
        }
      }
    } else if (json['herb_id'] != null) {
      parsedHerbIds.add(json['herb_id'].toString());
    }

    final parsedRemedyIds = <String>[];
    final parsedRemedyNames = <String>[];
    final rawProductRemedies = json['product_remedies'] as List<dynamic>?;
    if (rawProductRemedies != null) {
      for (final item in rawProductRemedies) {
        if (item is Map<String, dynamic>) {
          final rid = item['remedy_id']?.toString();
          if (rid != null && rid.isNotEmpty) parsedRemedyIds.add(rid);
          final remObj = item['remedies'] as Map<String, dynamic>?;
          final rName = remObj?['name']?.toString().trim();
          if (rName != null && rName.isNotEmpty) parsedRemedyNames.add(rName);
        }
      }
    }

    return ProductModel(
      id: json['id'] as String,
      supplierId: json['supplier_id'] as String?,
      herbId: json['herb_id'] as String? ??
          (parsedHerbIds.isNotEmpty ? parsedHerbIds.first : null),
      herbIds: parsedHerbIds,
      herbNames: parsedHerbNames,
      remedyIds: parsedRemedyIds,
      remedyNames: parsedRemedyNames,
      name: (json['name'] as String? ?? 'Unnamed Product').trim(),
      priceUsd: (json['price_usd'] as num?)?.toDouble() ?? 0.0,
      unit: (json['unit'] as String? ?? '100g').trim(),
      stockQty: (json['stock_qty'] as num?)?.toInt() ?? 0,
      imageUrl: singleUrl.isNotEmpty
          ? singleUrl
          : (rawUrls.isNotEmpty ? rawUrls.first : ''),
      imageUrls: rawUrls.isNotEmpty
          ? rawUrls
          : (singleUrl.isNotEmpty ? [singleUrl] : const []),
      description: (json['description'] as String? ?? '').trim(),
      category: (json['category'] as String? ?? 'Dried Herbs').trim(),
      supplierName:
          (json['supplier_name'] as String? ?? 'Zim Herbs Supplier').trim(),
      supplierLocation:
          (json['supplier_location'] as String? ?? 'Zimbabwe').trim(),
      rating: (json['rating'] as num?)?.toDouble() ?? 5.0,
      reviewsCount: (json['reviews_count'] as num?)?.toInt() ?? 0,
      validationStatus: RecordValidationStatus.fromString(
        json['validation_status'] as String?,
      ),
      createdBy: json['created_by'] as String?,
      updatedBy: json['updated_by'] as String?,
      submittedBy: json['submitted_by'] as String?,
      submittedAt: json['submitted_at'] != null
          ? DateTime.tryParse(json['submitted_at'].toString())
          : null,
      reviewedBy: json['reviewed_by'] as String?,
      reviewedAt: json['reviewed_at'] != null
          ? DateTime.tryParse(json['reviewed_at'].toString())
          : null,
      validatedBy: json['validated_by'] as String?,
      validatedAt: json['validated_at'] != null
          ? DateTime.tryParse(json['validated_at'].toString())
          : null,
      publishedBy: json['published_by'] as String?,
      publishedAt: json['published_at'] != null
          ? DateTime.tryParse(json['published_at'].toString())
          : null,
      rejectedBy: json['rejected_by'] as String?,
      rejectedAt: json['rejected_at'] != null
          ? DateTime.tryParse(json['rejected_at'].toString())
          : null,
      rejectionReason: json['rejection_reason'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'].toString())
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (supplierId != null) 'supplier_id': supplierId,
      if (herbId != null) 'herb_id': herbId,
      'name': name,
      'description': description,
      'category': category,
      'price_usd': priceUsd,
      'unit': unit,
      'stock_qty': stockQty,
      'image_url': primaryImageUrl,
      'image_urls': imageUrls.isNotEmpty
          ? imageUrls
          : (primaryImageUrl.isNotEmpty ? [primaryImageUrl] : <String>[]),
      'supplier_name': supplierName,
      'supplier_location': supplierLocation,
      'validation_status': validationStatus.dbValue,
      if (createdBy != null) 'created_by': createdBy,
      if (updatedBy != null) 'updated_by': updatedBy,
      if (submittedBy != null) 'submitted_by': submittedBy,
      if (submittedAt != null) 'submitted_at': submittedAt!.toIso8601String(),
      if (reviewedBy != null) 'reviewed_by': reviewedBy,
      if (reviewedAt != null) 'reviewed_at': reviewedAt!.toIso8601String(),
      if (validatedBy != null) 'validated_by': validatedBy,
      if (validatedAt != null) 'validated_at': validatedAt!.toIso8601String(),
      if (publishedBy != null) 'published_by': publishedBy,
      if (publishedAt != null) 'published_at': publishedAt!.toIso8601String(),
      if (rejectedBy != null) 'rejected_by': rejectedBy,
      if (rejectedAt != null) 'rejected_at': rejectedAt!.toIso8601String(),
      if (rejectionReason != null) 'rejection_reason': rejectionReason,
    };
  }

  /// Computes the chronological validation history timeline.
  List<RecordAuditEntry> get auditHistory {
    final status = validationStatus;
    final isRej = status == RecordValidationStatus.rejected;

    return [
      RecordAuditEntry(
        stage: RecordValidationStatus.submitted,
        actorId: submittedBy ?? supplierName,
        timestamp: submittedAt ?? createdAt,
        isCompleted: true,
        isCurrent: status == RecordValidationStatus.submitted,
      ),
      RecordAuditEntry(
        stage: RecordValidationStatus.underReview,
        actorId: reviewedBy,
        timestamp: reviewedAt,
        isCompleted: status.stepIndex >= 2 && !isRej,
        isCurrent: status == RecordValidationStatus.underReview,
      ),
      RecordAuditEntry(
        stage: RecordValidationStatus.validated,
        actorId: validatedBy,
        timestamp: validatedAt,
        isCompleted: status.stepIndex >= 3 && !isRej,
        isCurrent: status == RecordValidationStatus.validated,
      ),
      if (!isRej)
        RecordAuditEntry(
          stage: RecordValidationStatus.published,
          actorId: publishedBy ?? validatedBy,
          timestamp: publishedAt ?? validatedAt,
          isCompleted: status == RecordValidationStatus.published,
          isCurrent: status == RecordValidationStatus.published,
        )
      else
        RecordAuditEntry(
          stage: RecordValidationStatus.rejected,
          actorId: rejectedBy,
          timestamp: rejectedAt ?? updatedAt,
          notes: rejectionReason,
          isCompleted: true,
          isCurrent: true,
        ),
    ];
  }

  ProductModel copyWith({
    String? id,
    String? supplierId,
    String? herbId,
    List<String>? herbIds,
    List<String>? herbNames,
    List<String>? remedyIds,
    List<String>? remedyNames,
    String? name,
    double? priceUsd,
    String? unit,
    int? stockQty,
    String? imageUrl,
    List<String>? imageUrls,
    String? description,
    String? category,
    String? supplierName,
    String? supplierLocation,
    double? rating,
    int? reviewsCount,
    RecordValidationStatus? validationStatus,
    String? createdBy,
    String? updatedBy,
    String? submittedBy,
    DateTime? submittedAt,
    String? reviewedBy,
    DateTime? reviewedAt,
    String? validatedBy,
    DateTime? validatedAt,
    String? publishedBy,
    DateTime? publishedAt,
    String? rejectedBy,
    DateTime? rejectedAt,
    String? rejectionReason,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ProductModel(
      id: id ?? this.id,
      supplierId: supplierId ?? this.supplierId,
      herbId: herbId ?? this.herbId,
      herbIds: herbIds ?? this.herbIds,
      herbNames: herbNames ?? this.herbNames,
      remedyIds: remedyIds ?? this.remedyIds,
      remedyNames: remedyNames ?? this.remedyNames,
      name: name ?? this.name,
      priceUsd: priceUsd ?? this.priceUsd,
      unit: unit ?? this.unit,
      stockQty: stockQty ?? this.stockQty,
      imageUrl: imageUrl ?? this.imageUrl,
      imageUrls: imageUrls ?? this.imageUrls,
      description: description ?? this.description,
      category: category ?? this.category,
      supplierName: supplierName ?? this.supplierName,
      supplierLocation: supplierLocation ?? this.supplierLocation,
      rating: rating ?? this.rating,
      reviewsCount: reviewsCount ?? this.reviewsCount,
      validationStatus: validationStatus ?? this.validationStatus,
      createdBy: createdBy ?? this.createdBy,
      updatedBy: updatedBy ?? this.updatedBy,
      submittedBy: submittedBy ?? this.submittedBy,
      submittedAt: submittedAt ?? this.submittedAt,
      reviewedBy: reviewedBy ?? this.reviewedBy,
      reviewedAt: reviewedAt ?? this.reviewedAt,
      validatedBy: validatedBy ?? this.validatedBy,
      validatedAt: validatedAt ?? this.validatedAt,
      publishedBy: publishedBy ?? this.publishedBy,
      publishedAt: publishedAt ?? this.publishedAt,
      rejectedBy: rejectedBy ?? this.rejectedBy,
      rejectedAt: rejectedAt ?? this.rejectedAt,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
