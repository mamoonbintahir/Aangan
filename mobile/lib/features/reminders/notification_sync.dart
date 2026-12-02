import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/animal.dart';
import '../../data/models/breeding.dart';
import '../../data/providers.dart';
import '../../data/services/local_notifications.dart';
import '../auth/session_controller.dart';
import '../my_animals/animal_providers.dart';

/// Re-schedules on-device alerts for reminders and expected births/hatches.
/// Cheap; called on app start and after any change. Never throws.
Future<void> syncLocalNotifications(WidgetRef ref) async {
  try {
    final lang = ref.read(langProvider);
    final notifications = ref.read(localNotificationsProvider);
    final reminders = await ref.read(reminderRepositoryProvider).list();
    final upcoming = await ref.read(breedingRepositoryProvider).upcoming();
    if (reminders.any((r) => r.enabled) || upcoming.isNotEmpty) {
      await notifications.requestPermission();
    }
    List<Animal> animals = const [];
    try {
      animals = await ref.read(animalsProvider.future);
    } catch (_) {}
    String nameOf(String id) {
      for (final a in animals) {
        if (a.id == id) return a.displayName(lang);
      }
      return '';
    }

    String t(String k) => AppStrings.of(lang, k);
    await notifications.sync(
      reminders: reminders,
      upcoming: upcoming,
      dueText: (BreedingRecord r) {
        final clutch = r.kind.name == 'clutch';
        final name = nameOf(r.animalId);
        return DueAlertText(
          soonTitle: t(clutch ? 'notif_hatch_soon' : 'notif_delivery_soon').replaceAll('{name}', name),
          todayTitle: t(clutch ? 'notif_hatch_today' : 'notif_delivery_today').replaceAll('{name}', name),
          body: t('notif_due_body').replaceAll('{date}', Fmt.date(r.expectedDate!)),
        );
      },
    );
  } catch (_) {
    // best-effort
  }
}
