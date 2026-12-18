import 'dart:typed_data';

import 'package:core/core.dart';
import 'package:design_system/design_system.dart' show SrkHairlineCard;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import 'mitra_ui_helpers.dart';

const _mitraPhotoDangerSoft = Color(0xFFFDECEA);
const _mitraPhotoDangerDark = Color(0xFF7D1914);

class MitraBookingPhotosSection extends ConsumerStatefulWidget {
  const MitraBookingPhotosSection({
    super.key,
    required this.booking,
  });

  final MitraBookingModel booking;

  @override
  ConsumerState<MitraBookingPhotosSection> createState() =>
      _MitraBookingPhotosSectionState();
}

class _MitraBookingPhotosSectionState
    extends ConsumerState<MitraBookingPhotosSection> {
  final ImagePicker _picker = ImagePicker();
  bool _uploading = false;
  String? _deletingPhotoId;

  Future<void> _startUploadFlow() async {
    final result = await showModalBottomSheet<({String type, ImageSource source})>(
      context: context,
      backgroundColor: AppColors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => const _MitraPhotoUploadSheet(),
    );
    if (result == null || !mounted) return;

    final picked = await _picker.pickImage(
      source: result.source,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 85,
    );
    if (picked == null || !mounted) return;

    final caption = await _askCaption(result.type);
    if (caption == null || !mounted) return;

    setState(() => _uploading = true);
    try {
      final bytes = await picked.readAsBytes();
      await ref.read(mitraRepositoryProvider).uploadBookingPhoto(
            widget.booking.publicId,
            bytes: bytes,
            filename: picked.name,
            photoType: result.type,
            caption: caption.trim().isEmpty ? null : caption.trim(),
          );
      if (!mounted) return;
      ref.invalidate(mitraBookingDetailProvider(widget.booking.publicId));
      showMitraSnackBar(context, 'Foto bukti kerja berhasil diunggah.');
    } on ApiException catch (e) {
      if (!mounted) return;
      showMitraSnackBar(context, e.message, isError: true);
    } catch (_) {
      if (!mounted) return;
      showMitraSnackBar(
        context,
        'Gagal mengunggah foto. Silakan coba lagi.',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<String?> _askCaption(String photoType) async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Catatan Foto (${bookingPhotoTypeLabel(photoType)})'),
        content: TextField(
          controller: controller,
          maxLength: 200,
          maxLines: 2,
          decoration: const InputDecoration(
            hintText: 'Opsional: kondisi sebelum/sesudah pengerjaan...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(null),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.sage),
            onPressed: () => Navigator.of(ctx).pop(controller.text),
            child: const Text('Unggah'),
          ),
        ],
      ),
    );
    controller.dispose();
    return result;
  }

  Future<void> _confirmDelete(BookingPhotoModel photo) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Foto?'),
        content: const Text('Foto ini akan dihapus permanen dari pekerjaan.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _mitraPhotoDangerDark),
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
          .read(mitraRepositoryProvider)
          .deleteBookingPhoto(widget.booking.publicId, photo.publicId);
      if (!mounted) return;
      ref.invalidate(mitraBookingDetailProvider(widget.booking.publicId));
      showMitraSnackBar(context, 'Foto berhasil dihapus.');
    } on ApiException catch (e) {
      if (!mounted) return;
      showMitraSnackBar(context, e.message, isError: true);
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
    final photos = widget.booking.photos;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: MitraSectionHeader(
                title: 'Foto Bukti Kerja (${photos.length})',
              ),
            ),
            if (widget.booking.canUploadPhotos)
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
                label: Text(_uploading ? 'Mengunggah...' : 'Tambah Foto'),
                style: TextButton.styleFrom(foregroundColor: AppColors.sage),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        SrkHairlineCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          color: AppColors.white.withValues(alpha: 0.96),
          borderColor: AppColors.border,
          radius: 20,
          child: photos.isEmpty
              ? Text(
                  'Belum ada foto. Unggah dokumentasi sebelum, proses, atau sesudah pekerjaan.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.ink.withValues(alpha: 0.65),
                      ),
                )
              : GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: photos.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: 0.86,
                  ),
                  itemBuilder: (context, index) {
                    final photo = photos[index];
                    final canDelete = !widget.booking.isTerminal &&
                        photo.isUploadedByTechnician &&
                        _deletingPhotoId != photo.publicId;
                    return _MitraPhotoTile(
                      photo: photo,
                      deleting: _deletingPhotoId == photo.publicId,
                      onTapPreview: (bytes) => _openPreview(photo, bytes),
                      onDelete: canDelete ? () => _confirmDelete(photo) : null,
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _MitraPhotoUploadSheet extends StatefulWidget {
  const _MitraPhotoUploadSheet();

  @override
  State<_MitraPhotoUploadSheet> createState() => _MitraPhotoUploadSheetState();
}

class _MitraPhotoUploadSheetState extends State<_MitraPhotoUploadSheet> {
  String _selectedType = 'before';

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Tambah Foto Bukti Kerja',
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
                for (final type in const ['before', 'progress', 'after'])
                  ChoiceChip(
                    label: Text(bookingPhotoTypeLabel(type)),
                    selected: _selectedType == type,
                    selectedColor: AppColors.sageSoft,
                    onSelected: (_) => setState(() => _selectedType = type),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined, color: AppColors.sage),
              title: const Text('Ambil dari Kamera'),
              onTap: () => Navigator.of(context).pop(
                (type: _selectedType, source: ImageSource.camera),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined, color: AppColors.sage),
              title: const Text('Pilih dari Galeri'),
              onTap: () => Navigator.of(context).pop(
                (type: _selectedType, source: ImageSource.gallery),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MitraPhotoTile extends ConsumerWidget {
  const _MitraPhotoTile({
    required this.photo,
    required this.deleting,
    required this.onTapPreview,
    this.onDelete,
  });

  final BookingPhotoModel photo;
  final bool deleting;
  final void Function(Uint8List bytes) onTapPreview;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bytesAsync = ref.watch(mitraMediaBytesProvider(photo.contentPath));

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
                      color: _mitraPhotoDangerSoft,
                      shape: const CircleBorder(),
                      child: deleting
                          ? const Padding(
                              padding: EdgeInsets.all(6),
                              child: SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: _mitraPhotoDangerDark,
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
                                  color: _mitraPhotoDangerDark,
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
                  : '${photo.isUploadedByTechnician ? 'Anda' : 'Pelanggan'} • ${formatFileSize(photo.fileSizeBytes)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                color: AppColors.ink.withValues(alpha: 0.78),
              ),
            ),
          ),
        ],
      ),
    );
  }
}