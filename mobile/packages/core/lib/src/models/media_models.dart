int? _mediaInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '');
}

DateTime? _mediaDateTime(dynamic value) {
  if (value == null) return null;
  return DateTime.tryParse(value.toString());
}

bool _mediaBool(dynamic value) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  final s = value?.toString().toLowerCase();
  return s == 'true' || s == '1';
}

String bookingPhotoTypeLabel(String type) => switch (type) {
      'problem' => 'Kerusakan',
      'before' => 'Sebelum',
      'progress' => 'Proses',
      'after' => 'Sesudah',
      _ => type,
    };

String technicianDocumentTypeLabel(String type) => switch (type) {
      'ktp' => 'KTP',
      'selfie_ktp' => 'Selfie + KTP',
      'certificate' => 'Sertifikat Keahlian',
      'skck' => 'SKCK',
      'npwp' => 'NPWP',
      'other' => 'Lainnya',
      _ => type,
    };

String technicianDocumentStatusLabel(String status) => switch (status) {
      'approved' => 'Disetujui',
      'pending' => 'Menunggu Review',
      'rejected' => 'Ditolak',
      _ => status,
    };

String formatFileSize(int? bytes) {
  if (bytes == null || bytes < 0) return '-';
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) {
    return '${(bytes / 1024).toStringAsFixed(1)} KB';
  }
  return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
}

class BookingPhotoModel {
  const BookingPhotoModel({
    required this.publicId,
    required this.photoType,
    this.mimeType,
    this.fileSizeBytes,
    this.caption,
    this.uploadedByName,
    required this.uploadedByRole,
    required this.contentPath,
    this.createdAt,
    this.aiTrainingConsentGranted = false,
    this.aiTrainingConsentVersion,
    this.aiTrainingConsentUpdatedAt,
  });

  final String publicId;
  final String photoType;
  final String? mimeType;
  final int? fileSizeBytes;
  final String? caption;
  final String? uploadedByName;
  final String uploadedByRole;
  final String contentPath;
  final DateTime? createdAt;
  final bool aiTrainingConsentGranted;
  final String? aiTrainingConsentVersion;
  final DateTime? aiTrainingConsentUpdatedAt;

  String get typeLabel => bookingPhotoTypeLabel(photoType);

  bool get isUploadedByCustomer => uploadedByRole == 'customer';

  bool get isUploadedByTechnician => uploadedByRole == 'technician';

  factory BookingPhotoModel.fromJson(Map<String, dynamic> json) {
    return BookingPhotoModel(
      publicId: json['public_id']?.toString() ?? '',
      photoType: json['photo_type']?.toString() ?? 'problem',
      mimeType: json['mime_type']?.toString(),
      fileSizeBytes: _mediaInt(json['file_size_bytes']),
      caption: json['caption']?.toString(),
      uploadedByName: json['uploaded_by_name']?.toString(),
      uploadedByRole: json['uploaded_by_role']?.toString() ?? 'customer',
      contentPath: json['content_path']?.toString() ?? '',
      createdAt: _mediaDateTime(json['created_at']),
      aiTrainingConsentGranted: _mediaBool(json['ai_training_consent_granted']),
      aiTrainingConsentVersion: json['ai_training_consent_version']?.toString(),
      aiTrainingConsentUpdatedAt:
          _mediaDateTime(json['ai_training_consent_updated_at']),
    );
  }
}

class TechnicianDocumentModel {
  const TechnicianDocumentModel({
    required this.publicId,
    required this.documentType,
    required this.status,
    this.rejectionReason,
    this.mimeType,
    this.fileSizeBytes,
    required this.contentPath,
    this.reviewedAt,
    this.expiresAt,
    this.createdAt,
  });

  final String publicId;
  final String documentType;
  final String status;
  final String? rejectionReason;
  final String? mimeType;
  final int? fileSizeBytes;
  final String contentPath;
  final DateTime? reviewedAt;
  final DateTime? expiresAt;
  final DateTime? createdAt;

  String get typeLabel => technicianDocumentTypeLabel(documentType);

  String get statusLabel => technicianDocumentStatusLabel(status);

  bool get canDelete => status != 'approved';

  bool get isImage => mimeType?.startsWith('image/') == true;

  bool get isPdf => mimeType == 'application/pdf';

  factory TechnicianDocumentModel.fromJson(Map<String, dynamic> json) {
    return TechnicianDocumentModel(
      publicId: json['public_id']?.toString() ?? '',
      documentType: json['document_type']?.toString() ?? 'other',
      status: json['status']?.toString() ?? 'pending',
      rejectionReason: json['rejection_reason']?.toString(),
      mimeType: json['mime_type']?.toString(),
      fileSizeBytes: _mediaInt(json['file_size_bytes']),
      contentPath: json['content_path']?.toString() ?? '',
      reviewedAt: _mediaDateTime(json['reviewed_at']),
      expiresAt: _mediaDateTime(json['expires_at']),
      createdAt: _mediaDateTime(json['created_at']),
    );
  }
}