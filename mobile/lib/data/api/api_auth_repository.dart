import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';

import '../../core/config/app_config.dart';
import '../models/app_user.dart';
import '../repositories/repositories.dart';
import 'api_client.dart';

/// Phone sign-in.
///  - Firebase mode (production): free Google sign-in through Firebase Auth;
///    the Firebase ID token is sent to the backend on every request.
///    (Phone SMS OTP needs Firebase's paid plan, so it is not used.)
///  - Dev mode (no Firebase config): token `dev:<phone>`, OTP 123456 — only
///    accepted by a backend running with AUTH_MODE=dev.
class ApiAuthRepository implements AuthRepository {
  ApiAuthRepository({required String baseUrl}) {
    api = ApiClient(baseUrl: baseUrl, tokenProvider: idToken);
  }

  late final ApiClient api;

  String? _verificationId;
  int? _resendToken;
  String? _devPhone;

  FirebaseAuth get _fb => FirebaseAuth.instance;

  @override
  Future<String?> idToken() async {
    if (AppConfig.useFirebase) return _fb.currentUser?.getIdToken();
    return _devPhone == null ? null : 'dev:$_devPhone';
  }

  /// Restores the dev-mode identity from the saved session.
  void restoreDevSession(String? phone) => _devPhone = phone;

  @override
  Future<String> sendOtp(String phoneE164, {bool resend = false, void Function(AppUser user)? onAutoVerified}) async {
    if (!AppConfig.useFirebase) {
      _devPhone = null;
      _pendingDevPhone = phoneE164;
      return _verificationId = 'dev';
    }
    final completer = Completer<String>();
    await _fb.verifyPhoneNumber(
      phoneNumber: phoneE164,
      timeout: const Duration(seconds: 60),
      forceResendingToken: resend ? _resendToken : null,
      verificationCompleted: (credential) async {
        // Android instant verification / auto-retrieval.
        try {
          await _fb.signInWithCredential(credential);
          final user = await _createSession();
          onAutoVerified?.call(user);
        } catch (_) {
          // The user can still type the code manually.
        }
      },
      verificationFailed: (e) {
        if (!completer.isCompleted) completer.completeError(_mapFirebase(e));
      },
      codeSent: (verificationId, resendToken) {
        _verificationId = verificationId;
        _resendToken = resendToken;
        if (!completer.isCompleted) completer.complete(verificationId);
      },
      codeAutoRetrievalTimeout: (verificationId) => _verificationId = verificationId,
    );
    return completer.future.timeout(const Duration(seconds: 90),
        onTimeout: () => throw const AppException('otp_send', 'Could not send the code'));
  }

  String? _pendingDevPhone;

  @override
  Future<AppUser> signInWithGoogle() async {
    if (!AppConfig.useFirebase) throw const AppException('auth_not_configured');
    try {
      // Opens Google's account chooser (free; no SMS costs).
      await _fb.signInWithProvider(GoogleAuthProvider()..addScope('email'));
    } on FirebaseAuthException catch (e) {
      if (e.code == 'web-context-canceled' || e.code == 'canceled' || e.code == 'popup-closed-by-user') {
        throw const AppException('sign_in_cancelled');
      }
      if (e.code == 'network-request-failed') throw const AppException('network');
      throw AppException('sign_in_failed', e.message);
    }
    return _createSession();
  }

  @override
  Future<AppUser> verifyOtp({required String verificationId, required String code}) async {
    if (!AppConfig.useFirebase) {
      if (code != AppConfig.mockOtp || _pendingDevPhone == null) throw const AppException('invalid_otp');
      _devPhone = _pendingDevPhone;
      return _createSession();
    }
    final id = verificationId.isNotEmpty && verificationId != 'mock-verification' ? verificationId : _verificationId;
    if (id == null) throw const AppException('otp_expired');
    try {
      await _fb.signInWithCredential(PhoneAuthProvider.credential(verificationId: id, smsCode: code));
    } on FirebaseAuthException catch (e) {
      throw _mapFirebase(e);
    }
    return _createSession();
  }

  Future<AppUser> _createSession() async {
    final data = await api.post('/auth/session') as Map<String, dynamic>;
    return AppUser.fromJson((data['user'] as Map).cast<String, dynamic>());
  }

  AppException _mapFirebase(FirebaseAuthException e) => switch (e.code) {
        'invalid-phone-number' => const AppException('invalid_phone'),
        'invalid-verification-code' => const AppException('invalid_otp'),
        'session-expired' || 'code-expired' => const AppException('otp_expired'),
        'too-many-requests' || 'quota-exceeded' => const AppException('too_many_requests'),
        'network-request-failed' => const AppException('network'),
        _ => AppException('otp_send', e.message),
      };

  @override
  Future<AppUser> updateProfile(AppUser user) async {
    final data = await api.patch('/me', {
      if (user.name.trim().length >= 2) 'name': user.name.trim(),
      if (user.phone.isNotEmpty) 'phone': user.phone,
      if (user.city != null) 'city': user.city,
      if (user.interest != null) 'interest': user.interest!.name,
      if (user.language != null) 'language': user.language,
      'onboardingDone': user.onboardingDone,
      'locationAllowed': user.locationAllowed,
    });
    return AppUser.fromJson((data as Map).cast<String, dynamic>());
  }

  @override
  Future<AppUser?> fetchCurrentUser() async {
    if (await idToken() == null) return null;
    final data = await api.get('/me');
    return AppUser.fromJson((data as Map).cast<String, dynamic>());
  }

  @override
  Future<void> updateNotificationPrefs(Map<String, bool> prefs) =>
      api.patch('/me', {'notificationPrefs': prefs});

  @override
  Future<void> logout() async {
    _devPhone = null;
    if (AppConfig.useFirebase) await _fb.signOut();
  }

  @override
  Future<void> deleteAccount() async {
    await api.delete('/me');
    await logout();
  }
}
