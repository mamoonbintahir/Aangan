/// Build-time configuration. Values come from `--dart-define`.
///
///   flutter run --dart-define=USE_MOCKS=false --dart-define=API_BASE_URL=https://api.example.com/api/v1
///
/// Never put private API keys here — they belong on the backend.
class AppConfig {
  AppConfig._();

  /// While true, every repository uses the in-memory mock implementation
  /// under `lib/data/mock/`. Phase 4 flips the default to false.
  static const bool useMocks =
      bool.fromEnvironment('USE_MOCKS', defaultValue: true);

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:4000/api/v1',
  );

  /// OTP accepted by the mock auth service only.
  static const String mockOtp = '123456';

  static const String supportEmail = 'support@aangan.app';
  static const String supportWhatsApp = '+923000000000';
  static const String appVersion = '0.1.0';
}
