import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config/app_config.dart';
import 'api/api_auth_repository.dart';
import 'api/api_client.dart';
import 'api/api_repositories.dart';
import 'mock/mock_ai.dart';
import 'mock/mock_repositories.dart';
import 'mock/mock_social.dart';
import 'repositories/repositories.dart';
import 'services/device_services.dart';
import 'services/local_notifications.dart';
import 'services/voice_services.dart';

/// Overridden in main() with the loaded instance.
final sharedPrefsProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('sharedPrefsProvider must be overridden'),
);

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  if (AppConfig.useMocks) return MockAuthRepository();
  final repo = ApiAuthRepository(baseUrl: AppConfig.apiBaseUrl);
  if (AppConfig.useDevAuth) {
    // Dev mode: restore the "dev:<phone>" identity from the saved session.
    final raw = ref.read(sharedPrefsProvider).getString('session.user');
    if (raw != null) {
      try {
        repo.restoreDevSession((jsonDecode(raw) as Map)['phone'] as String?);
      } catch (_) {
        // Corrupt saved session: user will simply sign in again.
      }
    }
  }
  return repo;
});

/// Authenticated API client (API mode only).
final apiClientProvider = Provider<ApiClient>((ref) {
  final auth = ref.watch(authRepositoryProvider);
  return ApiClient(baseUrl: AppConfig.apiBaseUrl, tokenProvider: auth.idToken);
});

T _pick<T>(Ref ref, T Function() mock, T Function(ApiClient api) real) =>
    AppConfig.useMocks ? mock() : real(ref.watch(apiClientProvider));

final listingRepositoryProvider =
    Provider<ListingRepository>((ref) => _pick(ref, MockListingRepository.new, ApiListingRepository.new));
final animalRepositoryProvider =
    Provider<AnimalRepository>((ref) => _pick(ref, MockAnimalRepository.new, ApiAnimalRepository.new));
final reminderRepositoryProvider =
    Provider<ReminderRepository>((ref) => _pick(ref, MockReminderRepository.new, ApiReminderRepository.new));
final aiRepositoryProvider = Provider<AiRepository>((ref) => _pick(ref, MockAiRepository.new, ApiAiRepository.new));
final plannerRepositoryProvider =
    Provider<PlannerRepository>((ref) => _pick(ref, MockPlannerRepository.new, ApiPlannerRepository.new));
final weatherRepositoryProvider =
    Provider<WeatherRepository>((ref) => _pick(ref, MockWeatherRepository.new, ApiWeatherRepository.new));
final catalogRepositoryProvider =
    Provider<CatalogRepository>((ref) => _pick(ref, MockCatalogRepository.new, ApiCatalogRepository.new));

final breedingRepositoryProvider =
    Provider<BreedingRepository>((ref) => _pick(ref, MockBreedingRepository.new, ApiBreedingRepository.new));
final feedRepositoryProvider = Provider<FeedRepository>((ref) => _pick(ref, MockFeedRepository.new, ApiFeedRepository.new));

/// Push-to-talk input: phone speech recogniser (free) with recording fallback.
final voiceInputFactoryProvider = Provider<VoiceInput Function()>(
  (ref) => AppConfig.useMocks ? FakeVoiceInput.new : () => DeviceVoiceInput(DeviceVoiceRecorder()),
);

/// Text-to-speech on the phone (free). Null in demo mode.
final phoneSpeakerProvider = Provider<PhoneSpeaker?>((ref) => AppConfig.useMocks ? null : PhoneSpeaker());

/// On-device scheduled notifications for reminders and due dates (free, no server).
final localNotificationsProvider = Provider<LocalNotifications>(
  (ref) => AppConfig.useMocks ? NoopLocalNotifications() : DeviceLocalNotifications(),
);

final voiceRecorderFactoryProvider = Provider<VoiceRecorder Function()>(
  (ref) => AppConfig.useMocks ? FakeVoiceRecorder.new : DeviceVoiceRecorder.new,
);
final answerPlayerFactoryProvider = Provider<AnswerPlayer Function()>(
  (ref) => AppConfig.useMocks ? FakeAnswerPlayer.new : DeviceAnswerPlayer.new,
);

final pushServiceProvider = Provider<PushService>((ref) {
  final api = ref.watch(apiClientProvider);
  return PushService((token) => api.post('/me/fcm-token', {'token': token}));
});

final locationServiceProvider = Provider<LocationService>((ref) => LocationService());
