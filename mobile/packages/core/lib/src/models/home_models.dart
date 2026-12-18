class HomeAddressModel {
  const HomeAddressModel({
    this.publicId,
    required this.label,
    required this.streetAddress,
    required this.latitude,
    required this.longitude,
    this.city,
    this.province,
    this.isPrimary = true,
  });

  final String? publicId;
  final String label;
  final String streetAddress;
  final double latitude;
  final double longitude;
  final String? city;
  final String? province;
  final bool isPrimary;

  factory HomeAddressModel.fromJson(Map<String, dynamic> json) {
    return HomeAddressModel(
      publicId: json['public_id']?.toString(),
      label: json['label']?.toString() ?? 'Utama',
      streetAddress: json['street_address']?.toString() ?? '',
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0,
      city: json['city']?.toString(),
      province: json['province']?.toString(),
      isPrimary: json['is_primary'] == true,
    );
  }

  Map<String, dynamic> toCreateJson() => {
        'label': label,
        'street_address': streetAddress,
        'latitude': latitude,
        'longitude': longitude,
      };
}

class HomeModel {
  const HomeModel({
    required this.publicId,
    required this.name,
    required this.regionCode,
    required this.addresses,
  });

  final String publicId;
  final String name;
  final String regionCode;
  final List<HomeAddressModel> addresses;

  factory HomeModel.fromJson(Map<String, dynamic> json) {
    final rawAddresses = json['addresses'] as List<dynamic>? ?? const [];
    return HomeModel(
      publicId: json['public_id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      regionCode: json['region_code']?.toString() ?? '',
      addresses: [
        for (final item in rawAddresses)
          if (item is Map<String, dynamic>) HomeAddressModel.fromJson(item),
      ],
    );
  }
}