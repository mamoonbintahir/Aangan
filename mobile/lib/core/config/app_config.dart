/// Build-time configuration, passed with `--dart-define` (see README).
///
///   flutter run --dart-define=USE_MOCKS=false \
///     --dart-define=API_BASE_URL=https://aangan-api.onrender.com/api/v1 \
///     --dart-define=FIREBASE_API_KEY=... --dart-define=FIREBASE_APP_ID=... \
///     --dart-define=FIREBASE_MESSAGING_SENDER_ID=... --dart-define=FIREBASE_PROJECT_ID=...
///
/// Firebase client values are public identifiers, not secrets. Private keys
/// (OpenAI, Cloudinary, Firebase Admin) live only on the backend.
class AppConfig {
  AppConfig._();

  /// true  → in-memory demo services, no backend needed.
  /// false → real backend at [apiBaseUrl].
  static const bool useMocks = bool.fromEnvironment('USE_MOCKS', defaultValue: true);

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:4000/api/v1',
  );

  // Firebase (phone auth + push). When empty, the app talks to a backend in
  // AUTH_MODE=dev using "dev:<phone>" tokens and OTP 123456 (local testing only).
  static const String firebaseApiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const String firebaseAppId = String.fromEnvironment('FIREBASE_APP_ID');
  static const String firebaseSenderId = String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
  static const String firebaseProjectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const String firebaseStorageBucket = String.fromEnvironment('FIREBASE_STORAGE_BUCKET');

  static bool get useFirebase => !useMocks && firebaseApiKey.isNotEmpty && firebaseAppId.isNotEmpty;

  /// Local testing against a dev backend without Firebase.
  static bool get useDevAuth => !useMocks && !useFirebase;

  /// OTP accepted by the mock and dev auth modes only.
  static const String mockOtp = '123456';

  static const String supportEmail = String.fromEnvironment('SUPPORT_EMAIL', defaultValue: 'support@aangan.app');
  static const String supportWhatsApp = String.fromEnvironment('SUPPORT_WHATSAPP', defaultValue: '+923000000000');
  static const String privacyPolicyUrl = String.fromEnvironment('PRIVACY_POLICY_URL');
  static const String appVersion = '1.0.0';
}
