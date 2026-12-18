import 'package:design_system/design_system.dart'
    show SrkAmbientBackdrop, SrkFadeSlideIn, SrkHairlineCard, SrkPressScale;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

const _dangerSoft = Color(0xFFFDECEA);
const _dangerDark = Color(0xFF7D1914);

class ScanAiPreviewScreen extends StatelessWidget {
  const ScanAiPreviewScreen({super.key});

  @override
  Widget build(BuildContext context) {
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
            'Scan AI',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        body: ListView(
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
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.orangeSoft,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: AppColors.warmOrange.withValues(alpha: 0.7),
                        ),
                      ),
                      child: Text(
                        'PREVIEW \u2014 BELUM AKTIF',
                        style: textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColors.orangeDark,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Pra-Triage Foto Kendala Rumah',
                    style: textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Fitur Scan AI sedang disiapkan untuk tahap lanjut (Phase 5). '
                    'Pada versi ini, aplikasi tidak melakukan analisis foto maupun '
                    'menampilkan skor diagnosis otomatis.',
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppColors.inkMuted,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            SrkFadeSlideIn(
              delay: const Duration(milliseconds: 50),
              child: SrkHairlineCard(
                padding: EdgeInsets.zero,
                color: AppColors.white.withValues(alpha: 0.96),
                borderColor: AppColors.border,
                radius: 24,
                child: Stack(
                  children: [
                    const Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(painter: _ScanViewfinderPainter()),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.xl + 4,
                        horizontal: AppSpacing.lg,
                      ),
                      child: Column(
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            decoration: const BoxDecoration(
                              color: AppColors.sageSoft,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.photo_camera_outlined,
                              size: 32,
                              color: AppColors.sageDark,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            'Kamera & Upload Belum Diaktifkan',
                            textAlign: TextAlign.center,
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            'Pemrosesan gambar akan dijalankan di layanan AI terpisah '
                            'agar tidak mengganggu alur pemesanan teknisi.',
                            textAlign: TextAlign.center,
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.inkMuted,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            SrkFadeSlideIn(
              delay: const Duration(milliseconds: 100),
              child: SrkHairlineCard(
                padding: const EdgeInsets.all(AppSpacing.md),
                color: AppColors.white.withValues(alpha: 0.96),
                borderColor: AppColors.border,
                radius: 20,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Alur Kerja Saat Rilis Nanti',
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    const _PreviewStep(
                      number: '1',
                      title: 'Unggah foto area bermasalah',
                      subtitle: 'Foto disimpan privat dengan akses terkontrol.',
                      isLast: false,
                    ),
                    const _PreviewStep(
                      number: '2',
                      title: 'Ringkasan awal & peringatan keselamatan',
                      subtitle:
                          'Membantu mengenali kategori layanan, bukan vonis teknis.',
                      isLast: false,
                    ),
                    const _PreviewStep(
                      number: '3',
                      title: 'Lanjut ke teknisi terverifikasi',
                      subtitle:
                          'Pemeriksaan akhir tetap dilakukan teknisi di lokasi.',
                      isLast: true,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            SrkFadeSlideIn(
              delay: const Duration(milliseconds: 150),
              child: SrkHairlineCard(
                padding: const EdgeInsets.all(AppSpacing.md),
                color: _dangerSoft,
                borderColor: AppColors.danger.withValues(alpha: 0.45),
                radius: 18,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.health_and_safety_outlined,
                      color: AppColors.danger,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Batasan Keselamatan',
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: _dangerDark,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            'Jangan mengandalkan AI untuk bahaya listrik, bau gas, '
                            'api, kebocoran besar, atau retak struktur berat. '
                            'Utamakan keselamatan dan hubungi layanan darurat.',
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.ink,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            SrkFadeSlideIn(
              delay: const Duration(milliseconds: 195),
              child: SrkPressScale(
                child: FilledButton(
                  onPressed: () => context.go('/home'),
                  child: const Text('Kembali ke Beranda'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScanViewfinderPainter extends CustomPainter {
  const _ScanViewfinderPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.softSage.withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;

    const inset = 16.0;
    const len = 20.0;

    // Top-left
    canvas.drawPath(
      Path()
        ..moveTo(inset, inset + len)
        ..lineTo(inset, inset)
        ..lineTo(inset + len, inset),
      paint,
    );
    // Top-right
    canvas.drawPath(
      Path()
        ..moveTo(size.width - inset - len, inset)
        ..lineTo(size.width - inset, inset)
        ..lineTo(size.width - inset, inset + len),
      paint,
    );
    // Bottom-left
    canvas.drawPath(
      Path()
        ..moveTo(inset, size.height - inset - len)
        ..lineTo(inset, size.height - inset)
        ..lineTo(inset + len, size.height - inset),
      paint,
    );
    // Bottom-right
    canvas.drawPath(
      Path()
        ..moveTo(size.width - inset - len, size.height - inset)
        ..lineTo(size.width - inset, size.height - inset)
        ..lineTo(size.width - inset, size.height - inset - len),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _PreviewStep extends StatelessWidget {
  const _PreviewStep({
    required this.number,
    required this.title,
    required this.subtitle,
    required this.isLast,
  });

  final String number;
  final String title;
  final String subtitle;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 26,
            child: Column(
              children: [
                CircleAvatar(
                  radius: 13,
                  backgroundColor: AppColors.sage,
                  foregroundColor: AppColors.white,
                  child: Text(
                    number,
                    style: textTheme.labelSmall?.copyWith(
                      color: AppColors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 1.5,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: AppColors.border,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm + 2),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
