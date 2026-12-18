import 'dart:typed_data';

import 'package:core/core.dart';
import 'package:design_system/design_system.dart'
    show SrkAmbientBackdrop, SrkFadeSlideIn, SrkHairlineCard;
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/mitra_ui_helpers.dart';

const _docDangerSoft = Color(0xFFFDECEA);
const _docDangerDark = Color(0xFF7D1914);
const _docWarnSoft = Color(0xFFFFF3E0);
const _docWarnDark = Color(0xFF8A4B08);

class MitraDocumentsScreen extends ConsumerStatefulWidget {
  const MitraDocumentsScreen({super.key});

  @override
  ConsumerState<MitraDocumentsScreen> createState() =>
      _MitraDocumentsScreenState();
}

class _MitraDocumentsScreenState extends ConsumerState<MitraDocumentsScreen> {
  bool _uploading = false;
  String? _deletingId;

  Future<void> _refresh() async {
    ref.invalidate(mitraDocumentsProvider);
    try {
      await ref.read(mitraDocumentsProvider.future);
    } catch (_) {}
  }

  Future<void> _openUploadDialog() async {
    final result =
        await showModalBottomSheet<({String type, DateTime? expiresAt})>(
      context: context,
      backgroundColor: AppColors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => const _UploadDocumentSheet(),
    );
    if (result == null || !mounted) return;

    final pickedFiles = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp', 'pdf'],
    );
    if (pickedFiles.isEmpty || !mounted) return;

    final file = pickedFiles.first;
    setState(() => _uploading = true);
    try {
      final bytes = await file.readAsBytes();
      await ref.read(mitraRepositoryProvider).uploadDocument(
            documentType: result.type,
            bytes: bytes,
            filename: file.name,
            expiresAt: result.expiresAt,
          );
      if (!mounted) return;
      ref.invalidate(mitraDocumentsProvider);
      showMitraSnackBar(context, 'Dokumen KYC berhasil diunggah.');
    } on ApiException catch (e) {
      if (!mounted) return;
      showMitraSnackBar(context, e.message, isError: true);
    } catch (_) {
      if (!mounted) return;
      showMitraSnackBar(
        context,
        'Gagal mengunggah dokumen. Pastikan format JPG/PNG/WEBP/PDF (maks 10 MB).',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _confirmDelete(TechnicianDocumentModel doc) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Dokumen?'),
        content: Text('Dokumen "${doc.typeLabel}" akan dihapus permanen.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _docDangerDark),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _deletingId = doc.publicId);
    try {
      await ref.read(mitraRepositoryProvider).deleteDocument(doc.publicId);
      if (!mounted) return;
      ref.invalidate(mitraDocumentsProvider);
      showMitraSnackBar(context, 'Dokumen berhasil dihapus.');
    } on ApiException catch (e) {
      if (!mounted) return;
      showMitraSnackBar(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => _deletingId = null);
    }
  }

  void _openImagePreview(TechnicianDocumentModel doc, Uint8List bytes) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(16),
        child: Stack(
          children: [
            InteractiveViewer(
              minScale: 1,
              maxScale: 4,
              child: AspectRatio(
                aspectRatio: 1,
                child: Image.memory(bytes, fit: BoxFit.contain),
              ),
            ),
            Positioned(
              top: 8,
              left: 12,
              right: 48,
              child: Text(
                doc.typeLabel,
                style: const TextStyle(color: Colors.white, fontSize: 14),
              ),
            ),
            Positioned(
              top: 0,
              right: 0,
              child: IconButton(
                onPressed: () => Navigator.of(ctx).pop(),
                icon: const Icon(Icons.close_rounded, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final docsAsync = ref.watch(mitraDocumentsProvider);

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
            'Dokumen KYC',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          actions: [
            IconButton(
              onPressed: _refresh,
              tooltip: 'Muat ulang',
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: AppColors.sage,
          foregroundColor: AppColors.white,
          onPressed: _uploading ? null : _openUploadDialog,
          icon: _uploading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.white,
                  ),
                )
              : const Icon(Icons.upload_file_rounded),
          label: Text(_uploading ? 'Mengunggah...' : 'Unggah Dokumen'),
        ),
        body: RefreshIndicator(
          color: AppColors.sage,
          backgroundColor: AppColors.white,
          onRefresh: _refresh,
          child: switch (docsAsync) {
            AsyncLoading() => const Center(
                child: CircularProgressIndicator(
                  color: AppColors.sage,
                  strokeWidth: 2.5,
                ),
              ),
            AsyncError(:final error) => ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(AppSpacing.md),
                children: [
                  SrkHairlineCard(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    color: AppColors.white,
                    borderColor: AppColors.border,
                    radius: 18,
                    child: Column(
                      children: [
                        Text(error.toString()),
                        const SizedBox(height: AppSpacing.sm),
                        OutlinedButton(
                          onPressed: _refresh,
                          child: const Text('Coba Lagi'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            AsyncData(value: final docs) => ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.xs,
                  AppSpacing.md,
                  96,
                ),
                children: [
                  SrkFadeSlideIn(
                    child: SrkHairlineCard(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      color: AppColors.white.withValues(alpha: 0.94),
                      borderColor: AppColors.border,
                      radius: 18,
                      child: Text(
                        'Unggah KTP, Selfie + KTP, SKCK, atau sertifikat keahlian (JPG, PNG, WEBP, atau PDF maks 10 MB). Dokumen disimpan privat dan hanya ditinjau admin.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: AppColors.ink.withValues(alpha: 0.78),
                            ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (docs.isEmpty)
                    SrkHairlineCard(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      color: AppColors.white.withValues(alpha: 0.94),
                      borderColor: AppColors.border,
                      radius: 18,
                      child: Column(
                        children: [
                          Icon(
                            Icons.verified_user_outlined,
                            size: 40,
                            color: AppColors.sage.withValues(alpha: 0.7),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          const Text(
                            'Belum ada dokumen KYC yang diunggah.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    )
                  else
                    for (final doc in docs) ...[
                      _DocumentCard(
                        doc: doc,
                        deleting: _deletingId == doc.publicId,
                        onPreviewImage: (bytes) => _openImagePreview(doc, bytes),
                        onDelete: doc.canDelete && _deletingId != doc.publicId
                            ? () => _confirmDelete(doc)
                            : null,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                    ],
                ],
              ),
          },
        ),
      ),
    );
  }
}

class _UploadDocumentSheet extends StatefulWidget {
  const _UploadDocumentSheet();

  @override
  State<_UploadDocumentSheet> createState() => _UploadDocumentSheetState();
}

class _UploadDocumentSheetState extends State<_UploadDocumentSheet> {
  String _selectedType = 'ktp';
  DateTime? _expiresAt;

  String _formatDate(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    return '$d/$m/${dt.year}';
  }

  Future<void> _pickExpiry() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _expiresAt ?? now.add(const Duration(days: 365)),
      firstDate: now.add(const Duration(days: 1)),
      lastDate: DateTime(now.year + 25),
    );
    if (picked != null && mounted) {
      setState(() => _expiresAt = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    const types = ['ktp', 'selfie_ktp', 'certificate', 'skck', 'npwp', 'other'];

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Pilih Jenis Dokumen KYC',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final type in types)
                  ChoiceChip(
                    label: Text(technicianDocumentTypeLabel(type)),
                    selected: _selectedType == type,
                    selectedColor: AppColors.sageSoft,
                    onSelected: (_) => setState(() => _selectedType = type),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            OutlinedButton.icon(
              onPressed: _pickExpiry,
              icon: const Icon(Icons.event_outlined, size: 18),
              label: Text(
                _expiresAt == null
                    ? 'Masa Berlaku (Opsional)'
                    : 'Berlaku hingga: ${_formatDate(_expiresAt!)}',
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.sage,
                padding: const EdgeInsets.symmetric(vertical: 13),
              ),
              onPressed: () => Navigator.of(context).pop(
                (type: _selectedType, expiresAt: _expiresAt),
              ),
              icon: const Icon(Icons.folder_open_rounded),
              label: const Text('Pilih File & Unggah'),
            ),
          ],
        ),
      ),
    );
  }
}

class _DocumentCard extends ConsumerWidget {
  const _DocumentCard({
    required this.doc,
    required this.deleting,
    required this.onPreviewImage,
    this.onDelete,
  });

  final TechnicianDocumentModel doc;
  final bool deleting;
  final void Function(Uint8List bytes) onPreviewImage;
  final VoidCallback? onDelete;

  String _formatDate(DateTime dt) {
    final local = dt.toLocal();
    final d = local.day.toString().padLeft(2, '0');
    final m = local.month.toString().padLeft(2, '0');
    return '$d/$m/${local.year}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (bg, fg) = switch (doc.status) {
      'approved' => (AppColors.sageSoft, AppColors.sage),
      'rejected' => (_docDangerSoft, _docDangerDark),
      _ => (_docWarnSoft, _docWarnDark),
    };

    final imageBytesAsync =
        doc.isImage ? ref.watch(mitraMediaBytesProvider(doc.contentPath)) : null;

    return SrkHairlineCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      color: AppColors.white.withValues(alpha: 0.96),
      borderColor: AppColors.border,
      radius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 58,
                height: 58,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    color: AppColors.canvas,
                    child: doc.isImage
                        ? switch (imageBytesAsync!) {
                            AsyncData(:final value) => InkWell(
                                onTap: () => onPreviewImage(value),
                                child: Image.memory(value, fit: BoxFit.cover),
                              ),
                            AsyncError() => const Icon(
                                Icons.broken_image_outlined,
                                color: Colors.black38,
                              ),
                            _ => const Center(
                                child: SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.sage,
                                  ),
                                ),
                              ),
                          }
                        : const Icon(
                            Icons.picture_as_pdf_outlined,
                            color: _docDangerDark,
                            size: 28,
                          ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      doc.typeLabel,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                    ),
                    const SizedBox(height: 4),
                    MitraStatusBadge(
                      label: doc.statusLabel,
                      backgroundColor: bg,
                      foregroundColor: fg,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${doc.isPdf ? 'PDF' : (doc.mimeType ?? 'File')} • ${formatFileSize(doc.fileSizeBytes)}'
                      '${doc.expiresAt != null ? ' • Exp ${_formatDate(doc.expiresAt!)}' : ''}',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.ink.withValues(alpha: 0.62),
                      ),
                    ),
                  ],
                ),
              ),
              if (deleting)
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: _docDangerDark,
                  ),
                )
              else if (onDelete != null)
                IconButton(
                  tooltip: 'Hapus dokumen',
                  onPressed: onDelete,
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: _docDangerDark,
                  ),
                ),
            ],
          ),
          if (doc.status == 'rejected' &&
              doc.rejectionReason != null &&
              doc.rejectionReason!.trim().isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _docDangerSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'Alasan penolakan: ${doc.rejectionReason}',
                style: const TextStyle(
                  fontSize: 12,
                  color: _docDangerDark,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}