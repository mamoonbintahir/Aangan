import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/widgets/app_card.dart';
import '../../data/providers.dart';

class NotificationPrefs {
  const NotificationPrefs({this.reminders = true, this.weather = false, this.market = false});
  final bool reminders;
  final bool weather;
  final bool market;
}

/// Stored locally now; Phase 4 syncs to the user profile on the backend
/// so the server only sends what the user allowed.
class NotificationPrefsController extends Notifier<NotificationPrefs> {
  static const _prefix = 'notif.';

  @override
  NotificationPrefs build() {
    final p = ref.read(sharedPrefsProvider);
    return NotificationPrefs(
      reminders: p.getBool('${_prefix}reminders') ?? true,
      weather: p.getBool('${_prefix}weather') ?? false, // opt-in
      market: p.getBool('${_prefix}market') ?? false, // opt-in
    );
  }

  Future<void> set(String key, bool value) async {
    await ref.read(sharedPrefsProvider).setBool('$_prefix$key', value);
    state = NotificationPrefs(
      reminders: key == 'reminders' ? value : state.reminders,
      weather: key == 'weather' ? value : state.weather,
      market: key == 'market' ? value : state.market,
    );
  }
}

final notificationPrefsProvider =
    NotifierProvider<NotificationPrefsController, NotificationPrefs>(NotificationPrefsController.new);

class NotificationSettingsScreen extends ConsumerWidget {
  const NotificationSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(notificationPrefsProvider);
    final c = ref.read(notificationPrefsProvider.notifier);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('notifications'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                SwitchListTile(
                  title: Text(context.tr('notif_reminders')),
                  subtitle: Text(context.tr('notif_reminders_sub')),
                  value: prefs.reminders,
                  onChanged: (v) => c.set('reminders', v),
                ),
                SwitchListTile(
                  title: Text(context.tr('notif_weather')),
                  subtitle: Text(context.tr('notif_weather_sub')),
                  value: prefs.weather,
                  onChanged: (v) => c.set('weather', v),
                ),
                SwitchListTile(
                  title: Text(context.tr('notif_market')),
                  subtitle: Text(context.tr('notif_market_sub')),
                  value: prefs.market,
                  onChanged: (v) => c.set('market', v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          NoticeBanner(text: context.tr('notif_note')),
        ],
      ),
    );
  }
}
