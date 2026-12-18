import 'package:core/core.dart';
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
    showMitraSnackBar(context, 'Template Senin–Sabtu (08:00–17:00) diterapkan.');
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
      body = const Center(child: CircularProgressIndicator());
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
            icon: Icons.person_outline,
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
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _saving ? null : () => _openEditor(),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Tambah Slot'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  OutlinedButton(
                    onPressed: _saving ? null : _applyStandardSchedule,
                    child: const Text('Sen–Sab'),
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
                              'Tambahkan slot jam kerja atau gunakan template Senin–Sabtu (08:00–17:00).',
                          actionLabel: 'Isi Template Sen–Sab',
                          onAction: _applyStandardSchedule,
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      itemCount: _slots.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppSpacing.sm),
                      itemBuilder: (context, index) {
                        final slot = _slots[index];
                        return Card(
                          child: ListTile(
                            onTap:
                                _saving ? null : () => _openEditor(index: index),
                            title: Text(
                              indonesianDayLabel(slot.dayOfWeek),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              '${slot.startTime} - ${slot.endTime} WITA',
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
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
                                    Icons.delete_outline,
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
                decoration: const BoxDecoration(
                  color: AppColors.white,
                  border: Border(top: BorderSide(color: AppColors.border)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '${_slots.length}/28 slot jadwal',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.inkMuted,
                          ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    FilledButton(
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
                  ],
                ),
              ),
            ),
          ],
        );
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Jadwal Ketersediaan')),
      body: body,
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
        padding: const EdgeInsets.all(20),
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
                  ),
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var day = 1; day <= 7; day++)
                  ChoiceChip(
                    label: Text(indonesianDayLabel(day)),
                    selected: _dayOfWeek == day,
                    onSelected: (_) => setState(() => _dayOfWeek = day),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickTime(isStart: true),
                    icon: const Icon(Icons.schedule, size: 18),
                    label: Text('Mulai ${_formatTime(_startTime)}'),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickTime(isStart: false),
                    icon: const Icon(Icons.schedule, size: 18),
                    label: Text('Selesai ${_formatTime(_endTime)}'),
                  ),
                ),
              ],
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