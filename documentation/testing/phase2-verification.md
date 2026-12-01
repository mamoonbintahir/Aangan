# Phase 2 — Verification Report

Date: 2026-12-01 · Branch: `feature/phase1-2-frontend`

## Environment limitation

The build environment used for this phase could not download the Flutter SDK or pub.dev packages (`storage.googleapis.com`, `pub.dev`, `dl.google.com` are blocked by its network allowlist). Therefore **no Flutter compile, `flutter analyze`, `flutter test` or device run has happened yet.** Nothing below should be read as "the app runs".

## Checks that were run

| Check | Tool | Result |
|---|---|---|
| Dart syntax of all 71 `.dart` files (lib + test) | tree-sitter Dart grammar | ✅ 0 syntax errors |
| L10n: duplicate keys in const maps (would be a compile error) | custom script | ✅ none |
| L10n: every key used in code exists in EN and UR | custom script | ✅ 372 / 372 |
| Restricted-species matcher (incl. false positives "bowl"/"owl", "بازار"/"باز") | JS port of the Dart logic | ✅ 11 / 11 cases |
| Deprecated-API scan (`withOpacity`, `MaterialStateProperty`, `WillPopScope`, …) | grep | ✅ none used |

## Tests written (not yet executed)

| File | Covers |
|---|---|
| `mobile/test/unit/validators_test.dart` | PK phone normalisation, form validators, PKR/lakh/crore formatting, relative time |
| `mobile/test/unit/domain_test.dart` | Restricted-species guard, mock search/filter/sort/pagination, urgent-symptom detection, listing assistant never adds health/vaccination claims, reminder recurrence, weather tips, EN/UR completeness |
| `mobile/test/widget_test.dart` | New user → welcome → language → phone validation; signed-in user → Home → Market tab; Urdu renders RTL |

## Next step to close Phase 2

On a machine with Flutter ≥ 3.27:

```bash
cd mobile
flutter create . --org pk.aangan --project-name aangan --platforms android
flutter pub get
flutter analyze
flutter test
flutter run
```

Record the output here, fix any analyzer/test failures, then walk the screen checklist on a low-end and a mid-range Android device in both English and Urdu.
