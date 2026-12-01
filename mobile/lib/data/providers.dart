import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'mock/mock_ai.dart';
import 'mock/mock_repositories.dart';
import 'repositories/repositories.dart';

/// Overridden in main() with the loaded instance.
final sharedPrefsProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('sharedPrefsProvider must be overridden'),
);

// Phase 4: when AppConfig.useMocks is false, return the API implementations
// here. Screens depend only on the abstract repositories.
final authRepositoryProvider = Provider<AuthRepository>((ref) => MockAuthRepository());
final listingRepositoryProvider = Provider<ListingRepository>((ref) => MockListingRepository());
final animalRepositoryProvider = Provider<AnimalRepository>((ref) => MockAnimalRepository());
final reminderRepositoryProvider = Provider<ReminderRepository>((ref) => MockReminderRepository());
final aiRepositoryProvider = Provider<AiRepository>((ref) => MockAiRepository());
final plannerRepositoryProvider = Provider<PlannerRepository>((ref) => MockPlannerRepository());
final weatherRepositoryProvider = Provider<WeatherRepository>((ref) => MockWeatherRepository());
