import 'package:core/core.dart';
import 'package:design_system/design_system.dart'
    show SrkAmbientBackdrop, SrkFadeSlideIn, SrkHairlineCard;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/app_providers.dart';
import '../theme/app_theme.dart';

const _sageDark = Color(0xFF1E3C34);
const _danger = Color(0xFFB3261E);
const _dangerSoft = Color(0xFFFDECEA);
const _dangerDark = Color(0xFF7D1914);

const _samplePrompts = [
  'AC kamar bocor air dan kurang dingin',
  'Stopkontak keluar percikan api dan bau hangus',
  'Pipa dapur pecah, air menyembur banjir',
  'Terkunci di luar rumah, kunci pintu macet',
  'General cleaning rumah habis renovasi',
];

class ScanAiPreviewScreen extends ConsumerStatefulWidget {
  const ScanAiPreviewScreen({super.key});

  @override
  ConsumerState<ScanAiPreviewScreen> createState() =>
      _ScanAiPreviewScreenState();
}

class _ScanAiPreviewScreenState extends ConsumerState<ScanAiPreviewScreen> {
  final _formKey = GlobalKey<FormState>();
  final _descCtrl = TextEditingController();

  bool _isEmergencyHint = false;
  bool _submitting = false;
  String? _errorMessage;
  AiTriageResultModel? _result;

  @override
  void dispose() {
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _refreshStatus() async {
    ref.invalidate(aiStatusProvider);
    try {
      await ref.read(aiStatusProvider.future);
    } catch (_) {}
  }

  Future<void> _runTriage() async {
    if (_formKey.currentState?.validate() != true) return;
    FocusScope.of(context).unfocus();

    setState(() {
      _submitting = true;
      _errorMessage = null;
    });

    try {
      final result = await ref.read(aiRepositoryProvider).triage(
            description: _descCtrl.text.trim(),
            isEmergencyHint: _isEmergencyHint,
            hasPhotos: false,
            photoCount: 0,
          );
      if (!mounted) return;
      setState(() => _result = result);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _applySample(String text) {
    final lower = text.toLowerCase();
    setState(() {
      _descCtrl.text = text;
      _descCtrl.selection = TextSelection.collapsed(offset: text.length);
      _errorMessage = null;
      _isEmergencyHint = lower.contains('percikan') ||
          lower.contains('pecah') ||
          lower.contains('terkunci');
    });
  }

  void _resetForm() {
    setState(() {
      _descCtrl.clear();
      _isEmergencyHint = false;
      _errorMessage = null;
      _result = null;
    });
  }

  void _goToService(
    String slug, {
    required bool availableInCatalog,
  }) {
    if (!availableInCatalog || slug.trim().isEmpty) {
      context.push('/services');
      return;
    }
    final problem = _descCtrl.text.trim();
    final target = Uri(
      path: '/services/$slug',
      queryParameters: problem.isEmpty ? null : {'problem': problem},
    ).toString();
    context.push(target);
  }

  @override
  Widget build(BuildContext context) {
    final statusAsync = ref.watch(aiStatusProvider);
    final textTheme = Theme.of(context).textTheme;

    return SrkAmbientBackdrop(
      baseColor: AppColors.canvas,
      paleSageColor: AppColors.sageSoft,
      softSageColor: AppColors.softSage,
      forestColor: AppColors.sage,
      warmOrangeColor: AppColors.warmOrange,
      showBlueprintLines: true,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: const Text(
            'Asisten Triase AI',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          actions: [
            if (_result != null || _descCtrl.text.isNotEmpty)
              IconButton(
                onPressed: _resetForm,
                tooltip: 'Ulangi',
                icon: const Icon(Icons.restart_alt_rounded),
              ),
          ],
        ),
        body: RefreshIndicator(
          color: AppColors.sage,
          backgroundColor: AppColors.white,
          onRefresh: _refreshStatus,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.xs,
              AppSpacing.md,
              AppSpacing.xl,
            ),
            children: [
              SrkFadeSlideIn(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _AiStatusPill(statusAsync: statusAsync),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Ceritakan Kendala Rumah Anda',
                      style: textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                        letterSpacing: -0.4,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Sistem akan menyarankan kategori layanan, tingkat urgensi, dan langkah aman awal sebelum Anda memesan teknisi.',
                      style: textTheme.bodyMedium?.copyWith(
                        color: AppColors.inkMuted,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              SrkFadeSlideIn(
                delay: const Duration(milliseconds: 50),
                child: SrkHairlineCard(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  color: AppColors.white.withValues(alpha: 0.96),
                  borderColor: AppColors.border,
                  radius: 22,
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextFormField(
                          controller: _descCtrl,
                          minLines: 3,
                          maxLines: 6,
                          maxLength: 2000,
                          textInputAction: TextInputAction.newline,
                          decoration: const InputDecoration(
                            labelText: 'Deskripsi keluhan',
                            hintText:
                                'Contoh: AC kamar bocor air sejak semalam dan kurang dingin...',
                            alignLabelWithHint: true,
                          ),
                          validator: (value) {
                            final trimmed = (value ?? '').trim();
                            if (trimmed.length < 3) {
                              return 'Tuliskan minimal 3 karakter agar bisa dianalisis.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          'Contoh cepat',
                          style: textTheme.labelMedium?.copyWith(
                            color: AppColors.inkMuted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final sample in _samplePrompts)
                              ActionChip(
                                label: Text(
                                  sample,
                                  style: const TextStyle(fontSize: 12),
                                ),
                                onPressed: _submitting
                                    ? null
                                    : () => _applySample(sample),
                              ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Container(
                          decoration: BoxDecoration(
                            color: _isEmergencyHint
                                ? _dangerSoft
                                : AppColors.canvas,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: _isEmergencyHint
                                  ? _danger.withValues(alpha: 0.35)
                                  : AppColors.border,
                            ),
                          ),
                          child: SwitchListTile.adaptive(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 2,
                            ),
                            value: _isEmergencyHint,
                            onChanged: _submitting
                                ? null
                                : (val) =>
                                    setState(() => _isEmergencyHint = val),
                            activeThumbColor: _danger,
                            activeTrackColor: _dangerSoft,
                            title: Text(
                              'Tandai sebagai kondisi darurat (SOS)',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: _isEmergencyHint
                                    ? _dangerDark
                                    : AppColors.ink,
                              ),
                            ),
                            subtitle: Text(
                              'Aktifkan jika berisiko korsleting, banjir, atau terkunci.',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: _isEmergencyHint
                                    ? _dangerDark.withValues(alpha: 0.85)
                                    : AppColors.inkMuted,
                              ),
                            ),
                          ),
                        ),
                        if (_errorMessage != null) ...[
                          const SizedBox(height: AppSpacing.sm),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: _dangerSoft,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              _errorMessage!,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: _dangerDark,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.md),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: _submitting ? null : _runTriage,
                            icon: _submitting
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      color: AppColors.white,
                                    ),
                                  )
                                : const Icon(Icons.auto_awesome_rounded,
                                    size: 19),
                            label: Text(
                              _submitting
                                  ? 'Menganalisis Keluhan...'
                                  : 'Analisis & Rekomendasikan',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (_result != null) ...[
                const SizedBox(height: AppSpacing.md),
                SrkFadeSlideIn(
                  key: ValueKey(
                    '${_result!.recommendedServiceSlug}-${_result!.confidence}-${_result!.source}',
                  ),
                  child: _TriageResultCard(
                    result: _result!,
                    onBookRecommended: () => _goToService(
                      _result!.recommendedServiceSlug,
                      availableInCatalog: _result!.availableInCatalog,
                    ),
                    onSelectAlternative: (alt) => _goToService(
                      alt.serviceSlug,
                      availableInCatalog: alt.availableInCatalog,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              SrkFadeSlideIn(
                delay: const Duration(milliseconds: 100),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.sageSoft.withValues(alpha: 0.75),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.photo_camera_outlined,
                        size: 18,
                        color: _sageDark,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Analisis foto otomatis disiapkan untuk Phase 5. Saat ini triase bekerja dari teks keluhan; foto dapat langsung dilampirkan setelah booking dibuat.',
                          style: textTheme.bodySmall?.copyWith(
                            color: _sageDark,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AiStatusPill extends StatelessWidget {
  const _AiStatusPill({required this.statusAsync});

  final AsyncValue<AiStatusModel> statusAsync;

  @override
  Widget build(BuildContext context) {
    final (label, bg, fg, icon) = switch (statusAsync) {
      AsyncData(:final value) when value.reachable => (
          'AI Service Aktif • ${value.engine ?? 'ready'}',
          AppColors.sageSoft,
          _sageDark,
          Icons.check_circle_outline_rounded,
        ),
      AsyncData(:final value) when value.fallbackToLocal => (
          'Mode Fallback Lokal Siap',
          AppColors.orangeSoft,
          AppColors.orangeDark,
          Icons.shield_outlined,
        ),
      AsyncError() => (
          'Status tidak terbaca — Fallback tersedia',
          AppColors.orangeSoft,
          AppColors.orangeDark,
          Icons.info_outline_rounded,
        ),
      _ => (
          'Memeriksa layanan triase...',
          AppColors.sageSoft,
          AppColors.inkMuted,
          Icons.sync_rounded,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: fg.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TriageResultCard extends StatelessWidget {
  const _TriageResultCard({
    required this.result,
    required this.onBookRecommended,
    required this.onSelectAlternative,
  });

  final AiTriageResultModel result;
  final VoidCallback onBookRecommended;
  final ValueChanged<AiTriageAlternativeModel> onSelectAlternative;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isSos = result.isEmergencyRecommended;
    final (urgencyBg, urgencyFg) = switch (result.urgency) {
      'critical' => (_dangerSoft, _dangerDark),
      'high' => (AppColors.orangeSoft, AppColors.orangeDark),
      'medium' => (AppColors.sageSoft, _sageDark),
      _ => (AppColors.canvas, AppColors.inkMuted),
    };

    return SrkHairlineCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      color: AppColors.white,
      borderColor: isSos ? _danger.withValues(alpha: 0.4) : AppColors.border,
      radius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: urgencyBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  aiUrgencyLabel(result.urgency),
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: urgencyFg,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              if (isSos)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: _dangerSoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'SOS',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: _dangerDark,
                    ),
                  ),
                ),
              const Spacer(),
              Text(
                '${result.confidencePercent}% yakin',
                style: textTheme.labelMedium?.copyWith(
                  color: AppColors.inkMuted,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Rekomendasi Layanan',
            style: textTheme.labelSmall?.copyWith(
              color: AppColors.inkMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            result.recommendedServiceName,
            style: textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Sumber: ${aiSourceLabel(result.source)} (${result.engine})',
            style: textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
          ),
          if (result.needsClarification) ...[
            const SizedBox(height: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.orangeSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.help_outline_rounded,
                    size: 16,
                    color: AppColors.orangeDark,
                  ),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Deskripsi masih cukup umum. Tambahkan detail alat, gejala, atau lokasi ruangan agar rekomendasi lebih tepat.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.orangeDark,
                        height: 1.3,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (result.emergencySignals.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final signal in result.emergencySignals)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: _dangerSoft,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      'Sinyal: $signal',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: _dangerDark,
                      ),
                    ),
                  ),
              ],
            ),
          ],
          if (result.safetyAdvice.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isSos ? _dangerSoft : AppColors.sageSoft,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isSos ? 'Langkah Aman Segera' : 'Saran Keselamatan',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: isSos ? _dangerDark : _sageDark,
                    ),
                  ),
                  const SizedBox(height: 6),
                  for (final advice in result.safetyAdvice) ...[
                    Text(
                      '• $advice',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: isSos ? _dangerDark : _sageDark,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 3),
                  ],
                ],
              ),
            ),
          ],
          if (result.suggestedChecklist.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              'Info yang Sebaiknya Disiapkan',
              style: textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 6),
            for (final item in result.suggestedChecklist)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 2),
                      child: Icon(
                        Icons.check_circle_outline_rounded,
                        size: 15,
                        color: AppColors.sage,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        item,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.inkMuted,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onBookRecommended,
              style: isSos
                  ? FilledButton.styleFrom(backgroundColor: _danger)
                  : null,
              icon: Icon(
                isSos ? Icons.emergency_outlined : Icons.arrow_forward_rounded,
                size: 19,
              ),
              label: Text(
                isSos
                    ? 'Pesan Layanan Darurat Ini'
                    : 'Lanjut Pesan Layanan Ini',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
          if (result.alternatives.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              'Alternatif Terkait',
              style: textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.inkMuted,
              ),
            ),
            const SizedBox(height: 6),
            for (final alt in result.alternatives) ...[
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => onSelectAlternative(alt),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  margin: const EdgeInsets.only(bottom: 6),
                  decoration: BoxDecoration(
                    color: AppColors.canvas,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          alt.serviceName,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: AppColors.inkMuted,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
          if (result.disclaimer.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              result.disclaimer,
              style: textTheme.bodySmall?.copyWith(
                fontSize: 11.5,
                color: AppColors.inkMuted,
                height: 1.35,
              ),
            ),
          ],
        ],
      ),
    );
  }
}