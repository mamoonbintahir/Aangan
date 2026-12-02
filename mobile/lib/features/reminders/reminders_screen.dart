import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/form_widgets.dart';
import '../../core/widgets/state_views.dart';
import '../../data/mock/mock_data.dart';
import '../../data/models/reminder.dart';
import '../../data/providers.dart';
import '../my_animals/animal_providers.dart';
import 'notification_sync.dart';
import 'reminder_providers.dart';

/// User-created reminders only — the app never invents care schedules.
/// Phase 4: scheduled through FCM / local notifications.
class RemindersScreen extends ConsumerWidget {
  const RemindersScreen({super.key, this.animalId});

  final String? animalId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(remindersProvider);
    final now = DateTime.now();
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('reminders'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showReminderSheet(context, ref, animalId: animalId),
        icon: const Icon(Icons.add_alarm),
        label: Text(context.tr('add_reminder')),
      ),
      body: async.when(
        loading: () => const LoadingView(),
        error: (_, __) => ErrorView(onRetry: () => ref.invalidate(remindersProvider)),
        data: (all) {
          final list = animalId == null ? all : all.where((r) => r.animalId == animalId).toList();
          if (list.isEmpty) {
            return EmptyView(
              emoji: '⏰',
              title: context.tr('no_reminders'),
              message: context.tr('no_reminders_sub'),
              actionLabel: context.tr('add_reminder'),
              onAction: () => showReminderSheet(context, ref, animalId: animalId),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (_, i) {
              final r = list[i];
              final done = r.isDone(now);
              return AppCard(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                onTap: () => showReminderSheet(context, ref, existing: r),
                child: ListTile(
                  leading: Icon(done ? Icons.check_circle_outline : Icons.alarm,
                      color: done ? AppColors.textMuted : AppColors.forest),
                  title: Text(r.title,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        decoration: done ? TextDecoration.lineThrough : null,
                      )),
                  subtitle: Text([
                    Fmt.dateTime(r.nextOccurrence(now)),
                    context.tr('repeat_${r.repeat.name}'),
                  ].join(' · ')),
                  trailing: Switch(
                    value: r.enabled,
                    onChanged: done
                        ? null
                        : (v) async {
                            await ref.read(reminderRepositoryProvider).save(r.copyWith(enabled: v));
                            syncLocalNotifications(ref);
                            ref.invalidate(remindersProvider);
                          },
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

Future<void> showReminderSheet(BuildContext context, WidgetRef ref, {Reminder? existing, String? animalId}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _ReminderSheet(existing: existing, animalId: animalId ?? existing?.animalId),
  );
}

class _ReminderSheet extends ConsumerStatefulWidget {
  const _ReminderSheet({this.existing, this.animalId});
  final Reminder? existing;
  final String? animalId;

  @override
  ConsumerState<_ReminderSheet> createState() => _ReminderSheetState();
}

class _ReminderSheetState extends ConsumerState<_ReminderSheet> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.existing?.title ?? '');
  late DateTime _at = widget.existing?.at ?? DateTime.now().add(const Duration(hours: 1));
  late ReminderRepeat _repeat = widget.existing?.repeat ?? ReminderRepeat.none;
  late String? _animalId = widget.animalId;
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _pickDateTime() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _at.isBefore(now) ? now : _at,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 2),
    );
    if (d == null || !mounted) return;
    final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_at));
    if (t == null) return;
    setState(() => _at = DateTime(d.year, d.month, d.day, t.hour, t.minute));
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_repeat == ReminderRepeat.none && _at.isBefore(DateTime.now())) {
      showSnack(context, context.tr('v_future_time'), error: true);
      return;
    }
    setState(() => _saving = true);
    final r = Reminder(
      id: widget.existing?.id ?? MockIds.next('r'),
      title: _title.text.trim(),
      at: _at,
      repeat: _repeat,
      animalId: _animalId,
      enabled: widget.existing?.enabled ?? true,
    );
    try {
      await ref.read(reminderRepositoryProvider).save(r);
      syncLocalNotifications(ref);
      ref.invalidate(remindersProvider);
      // Ask for notification permission now that the user wants a reminder.
      final allowed = await ref.read(pushServiceProvider).requestPermission();
      if (!mounted) return;
      Navigator.of(context).pop();
      if (!allowed) showSnack(context, context.tr('notif_permission_denied'), error: true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showSnack(context, context.trError(e), error: true);
      }
    }
  }

  Future<void> _delete() async {
    await ref.read(reminderRepositoryProvider).delete(widget.existing!.id);
    syncLocalNotifications(ref);
    ref.invalidate(remindersProvider);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final animals = ref.watch(animalsProvider).valueOrNull ?? const [];
    final lang = context.lang;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.tr(widget.existing == null ? 'add_reminder' : 'edit_reminder'),
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 16),
              AppTextField(
                label: context.tr('reminder_title'),
                controller: _title,
                hint: context.tr('reminder_title_hint'),
                validatorKey: Validators.shortText,
                maxLength: 60,
              ),
              const SizedBox(height: 8),
              Text(context.tr('when'), style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _pickDateTime,
                icon: const Icon(Icons.event),
                label: Text(Fmt.dateTime(_at)),
              ),
              const SizedBox(height: 16),
              Text(context.tr('repeat'), style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final rep in ReminderRepeat.values)
                    ChoiceChip(
                      label: Text(context.tr('repeat_${rep.name}')),
                      selected: _repeat == rep,
                      onSelected: (_) => setState(() => _repeat = rep),
                    ),
                ],
              ),
              if (animals.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(context.tr('for_animal_optional'), style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final a in animals)
                      ChoiceChip(
                        label: Text('${a.category.emoji} ${a.displayName(lang)}'),
                        selected: _animalId == a.id,
                        onSelected: (sel) => setState(() => _animalId = sel ? a.id : null),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 20),
              AppButton(label: context.tr('save'), loading: _saving, onPressed: _save),
              if (widget.existing != null)
                AppButton(
                  label: context.tr('delete'),
                  variant: AppButtonVariant.text,
                  onPressed: _delete,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
