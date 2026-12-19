int _aiInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.round();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

double _aiDouble(dynamic value) {
  if (value is double) return value;
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? 0.0;
}

bool _aiBool(dynamic value) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  final s = value?.toString().toLowerCase();
  return s == 'true' || s == '1';
}

Map<String, dynamic> _aiMap(dynamic value) {
  if (value is Map) return Map<String, dynamic>.from(value);
  return const {};
}

List<String> _aiStringList(dynamic value) {
  if (value is! List) return const [];
  return value
      .map((item) => item?.toString().trim() ?? '')
      .where((item) => item.isNotEmpty)
      .toList();
}

String aiUrgencyLabel(String urgency) => switch (urgency) {
      'critical' => 'Kritis / Darurat',
      'high' => 'Prioritas Tinggi',
      'medium' => 'Sedang',
      'low' => 'Rendah',
      _ => urgency,
    };

String aiSourceLabel(String source) => switch (source) {
      'ai_service' => 'AI Service',
      'local_fallback' => 'Fallback Lokal',
      _ => source,
    };

class AiStatusModel {
  const AiStatusModel({
    required this.enabled,
    required this.reachable,
    this.engine,
    required this.fallbackToLocal,
  });

  final bool enabled;
  final bool reachable;
  final String? engine;
  final bool fallbackToLocal;

  factory AiStatusModel.fromJson(Map<String, dynamic> json) {
    final rawEngine = json['engine']?.toString().trim();
    return AiStatusModel(
      enabled: _aiBool(json['enabled']),
      reachable: _aiBool(json['reachable']),
      engine: (rawEngine == null || rawEngine.isEmpty) ? null : rawEngine,
      fallbackToLocal: _aiBool(json['fallback_to_local']),
    );
  }
}

class AiTriageAlternativeModel {
  const AiTriageAlternativeModel({
    required this.serviceSlug,
    required this.serviceName,
    required this.categorySlug,
    required this.isEmergency,
    required this.score,
    required this.matchedTerms,
    required this.availableInCatalog,
  });

  final String serviceSlug;
  final String serviceName;
  final String categorySlug;
  final bool isEmergency;
  final int score;
  final List<String> matchedTerms;
  final bool availableInCatalog;

  factory AiTriageAlternativeModel.fromJson(Map<String, dynamic> json) {
    return AiTriageAlternativeModel(
      serviceSlug: json['service_slug']?.toString() ?? '',
      serviceName: json['service_name']?.toString() ?? '',
      categorySlug: json['category_slug']?.toString() ?? '',
      isEmergency: _aiBool(json['is_emergency']),
      score: _aiInt(json['score']),
      matchedTerms: _aiStringList(json['matched_terms']),
      availableInCatalog: _aiBool(json['available_in_catalog']),
    );
  }
}

class AiTriageResultModel {
  const AiTriageResultModel({
    required this.recommendedServiceSlug,
    required this.recommendedServiceName,
    required this.recommendedCategorySlug,
    required this.availableInCatalog,
    required this.isEmergencyRecommended,
    required this.urgency,
    required this.confidence,
    required this.needsClarification,
    required this.matchedTerms,
    required this.emergencySignals,
    required this.safetyAdvice,
    required this.suggestedChecklist,
    required this.alternatives,
    required this.engine,
    required this.source,
    required this.aiServiceReachable,
    required this.disclaimer,
  });

  final String recommendedServiceSlug;
  final String recommendedServiceName;
  final String recommendedCategorySlug;
  final bool availableInCatalog;
  final bool isEmergencyRecommended;
  final String urgency;
  final double confidence;
  final bool needsClarification;
  final List<String> matchedTerms;
  final List<String> emergencySignals;
  final List<String> safetyAdvice;
  final List<String> suggestedChecklist;
  final List<AiTriageAlternativeModel> alternatives;
  final String engine;
  final String source;
  final bool aiServiceReachable;
  final String disclaimer;

  int get confidencePercent => (confidence.clamp(0.0, 1.0) * 100).round();

  factory AiTriageResultModel.fromJson(Map<String, dynamic> json) {
    final rawAlts = json['alternatives'];
    final alts = rawAlts is List
        ? rawAlts
            .whereType()
            .map((e) => AiTriageAlternativeModel.fromJson(_aiMap(e)))
            .toList()
        : <AiTriageAlternativeModel>[];

    return AiTriageResultModel(
      recommendedServiceSlug:
          json['recommended_service_slug']?.toString() ?? '',
      recommendedServiceName:
          json['recommended_service_name']?.toString() ?? '',
      recommendedCategorySlug:
          json['recommended_category_slug']?.toString() ?? '',
      availableInCatalog: _aiBool(json['available_in_catalog']),
      isEmergencyRecommended: _aiBool(json['is_emergency_recommended']),
      urgency: json['urgency']?.toString() ?? 'low',
      confidence: _aiDouble(json['confidence']),
      needsClarification: _aiBool(json['needs_clarification']),
      matchedTerms: _aiStringList(json['matched_terms']),
      emergencySignals: _aiStringList(json['emergency_signals']),
      safetyAdvice: _aiStringList(json['safety_advice']),
      suggestedChecklist: _aiStringList(json['suggested_checklist']),
      alternatives: alts,
      engine: json['engine']?.toString() ?? 'unknown',
      source: json['source']?.toString() ?? 'unknown',
      aiServiceReachable: _aiBool(json['ai_service_reachable']),
      disclaimer: json['disclaimer']?.toString() ?? '',
    );
  }
}
class AiConsentRecordModel {
  const AiConsentRecordModel({
    required this.publicId,
    required this.actorRole,
    required this.sourceType,
    this.sourcePublicId,
    this.bookingPublicId,
    this.photoType,
    required this.consentVersion,
    required this.isGranted,
    this.grantedAt,
    this.revokedAt,
    this.updatedAt,
  });

  final String publicId;
  final String actorRole;
  final String sourceType;
  final String? sourcePublicId;
  final String? bookingPublicId;
  final String? photoType;
  final String consentVersion;
  final bool isGranted;
  final DateTime? grantedAt;
  final DateTime? revokedAt;
  final DateTime? updatedAt;

  bool get canToggleCustomerPhoto =>
      actorRole == 'customer' &&
      sourceType == 'booking_photo' &&
      (bookingPublicId?.isNotEmpty ?? false) &&
      (sourcePublicId?.isNotEmpty ?? false);

  factory AiConsentRecordModel.fromJson(Map<String, dynamic> json) {
    DateTime? parseDate(dynamic v) =>
        v == null ? null : DateTime.tryParse(v.toString());

    return AiConsentRecordModel(
      publicId: json['public_id']?.toString() ?? '',
      actorRole: json['actor_role']?.toString() ?? 'customer',
      sourceType: json['source_type']?.toString() ?? 'booking_photo',
      sourcePublicId: json['source_public_id']?.toString(),
      bookingPublicId: json['booking_public_id']?.toString(),
      photoType: json['photo_type']?.toString(),
      consentVersion: json['consent_version']?.toString() ?? 'v1',
      isGranted: _aiBool(json['is_granted']),
      grantedAt: parseDate(json['granted_at']),
      revokedAt: parseDate(json['revoked_at']),
      updatedAt: parseDate(json['updated_at']),
    );
  }
}