import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_config.dart';
import '../../data/catalog.dart';
import '../../data/models/app_user.dart';
import '../../data/providers.dart';
import '../../data/repositories/repositories.dart';

class SessionState {
  const SessionState({
    required this.languageCode,
    required this.languageChosen,
    this.user,
  });

  final String languageCode;
  final bool languageChosen;
  final AppUser? user;

  bool get isLoggedIn => user != null;
  bool get onboardingDone => user?.onboardingDone ?? false;

  SessionState copyWith({String? languageCode, bool? languageChosen, AppUser? user, bool clearUser = false}) =>
      SessionState(
        languageCode: languageCode ?? this.languageCode,
        languageChosen: languageChosen ?? this.languageChosen,
        user: clearUser ? null : (user ?? this.user),
      );
}

/// Owns language + signed-in user and persists both locally.
/// Phase 4: Firebase Auth becomes the source of truth for the signed-in user.
class SessionController extends Notifier<SessionState> {
  static const _kLang = 'session.lang';
  static const _kUser = 'session.user';

  @override
  SessionState build() {
    final prefs = ref.read(sharedPrefsProvider);
    final lang = prefs.getString(_kLang);
    AppUser? user;
    final raw = prefs.getString(_kUser);
    if (raw != null) {
      try {
        user = AppUser.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {
        prefs.remove(_kUser);
      }
    }
    return SessionState(languageCode: lang ?? 'en', languageChosen: lang != null, user: user);
  }

  Future<void> setLanguage(String code) async {
    await ref.read(sharedPrefsProvider).setString(_kLang, code);
    state = state.copyWith(languageCode: code, languageChosen: true);
    final user = state.user;
    if (user != null && user.language != code && !AppConfig.useMocks) {
      // Best effort: the server uses it for AI replies and notifications.
      try {
        await updateUser(user.copyWith(language: code));
      } catch (_) {
        // Saved locally; will sync with the next profile update.
      }
    }
  }

  Future<void> signIn(AppUser user) async {
    // Keep the language picked during onboarding.
    await _persistUser(user.language == null ? user.copyWith(language: state.languageCode) : user);
    _afterSignIn();
  }

  void _afterSignIn() {
    if (AppConfig.useMocks) return;
    ref.read(pushServiceProvider).registerDevice();
  }

  /// App start (API mode): load the server catalog and refresh the profile.
  /// A suspended/deleted account is signed out.
  Future<void> bootstrap() async {
    if (AppConfig.useMocks) return;
    try {
      Catalog.updateFromServer(await ref.read(catalogRepositoryProvider).categories());
    } catch (_) {
      // Built-in catalog is used offline.
    }
    if (state.user == null) return;
    try {
      final fresh = await ref.read(authRepositoryProvider).fetchCurrentUser();
      if (fresh != null) await _persistUser(fresh);
      _afterSignIn();
    } on AppException catch (e) {
      if (e.code == 'unauthorized' || e.code == 'forbidden') await _clearUser();
    } catch (_) {
      // Offline: keep the saved session.
    }
  }

  Future<void> updateUser(AppUser user) async {
    final saved = await ref.read(authRepositoryProvider).updateProfile(user);
    await _persistUser(saved);
  }

  Future<void> logout() async {
    await ref.read(authRepositoryProvider).logout();
    await _clearUser();
  }

  Future<void> deleteAccount() async {
    await ref.read(authRepositoryProvider).deleteAccount();
    await _clearUser();
  }

  Future<void> _persistUser(AppUser user) async {
    await ref.read(sharedPrefsProvider).setString(_kUser, jsonEncode(user.toJson()));
    state = state.copyWith(user: user);
  }

  Future<void> _clearUser() async {
    await ref.read(sharedPrefsProvider).remove(_kUser);
    state = state.copyWith(clearUser: true);
  }
}

final sessionProvider =
    NotifierProvider<SessionController, SessionState>(SessionController.new);

/// Convenience: current user's language code.
final langProvider = Provider<String>((ref) => ref.watch(sessionProvider).languageCode);
