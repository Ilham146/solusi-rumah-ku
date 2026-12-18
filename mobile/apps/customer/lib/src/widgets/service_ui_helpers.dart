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

String monogramForService(
  String slug, {
  String? name,
  bool isEmergency = false,
}) {
  final value = '${slug.toLowerCase()} ${(name ?? '').toLowerCase()}';
  if (value.contains('listrik') || value.contains('korslet')) return 'EL';
  if (value.contains('pipa') ||
      value.contains('air') ||
      value.contains('pompa')) {
    return 'AP';
  }
  if (RegExp(r'\bac\b').hasMatch(value) || value.contains('air-con')) {
    return 'AC';
  }
  if (value.contains('kunci') || value.contains('pintu')) return 'KP';
  if (value.contains('atap') || value.contains('bocor')) return 'AT';
  if (value.contains('bersih') || value.contains('clean')) return 'CL';
  if (value.contains('cat') || value.contains('dinding')) return 'CT';
  if (value.contains('gas') || value.contains('api')) return 'GS';
  if (value.contains('elektronik') || value.contains('kulkas')) return 'EK';

  final source = (name?.trim().isNotEmpty == true ? name!.trim() : slug.trim())
      .replaceAll(RegExp(r'[^a-zA-Z0-9\s-]'), '');
  final parts = source
      .split(RegExp(r'[\s-]+'))
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.length >= 2) {
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }
  if (parts.isNotEmpty && parts.first.length >= 2) {
    return parts.first.substring(0, 2).toUpperCase();
  }
  return isEmergency ? 'SO' : 'SR';
}

Color bookingStatusForeground(String status) {
  return switch (status) {
    'cancelled' || 'expired' => AppColors.dangerDark,
    'completed' || 'accepted' => AppColors.sageDark,
    'pending' ||
    'offering' ||
    'en_route' ||
    'arrived' ||
    'in_progress' =>
      AppColors.orangeDark,
    _ => AppColors.ink,
  };
}

Color bookingStatusBackground(String status) {
  return switch (status) {
    'cancelled' || 'expired' => AppColors.dangerSoft,
    'completed' || 'accepted' => AppColors.sageSoft,
    'pending' ||
    'offering' ||
    'en_route' ||
    'arrived' ||
    'in_progress' =>
      AppColors.orangeSoft,
    _ => AppColors.white,
  };
}
