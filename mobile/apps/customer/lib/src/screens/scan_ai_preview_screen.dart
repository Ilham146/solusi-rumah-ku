import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

class ScanAiPreviewScreen extends StatelessWidget {
  const ScanAiPreviewScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan AI'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          // Label status jujur (Oranye terbatas sebagai badge status)
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs,
              ),
              decoration: BoxDecoration(
                color: AppColors.orangeSoft,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.orangeDark),
              ),
              child: Text(
                'PREVIEW — BELUM AKTIF',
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
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Fitur Scan AI sedang disiapkan untuk tahap lanjut (Phase 5). '
            'Pada versi ini, aplikasi tidak melakukan analisis foto maupun '
            'menampilkan skor diagnosis otomatis.',
            style: textTheme.bodyMedium?.copyWith(color: AppColors.inkMuted),
          ),
          const SizedBox(height: AppSpacing.lg),

          // Placeholder viewfinder yang jujur (non-aktif)
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                vertical: AppSpacing.xl,
                horizontal: AppSpacing.md,
              ),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.sageSoft,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.photo_camera_outlined,
                      size: 36,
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
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Alur yang direncanakan
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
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
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  const _PreviewStep(
                    number: '2',
                    title: 'Ringkasan awal & peringatan keselamatan',
                    subtitle:
                        'Membantu mengenali kategori layanan, bukan vonis teknis.',
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  const _PreviewStep(
                    number: '3',
                    title: 'Lanjut ke teknisi terverifikasi',
                    subtitle: 'Pemeriksaan akhir tetap dilakukan teknisi di lokasi.',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Batasan jujur & peringatan keselamatan
          Card(
            color: const Color(0xFFFDF2F1),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: AppColors.danger),
            ),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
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
                            color: AppColors.danger,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Jangan mengandalkan AI untuk bahaya listrik, bau gas, '
                          'api, kebocoran besar, atau retak struktur berat. '
                          'Utamakan keselamatan dan hubungi layanan darurat.',
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.ink,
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

          FilledButton(
            onPressed: () => context.go('/home'),
            child: const Text('Kembali ke Beranda'),
          ),
        ],
      ),
    );
  }
}

class _PreviewStep extends StatelessWidget {
  const _PreviewStep({
    required this.number,
    required this.title,
    required this.subtitle,
  });

  final String number;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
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
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppColors.ink,
                ),
              ),
              Text(
                subtitle,
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.inkMuted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
