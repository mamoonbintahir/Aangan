import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/app_user.dart';
import '../../data/providers.dart';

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
  }

  Future<void> signIn(AppUser user) => _persistUser(user);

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
