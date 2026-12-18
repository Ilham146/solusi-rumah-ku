int? _parseNullableInt(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.round();
  return int.tryParse(value.toString());
}

class ServiceCategoryModel {
  const ServiceCategoryModel({
    required this.publicId,
    required this.slug,
    required this.name,
    this.description,
    this.icon,
    this.sortOrder = 0,
  });

  final String publicId;
  final String slug;
  final String name;
  final String? description;
  final String? icon;
  final int sortOrder;

  factory ServiceCategoryModel.fromJson(Map<String, dynamic> json) {
    return ServiceCategoryModel(
      publicId: json['public_id']?.toString() ?? '',
      slug: json['slug']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString(),
      icon: json['icon']?.toString(),
      sortOrder: _parseNullableInt(json['sort_order']) ?? 0,
    );
  }
}

class ServiceModel {
  const ServiceModel({
    required this.publicId,
    required this.slug,
    required this.name,
    this.description,
    this.isEmergency = false,
    this.safetyDisclaimer,
    this.categorySlug,
    this.categoryName,
    this.basePrice,
    this.minPrice,
    this.maxPrice,
    this.currency = 'IDR',
    this.pricingUnit,
    this.estimatedDurationMinutes,
  });

  final String publicId;
  final String slug;
  final String name;
  final String? description;
  final bool isEmergency;
  final String? safetyDisclaimer;
  final String? categorySlug;
  final String? categoryName;
  final int? basePrice;
  final int? minPrice;
  final int? maxPrice;
  final String currency;
  final String? pricingUnit;
  final int? estimatedDurationMinutes;

  factory ServiceModel.fromJson(Map<String, dynamic> json) {
    final categoryMap = json['category'] is Map<String, dynamic>
        ? json['category'] as Map<String, dynamic>
        : null;
    final pricingMap = json['pricing'] is Map<String, dynamic>
        ? json['pricing'] as Map<String, dynamic>
        : (json['active_makassar_pricing'] is Map<String, dynamic>
            ? json['active_makassar_pricing'] as Map<String, dynamic>
            : null);

    return ServiceModel(
      publicId: json['public_id']?.toString() ?? '',
      slug: json['slug']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString(),
      isEmergency: json['is_emergency'] == true,
      safetyDisclaimer: json['safety_disclaimer']?.toString(),
      categorySlug:
          (categoryMap?['slug'] ?? json['category_slug'])?.toString(),
      categoryName:
          (categoryMap?['name'] ?? json['category_name'])?.toString(),
      basePrice:
          _parseNullableInt(pricingMap?['base_price'] ?? json['base_price']),
      minPrice:
          _parseNullableInt(pricingMap?['min_price'] ?? json['min_price']),
      maxPrice:
          _parseNullableInt(pricingMap?['max_price'] ?? json['max_price']),
      currency:
          (pricingMap?['currency'] ?? json['currency'] ?? 'IDR').toString(),
      pricingUnit: (pricingMap?['unit_label'] ??
              pricingMap?['unit'] ??
              pricingMap?['pricing_unit'] ??
              json['unit_label'] ??
              json['pricing_unit'])
          ?.toString(),
      estimatedDurationMinutes: _parseNullableInt(
        json['estimated_duration_min'] ?? json['estimated_duration_minutes'],
      ),
    );
  }
}