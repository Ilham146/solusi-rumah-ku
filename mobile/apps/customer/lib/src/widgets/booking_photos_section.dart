import 'dart:typed_data';

import 'package:core/core.dart';
import 'package:design_system/design_system.dart' show SrkHairlineCard;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/app_providers.dart';
import '../theme/app_theme.dart';

const _photoDangerSoft = Color(0xFFFDECEA);
const _photoDangerDark = Color(0xFF7D1914);

class BookingPhotosSection extends ConsumerStatefulWidget {
  const BookingPhotosSection({
    super.key,
    required this.booking,
  });

  final BookingModel booking;

  @override
  ConsumerState<BookingPhotosSection> createState() =>
      _BookingPhotosSectionState();
}

class _BookingPhotosSectionState extends ConsumerState<BookingPhotosSection> {
  final ImagePicker _picker = ImagePicker();
  bool _uploading = false;
  String? _deletingPhotoId;
  String? _updatingConsentPhotoId;

  Future<void> _startUploadFlow() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Tambah Foto Kerusakan',
                style: Theme.of(ctx).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
              ),
              const SizedBox(height: AppSpacing.sm),
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined, color: AppColors.sage),
                title: const Text('Ambil dari Kamera'),
                onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined, color: AppColors.sage),
                title: const Text('Pilih dari Galeri'),
                onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );
    if (source == null || !mounted) return;

    final picked = await _picker.pickImage(
      source: source,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 85,
    );
    if (picked == null || !mounted) return;

    final meta = await _askCaption();
    if (meta == null || !mounted) return;

    setState(() => _uploading = true);
    try {
      final bytes = await picked.readAsBytes();
      await ref.read(bookingRepositoryProvider).uploadPhoto(
            widget.booking.publicId,
            bytes: bytes,
            filename: picked.name,
            photoType: 'problem',
            caption: meta.caption.trim().isEmpty ? null : meta.caption.trim(),
            aiTrainingConsent: meta.aiTrainingConsent,
          );
      if (!mounted) return;
      ref.invalidate(bookingDetailProvider(widget.booking.publicId));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Foto kerusakan berhasil diunggah.')),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal mengunggah foto. Silakan coba lagi.')),
      );
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<({String caption, bool aiTrainingConsent})?> _askCaption() async {
    return showDialog<({String caption, bool aiTrainingConsent})>(
      context: context,
      builder: (_) => const _CustomerUploadMetaDialog(),
    );
  }

  Future<void> _toggleAiConsent(BookingPhotoModel photo) async {
    final nextValue = !photo.aiTrainingConsentGranted;
    setState(() => _updatingConsentPhotoId = photo.publicId);
    try {
      await ref.read(bookingRepositoryProvider).updatePhotoAiConsent(
            widget.booking.publicId,
            photo.publicId,
            isGranted: nextValue,
          );
      if (!mounted) return;
      ref.invalidate(bookingDetailProvider(widget.booking.publicId));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            nextValue
                ? 'Izin pelatihan AI untuk foto diaktifkan.'
                : 'Izin pelatihan AI untuk foto dicabut.',
          ),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) setState(() => _updatingConsentPhotoId = null);
    }
  }

  Future<void> _confirmDelete(BookingPhotoModel photo) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Foto?'),
        content: const Text('Foto ini akan dihapus permanen dari pesanan.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _photoDangerDark),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _deletingPhotoId = photo.publicId);
    try {
      await ref
          .read(bookingRepositoryProvider)
          .deletePhoto(widget.booking.publicId, photo.publicId);
      if (!mounted) return;
      ref.invalidate(bookingDetailProvider(widget.booking.publicId));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Foto berhasil dihapus.')),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) setState(() => _deletingPhotoId = null);
    }
  }

  void _openPreview(BookingPhotoModel photo, Uint8List bytes) {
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
                '${photo.typeLabel}${photo.caption != null && photo.caption!.isNotEmpty ? ' • ${photo.caption}' : ''}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 13),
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
    final textTheme = Theme.of(context).textTheme;
    final photos = widget.booking.photos;

    return SrkHairlineCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      color: AppColors.white.withValues(alpha: 0.96),
      borderColor: AppColors.border,
      radius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Foto Bukti Kerja (${photos.length})',
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
              ),
              if (widget.booking.canUploadProblemPhoto)
                TextButton.icon(
                  onPressed: _uploading ? null : _startUploadFlow,
                  icon: _uploading
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.sage,
                          ),
                        )
                      : const Icon(Icons.add_a_photo_outlined, size: 18),
                  label: Text(_uploading ? 'Mengunggah...' : 'Tambah'),
                  style: TextButton.styleFrom(foregroundColor: AppColors.sage),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          if (photos.isEmpty)
            Text(
              'Belum ada foto pada pesanan ini. Tambahkan foto kerusakan agar teknisi lebih siap.',
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.ink.withValues(alpha: 0.65),
              ),
            )
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: photos.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 0.76,
              ),
              itemBuilder: (context, index) {
                final photo = photos[index];
                final canDelete = !widget.booking.isTerminal &&
                    photo.isUploadedByCustomer &&
                    _deletingPhotoId != photo.publicId;
                final canToggleConsent = photo.isUploadedByCustomer &&
                    _updatingConsentPhotoId != photo.publicId;
                return _CustomerPhotoTile(
                  photo: photo,
                  deleting: _deletingPhotoId == photo.publicId,
                  updatingConsent: _updatingConsentPhotoId == photo.publicId,
                  onTapPreview: (bytes) => _openPreview(photo, bytes),
                  onDelete: canDelete ? () => _confirmDelete(photo) : null,
                  onToggleConsent:
                      canToggleConsent ? () => _toggleAiConsent(photo) : null,
                );
              },
            ),
        ],
      ),
    );
  }
}

class _CustomerPhotoTile extends ConsumerWidget {
  const _CustomerPhotoTile({
    required this.photo,
    required this.deleting,
    required this.updatingConsent,
    required this.onTapPreview,
    this.onDelete,
    this.onToggleConsent,
  });

  final BookingPhotoModel photo;
  final bool deleting;
  final bool updatingConsent;
  final void Function(Uint8List bytes) onTapPreview;
  final VoidCallback? onDelete;
  final VoidCallback? onToggleConsent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bytesAsync = ref.watch(customerMediaBytesProvider(photo.contentPath));

    return Container(
      decoration: BoxDecoration(
        color: AppColors.canvas,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                switch (bytesAsync) {
                  AsyncData(:final value) => InkWell(
                      onTap: () => onTapPreview(value),
                      child: Image.memory(value, fit: BoxFit.cover),
                    ),
                  AsyncError() => const Center(
                      child: Icon(
                        Icons.broken_image_outlined,
                        color: Colors.black38,
                      ),
                    ),
                  _ => const Center(
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.sage,
                        ),
                      ),
                    ),
                },
                Positioned(
                  top: 6,
                  left: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.62),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      photo.typeLabel,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                if (onDelete != null || deleting)
                  Positioned(
                    top: 4,
                    right: 4,
                    child: Material(
                      color: _photoDangerSoft,
                      shape: const CircleBorder(),
                      child: deleting
                          ? const Padding(
                              padding: EdgeInsets.all(6),
                              child: SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: _photoDangerDark,
                                ),
                              ),
                            )
                          : InkWell(
                              customBorder: const CircleBorder(),
                              onTap: onDelete,
                              child: const Padding(
                                padding: EdgeInsets.all(5),
                                child: Icon(
                                  Icons.delete_outline_rounded,
                                  size: 16,
                                  color: _photoDangerDark,
                                ),
                              ),
                            ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Text(
              (photo.caption != null && photo.caption!.isNotEmpty)
                  ? photo.caption!
                  : '${photo.isUploadedByCustomer ? 'Anda' : 'Teknisi'} • ${formatFileSize(photo.fileSizeBytes)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                color: AppColors.ink.withValues(alpha: 0.78),
              ),
            ),
          ),
          if (onToggleConsent != null || updatingConsent)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: updatingConsent ? null : onToggleConsent,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  decoration: BoxDecoration(
                    color: photo.aiTrainingConsentGranted
                        ? AppColors.sageSoft
                        : AppColors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: photo.aiTrainingConsentGranted
                          ? AppColors.sage.withValues(alpha: 0.45)
                          : AppColors.border,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (updatingConsent)
                        const SizedBox(
                          width: 10,
                          height: 10,
                          child: CircularProgressIndicator(
                            strokeWidth: 1.6,
                            color: AppColors.sage,
                          ),
                        )
                      else
                        Icon(
                          photo.aiTrainingConsentGranted
                              ? Icons.verified_user_outlined
                              : Icons.privacy_tip_outlined,
                          size: 12,
                          color: photo.aiTrainingConsentGranted
                              ? AppColors.sage
                              : AppColors.ink.withValues(alpha: 0.6),
                        ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          photo.aiTrainingConsentGranted
                              ? 'Izin AI: Aktif'
                              : 'Izin AI: Off',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: photo.aiTrainingConsentGranted
                                ? AppColors.sage
                                : AppColors.ink.withValues(alpha: 0.68),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CustomerUploadMetaDialog extends StatefulWidget {
  const _CustomerUploadMetaDialog();

  @override
  State<_CustomerUploadMetaDialog> createState() =>
      _CustomerUploadMetaDialogState();
}

class _CustomerUploadMetaDialogState extends State<_CustomerUploadMetaDialog> {
  final _controller = TextEditingController();
  bool _consent = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Catatan Foto (Opsional)'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _controller,
              maxLength: 200,
              maxLines: 2,
              decoration: const InputDecoration(
                hintText: 'Mis. AC menetes di sisi kanan...',
              ),
            ),
            const SizedBox(height: 4),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              controlAffinity: ListTileControlAffinity.leading,
              value: _consent,
              onChanged: (v) => setState(() => _consent = v ?? false),
              title: const Text(
                'Izinkan untuk pelatihan AI (opsional)',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'Default nonaktif. Izin dapat dicabut kapan saja.',
                style: TextStyle(fontSize: 11),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(null),
          child: const Text('Batal'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.sage),
          onPressed: () => Navigator.of(context).pop(
            (caption: _controller.text, aiTrainingConsent: _consent),
          ),
          child: const Text('Unggah'),
        ),
      ],
    );
  }
}