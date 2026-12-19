import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('AiStatusModel parses reachable and engine', () {
    final model = AiStatusModel.fromJson({
      'enabled': true,
      'reachable': true,
      'engine': 'heuristic_v1',
      'fallback_to_local': true,
    });

    expect(model.enabled, isTrue);
    expect(model.reachable, isTrue);
    expect(model.engine, 'heuristic_v1');
    expect(model.fallbackToLocal, isTrue);
  });

  test('AiTriageResultModel parses recommendation, signals, and alternatives', () {
    final model = AiTriageResultModel.fromJson({
      'recommended_service_slug': 'servis-ac',
      'recommended_service_name': 'Cuci & Servis AC',
      'recommended_category_slug': 'pendingin-elektronik',
      'available_in_catalog': true,
      'is_emergency_recommended': false,
      'urgency': 'medium',
      'confidence': 0.95,
      'needs_clarification': false,
      'matched_terms': ['ac', 'bocor', 'kurang dingin'],
      'emergency_signals': <String>[],
      'safety_advice': ['Matikan AC sementara.'],
      'suggested_checklist': ['Sebutkan kapasitas PK AC.'],
      'alternatives': [
        {
          'service_slug': 'pipa-bocor-mampet',
          'service_name': 'Pipa Bocor & Saluran Mampet',
          'category_slug': 'air-pipa',
          'is_emergency': false,
          'score': 1,
          'matched_terms': ['bocor'],
          'available_in_catalog': true,
        },
      ],
      'engine': 'heuristic_v1',
      'source': 'ai_service',
      'ai_service_reachable': true,
      'disclaimer': 'Rekomendasi awal.',
    });

    expect(model.recommendedServiceSlug, 'servis-ac');
    expect(model.confidencePercent, 95);
    expect(model.availableInCatalog, isTrue);
    expect(model.alternatives.length, 1);
    expect(aiUrgencyLabel(model.urgency), 'Sedang');
    expect(aiSourceLabel(model.source), 'AI Service');
  });
}