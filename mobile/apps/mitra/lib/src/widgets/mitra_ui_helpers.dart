import 'package:core/core.dart';
import 'package:design_system/design_system.dart'
    show SrkHairlineCard, SrkLiveDot;
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

class MitraStatusBadge extends StatelessWidget {
  const MitraStatusBadge({
    super.key,
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    this.icon,
    this.leading,
  });

  final String label;
  final Color backgroundColor;
  final Color foregroundColor;
  final IconData? icon;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leading != null) ...[
            leading!,
            const SizedBox(width: 4),
          ] else if (icon != null) ...[
            Icon(icon, size: 14, color: foregroundColor),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: foregroundColor,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

Widget buildVerificationBadge(String status) {
  return switch (status) {
    'verified' => MitraStatusBadge(
        label: mitraVerificationLabel(status),
        backgroundColor: AppColors.sageSoft,
        foregroundColor: AppColors.sageDark,
        icon: Icons.check_rounded,
      ),
    'rejected' || 'suspended' => MitraStatusBadge(
        label: mitraVerificationLabel(status),
        backgroundColor: AppColors.dangerSoft,
        foregroundColor: AppColors.dangerDark,
        icon: Icons.error_outline,
      ),
    _ => MitraStatusBadge(
        label: mitraVerificationLabel(status),
        backgroundColor: AppColors.orangeSoft,
        foregroundColor: AppColors.orangeDark,
        icon: Icons.schedule_outlined,
      ),
  };
}

Widget buildMitraBookingStatusBadge(String status) {
  return switch (status) {
    'completed' => MitraStatusBadge(
        label: bookingStatusLabel(status),
        backgroundColor: AppColors.sageSoft,
        foregroundColor: AppColors.sageDark,
      ),
    'cancelled' => MitraStatusBadge(
        label: bookingStatusLabel(status),
        backgroundColor: AppColors.dangerSoft,
        foregroundColor: AppColors.dangerDark,
      ),
    'en_route' || 'arrived' || 'in_progress' => MitraStatusBadge(
        label: bookingStatusLabel(status),
        backgroundColor: AppColors.orangeSoft,
        foregroundColor: AppColors.orangeDark,
      ),
    _ => MitraStatusBadge(
        label: bookingStatusLabel(status),
        backgroundColor: AppColors.sageSoft,
        foregroundColor: AppColors.sageDark,
      ),
  };
}

Widget buildOfferStatusBadge(String status, String label) {
  return switch (status) {
    'accepted' => MitraStatusBadge(
        label: label,
        backgroundColor: AppColors.sageSoft,
        foregroundColor: AppColors.sageDark,
      ),
    'rejected' || 'cancelled' || 'expired' => MitraStatusBadge(
        label: label,
        backgroundColor: AppColors.dangerSoft,
        foregroundColor: AppColors.dangerDark,
      ),
    _ => MitraStatusBadge(
        label: label,
        backgroundColor: AppColors.orangeSoft,
        foregroundColor: AppColors.orangeDark,
      ),
  };
}

class EmergencyBadge extends StatelessWidget {
  const EmergencyBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return const MitraStatusBadge(
      label: 'SOS Darurat',
      backgroundColor: AppColors.dangerSoft,
      foregroundColor: AppColors.dangerDark,
      leading: SrkLiveDot(
        active: true,
        activeColor: AppColors.danger,
        size: 6,
      ),
    );
  }
}

class MitraSectionHeader extends StatelessWidget {
  const MitraSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                      letterSpacing: -0.2,
                    ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.inkMuted,
                      ),
                ),
              ],
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class MitraEmptyStateCard extends StatelessWidget {
  const MitraEmptyStateCard({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return SrkHairlineCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      borderColor: AppColors.border,
      radius: 20,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: const BoxDecoration(
              color: AppColors.sageSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 26, color: AppColors.sage),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppColors.inkMuted,
                ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: AppSpacing.md),
            FilledButton(
              onPressed: onAction,
              child: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}

class MitraErrorRetryCard extends StatelessWidget {
  const MitraErrorRetryCard({
    super.key,
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return SrkHairlineCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      borderColor: AppColors.border,
      radius: 20,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(
              color: AppColors.dangerSoft,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.error_outline,
              color: AppColors.danger,
              size: 24,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppColors.ink,
                ),
          ),
          const SizedBox(height: AppSpacing.md),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Coba Lagi'),
          ),
        ],
      ),
    );
  }
}

String bookingTransitionActionLabel(String status) {
  return switch (status) {
    'en_route' => 'Berangkat ke Lokasi',
    'arrived' => 'Tiba di Lokasi',
    'in_progress' => 'Mulai Pengerjaan',
    'completed' => 'Selesaikan Pekerjaan',
    'cancelled' => 'Batalkan Booking',
    _ => status,
  };
}

void showMitraSnackBar(
  BuildContext context,
  String message, {
  bool isError = false,
}) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Text(message),
      backgroundColor: isError ? AppColors.danger : AppColors.sageDark,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
}