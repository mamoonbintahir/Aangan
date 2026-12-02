import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../models/breeding.dart';
import '../models/reminder.dart';

/// Text for a scheduled breeding alert, already translated by the caller.
class DueAlertText {
  const DueAlertText({required this.soonTitle, required this.todayTitle, required this.body});
  final String soonTitle;
  final String todayTitle;
  final String body;
}

/// Schedules reminders and expected births/hatches on the phone itself, so
/// alerts work without any paid server or push service.
abstract class LocalNotifications {
  Future<void> init();
  Future<bool> requestPermission();

  /// Replaces every scheduled alert with the given reminders and due dates.
  Future<void> sync({
    required List<Reminder> reminders,
    required List<BreedingRecord> upcoming,
    required DueAlertText Function(BreedingRecord r) dueText,
  });
}

class NoopLocalNotifications implements LocalNotifications {
  @override
  Future<void> init() async {}
  @override
  Future<bool> requestPermission() async => true;
  @override
  Future<void> sync({
    required List<Reminder> reminders,
    required List<BreedingRecord> upcoming,
    required DueAlertText Function(BreedingRecord r) dueText,
  }) async {}
}

class DeviceLocalNotifications implements LocalNotifications {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  static const _reminderChannel = AndroidNotificationDetails(
    'reminders', 'Reminders',
    channelDescription: 'Feeding, cleaning and vaccination reminders',
    importance: Importance.high,
    priority: Priority.high,
  );
  static const _breedingChannel = AndroidNotificationDetails(
    'breeding', 'Births & hatching',
    channelDescription: 'Expected delivery and hatch dates',
    importance: Importance.high,
    priority: Priority.high,
  );

  /// Android keeps at most ~500 alarms per app; stay far below.
  static const _maxScheduled = 120;

  @override
  Future<void> init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Karachi'));
    await _plugin.initialize(
      const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')),
    );
    _ready = true;
  }

  @override
  Future<bool> requestPermission() async {
    await init();
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    return (await android?.requestNotificationsPermission()) ?? true;
  }

  Future<void> _at(int id, String title, String body, DateTime when, AndroidNotificationDetails channel) =>
      _plugin.zonedSchedule(
        id,
        title,
        body,
        tz.TZDateTime.from(when, tz.local),
        NotificationDetails(android: channel),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );

  @override
  Future<void> sync({
    required List<Reminder> reminders,
    required List<BreedingRecord> upcoming,
    required DueAlertText Function(BreedingRecord r) dueText,
  }) async {
    try {
      await init();
      await _plugin.cancelAll();
      final now = DateTime.now();
      var id = 1;

      for (final b in upcoming) {
        final due = b.expectedDate;
        if (due == null || b.status != BreedingStatus.expecting) continue;
        final text = dueText(b);
        final day = DateTime(due.year, due.month, due.day, 9);
        final soon = day.subtract(const Duration(days: 3));
        if (soon.isAfter(now)) await _at(id++, text.soonTitle, text.body, soon, _breedingChannel);
        if (day.isAfter(now)) await _at(id++, text.todayTitle, text.body, day, _breedingChannel);
      }

      // Repeating reminders: schedule the next few occurrences and refresh
      // whenever the app opens (cheap, and works on every Android version).
      for (final r in reminders.where((r) => r.enabled)) {
        var next = r.nextOccurrence(now);
        final count = r.repeat == ReminderRepeat.none ? 1 : (r.repeat == ReminderRepeat.daily ? 14 : 6);
        for (var i = 0; i < count && id <= _maxScheduled; i++) {
          if (next.isAfter(now)) await _at(id++, r.title, '🐾 Aangan', next, _reminderChannel);
          next = r.nextOccurrence(next.add(const Duration(minutes: 1)));
          if (r.repeat == ReminderRepeat.none) break;
        }
      }
    } catch (_) {
      // Notifications are best-effort; never break the app over them.
    }
  }
}
