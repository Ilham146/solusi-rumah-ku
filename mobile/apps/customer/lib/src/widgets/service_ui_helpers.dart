import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

IconData iconForService(String slug, {bool isEmergency = false}) {
  final value = slug.toLowerCase();
  if (value.contains('gas') || value.contains('api')) {
    return Icons.local_fire_department_rounded;
  }
  if (value.contains('ac')) {
    return Icons.ac_unit_rounded;
  }
  if (value.contains('listrik') || value.contains('korslet')) {
    return Icons.bolt_rounded;
  }
  if (value.contains('pipa') ||
      value.contains('air') ||
      value.contains('pompa')) {
    return Icons.water_drop_outlined;
  }
  if (value.contains('atap') || value.contains('bocor')) {
    return Icons.roofing_rounded;
  }
  if (value.contains('cat') || value.contains('dinding')) {
    return Icons.format_paint_outlined;
  }
  if (value.contains('kunci') || value.contains('pintu')) {
    return Icons.lock_outline_rounded;
  }
  if (value.contains('bersih') || value.contains('clean')) {
    return Icons.cleaning_services_outlined;
  }
  if (value.contains('elektronik') || value.contains('kulkas')) {
    return Icons.kitchen_outlined;
  }
  return isEmergency ? Icons.warning_amber_rounded : Icons.handyman_outlined;
}

Color bookingStatusForeground(String status) {
  return switch (status) {
    'cancelled' => AppColors.danger,
    'completed' || 'accepted' || 'in_progress' => AppColors.sageDark,
    'pending' || 'offering' => AppColors.orangeDark,
    _ => AppColors.ink,
  };
}

Color bookingStatusBackground(String status) {
  return switch (status) {
    'cancelled' => const Color(0xFFFDF2F1),
    'completed' || 'accepted' || 'in_progress' => AppColors.sageSoft,
    'pending' || 'offering' => AppColors.orangeSoft,
    _ => AppColors.white,
  };
}