import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/weather.dart';
import '../../data/providers.dart';
import '../auth/session_controller.dart';

final weatherForCityProvider = FutureProvider.family<WeatherInfo, String>((ref, city) {
  return ref.watch(weatherRepositoryProvider).forCity(city);
});

/// Weather for the signed-in user's city (null if no city yet).
final myWeatherProvider = FutureProvider<WeatherInfo?>((ref) async {
  final city = ref.watch(sessionProvider.select((s) => s.user?.city));
  if (city == null) return null;
  return ref.watch(weatherForCityProvider(city).future);
});
