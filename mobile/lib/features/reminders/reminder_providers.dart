import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/reminder.dart';
import '../../data/providers.dart';

final remindersProvider = FutureProvider<List<Reminder>>((ref) {
  return ref.watch(reminderRepositoryProvider).list();
});

/// Enabled, not-finished reminders ordered by next occurrence.
final upcomingRemindersProvider = Provider<AsyncValue<List<Reminder>>>((ref) {
  final now = DateTime.now();
  return ref.watch(remindersProvider).whenData(
        (list) => list.where((r) => r.enabled && !r.isDone(now)).toList()
          ..sort((a, b) => a.nextOccurrence(now).compareTo(b.nextOccurrence(now))),
      );
});
