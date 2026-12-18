import 'package:core/core.dart';
import 'package:design_system/design_system.dart'
    show
        SrkAmbientBackdrop,
        SrkFadeSlideIn,
        SrkHairlineCard,
        SrkMonogramBadge,
        SrkPressScale;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/mitra_ui_helpers.dart';

class MitraAvailabilityScreen extends ConsumerStatefulWidget {
  const MitraAvailabilityScreen({super.key});

  @override
  ConsumerState<MitraAvailabilityScreen> createState() =>
      _MitraAvailabilityScreenState();
}

class _MitraAvailabilityScreenState
    extends ConsumerState<MitraAvailabilityScreen> {
  final List<MitraAvailabilitySlotModel> _slots = [];
  bool _initialized = false;
  bool _saving = false;

  void _seedFromProfile(MitraProfileModel profile) {
    if (_initialized) return;
    _slots.addAll(profile.availabilities);
    _sortSlots();
    _initialized = true;
  }

  void _sortSlots() {
    _slots.sort((a, b) {
      final dayCompare = a.dayOfWeek.compareTo(b.dayOfWeek);
      if (dayCompare != 0) return dayCompare;
      return a.startTime.compareTo(b.startTime);
    });
  }

  String _dayCode(int dayOfWeek) {
    return switch (dayOfWeek) {
      1 => 'SN',
      2 => 'SL',
      3 => 'RB',
      4 => 'KM',
      5 => 'JM',
      6 => 'SB',
      7 => 'MG',
      _ => indonesianDayLabel(dayOfWeek)
          .substring(0, indonesianDayLabel(dayOfWeek).length.clamp(0, 2))
          .toUpperCase(),
    };
  }

  Future<void> _openEditor({int? index}) async {
    if (index == null && _slots.length >= 28) {
      showMitraSnackBar(
        context,
        'Maksimal 28 slot jadwal ketersediaan.',
        isError: true,
      );
      return;
    }

    final result = await showModalBottomSheet<MitraAvailabilitySlotModel>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _SlotEditorSheet(
        initialSlot: index != null ? _slots[index] : null,
      ),
    );
    if (result == null || !mounted) return;

    setState(() {
      if (index != null) {
        _slots[index] = result;
      } else {
        _slots.add(result);
      }
      _sortSlots();
    });
  }

  void _applyStandardSchedule() {
    setState(() {
      _slots
        ..clear()
        ..addAll([
          for (var day = 1; day <= 6; day++)
            MitraAvailabilitySlotModel(
              dayOfWeek: day,
              startTime: '08:00',
              endTime: '17:00',
              isActive: true,
            ),
        ]);
    });
    showMitraSnackBar(
      context,
      'Template Senin\u2013Sabtu (08:00\u201317:00) diterapkan.',
    );
  }

  Future<void> _save() async {
    if (_slots.length > 28) {
      showMitraSnackBar(
        context,
        'Maksimal 28 slot jadwal ketersediaan.',
        isError: true,
      );
      return;
    }

    setState(() => _saving = true);
    try {
      await ref.read(mitraRepositoryProvider).syncAvailability(_slots);
      ref.invalidate(mitraProfileProvider);
      if (!mounted) return;
      showMitraSnackBar(context, 'Jadwal ketersediaan berhasil disimpan.');
      context.pop();
    } on ApiException catch (e) {
      if (!mounted) return;
      showMitraSnackBar(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(mitraProfileProvider);

    Widget body;
    if (profileAsync is AsyncLoading) {
      body = const Center(
        child: CircularProgressIndicator(
          color: AppColors.sage,
          strokeWidth: 2.5,
        ),
      );
    } else if (profileAsync is AsyncError) {
      final err = profileAsync.error;
      body = Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: MitraErrorRetryCard(
          message:
              err is ApiException ? err.message : 'Gagal memuat profil mitra.',
          onRetry: () => ref.invalidate(mitraProfileProvider),
        ),
      );
    } else {
      final profile = profileAsync.value;
      if (profile == null) {
        body = Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: MitraEmptyStateCard(
            icon: Icons.person_outline_rounded,
            title: 'Profil Mitra Belum Ada',
            message: 'Lengkapi profil mitra di Beranda terlebih dahulu.',
            actionLabel: 'Kembali',
            onAction: () => context.pop(),
          ),
        );
      } else {
        _seedFromProfile(profile);
        body = Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.xs,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: SrkPressScale(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          backgroundColor:
                              AppColors.white.withValues(alpha: 0.92),
                        ),
                        onPressed: _saving ? null : () => _openEditor(),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Tambah Slot'),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  SrkPressScale(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        backgroundColor: AppColors.sageSoft,
                        side: BorderSide(
                          color: AppColors.softSage.withValues(alpha: 0.4),
                        ),
                        minimumSize: const Size(0, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                      ),
                      onPressed: _saving ? null : _applyStandardSchedule,
                      child: const Text('Sen\u2013Sab'),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _slots.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: MitraEmptyStateCard(
                          icon: Icons.calendar_today_outlined,
                          title: 'Belum Ada Jadwal',
                          message:
                              'Tambahkan slot jam kerja atau gunakan template Senin\u2013Sabtu (08:00\u201317:00).',
                          actionLabel: 'Isi Template Sen\u2013Sab',
                          onAction: _applyStandardSchedule,
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        AppSpacing.sm,
                        AppSpacing.md,
                        AppSpacing.lg,
                      ),
                      itemCount: _slots.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppSpacing.sm),
                      itemBuilder: (context, index) {
                        final slot = _slots[index];
                        return SrkFadeSlideIn(
                          delay: Duration(
                            milliseconds: (index.clamp(0, 6)) * 28,
                          ),
                          child: SrkHairlineCard(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            color: AppColors.white.withValues(alpha: 0.96),
                            borderColor: slot.isActive
                                ? AppColors.softSage.withValues(alpha: 0.45)
                                : AppColors.border,
                            radius: 18,
                            onTap: _saving
                                ? null
                                : () => _openEditor(index: index),
                            child: Row(
                              children: [
                                SrkMonogramBadge(
                                  code: _dayCode(slot.dayOfWeek),
                                  size: 40,
                                  backgroundColor: slot.isActive
                                      ? AppColors.sageSoft
                                      : AppColors.canvas,
                                  foregroundColor: slot.isActive
                                      ? AppColors.sageDark
                                      : AppColors.inkMuted,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        indonesianDayLabel(slot.dayOfWeek),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.ink,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${slot.startTime} \u2013 ${slot.endTime} WITA',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: AppColors.inkMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Switch(
                                  value: slot.isActive,
                                  onChanged: _saving
                                      ? null
                                      : (val) => setState(() {
                                            _slots[index] =
                                                MitraAvailabilitySlotModel(
                                              dayOfWeek: slot.dayOfWeek,
                                              startTime: slot.startTime,
                                              endTime: slot.endTime,
                                              isActive: val,
                                            );
                                          }),
                                ),
                                IconButton(
                                  onPressed: _saving
                                      ? null
                                      : () => setState(
                                            () => _slots.removeAt(index),
                                          ),
                                  tooltip: 'Hapus slot',
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    color: AppColors.danger,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.white.withValues(alpha: 0.96),
                  border: const Border(
                    top: BorderSide(color: AppColors.border),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '${_slots.length}/28 slot jadwal',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.inkMuted,
                            fontWeight: FontWeight.w500,
                          ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    SrkPressScale(
                      child: FilledButton(
                        onPressed: _saving ? null : _save,
                        child: _saving
                            ? const SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.white,
                                ),
                              )
                            : const Text('Simpan Jadwal'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      }
    }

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
            'Jadwal Ketersediaan',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        body: body,
      ),
    );
  }
}

class _SlotEditorSheet extends StatefulWidget {
  const _SlotEditorSheet({this.initialSlot});

  final MitraAvailabilitySlotModel? initialSlot;

  @override
  State<_SlotEditorSheet> createState() => _SlotEditorSheetState();
}

class _SlotEditorSheetState extends State<_SlotEditorSheet> {
  late int _dayOfWeek;
  late TimeOfDay _startTime;
  late TimeOfDay _endTime;
  late bool _isActive;
  String? _error;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialSlot;
    _dayOfWeek = initial?.dayOfWeek ?? 1;
    _startTime = _parseTime(initial?.startTime ?? '08:00');
    _endTime = _parseTime(initial?.endTime ?? '17:00');
    _isActive = initial?.isActive ?? true;
  }

  TimeOfDay _parseTime(String raw) {
    final parts = raw.split(':');
    final hour = parts.isNotEmpty ? (int.tryParse(parts[0]) ?? 8) : 8;
    final minute = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
    return TimeOfDay(hour: hour.clamp(0, 23), minute: minute.clamp(0, 59));
  }

  String _formatTime(TimeOfDay t) {
    final hh = t.hour.toString().padLeft(2, '0');
    final mm = t.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  Future<void> _pickTime({required bool isStart}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: isStart ? _startTime : _endTime,
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isStart) {
        _startTime = picked;
      } else {
        _endTime = picked;
      }
      _error = null;
    });
  }

  void _confirm() {
    final startMin = _startTime.hour * 60 + _startTime.minute;
    final endMin = _endTime.hour * 60 + _endTime.minute;
    if (endMin <= startMin) {
      setState(() => _error = 'Jam selesai harus lebih besar dari jam mulai.');
      return;
    }

    Navigator.of(context).pop(
      MitraAvailabilitySlotModel(
        dayOfWeek: _dayOfWeek,
        startTime: _formatTime(_startTime),
        endTime: _formatTime(_endTime),
        isActive: _isActive,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.initialSlot != null
                  ? 'Ubah Slot Jadwal'
                  : 'Tambah Slot Jadwal',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var day = 1; day <= 7; day++)
                  _DayChoicePill(
                    label: indonesianDayLabel(day),
                    selected: _dayOfWeek == day,
                    onTap: () => setState(() => _dayOfWeek = day),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: AppColors.white,
                    ),
                    onPressed: () => _pickTime(isStart: true),
                    icon: const Icon(Icons.schedule_outlined, size: 18),
                    label: Text('Mulai ${_formatTime(_startTime)}'),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: AppColors.white,
                    ),
                    onPressed: () => _pickTime(isStart: false),
                    icon: const Icon(Icons.schedule_outlined, size: 18),
                    label: Text('Selesai ${_formatTime(_endTime)}'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            SrkHairlineCard(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              color: AppColors.white,
              borderColor: AppColors.border,
              radius: 14,
              child: SwitchListTile(
                value: _isActive,
                onChanged: (val) => setState(() => _isActive = val),
                title: const Text(
                  'Slot aktif',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppColors.ink,
                  ),
                ),
                subtitle: const Text(
                  'Nonaktifkan sementara tanpa menghapus jadwal',
                  style: TextStyle(fontSize: 12, color: AppColors.inkMuted),
                ),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                _error!,
                style: const TextStyle(color: AppColors.dangerDark),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            FilledButton(
              onPressed: _confirm,
              child: const Text('Gunakan Slot'),
            ),
          ],
        ),
      ),
    );
  }
}

class _DayChoicePill extends StatelessWidget {
  const _DayChoicePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SrkPressScale(
      child: Material(
        color: selected ? AppColors.sage : AppColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
          side: BorderSide(
            color: selected ? AppColors.sage : AppColors.border,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? AppColors.white : AppColors.inkMuted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
