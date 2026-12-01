# Aangan — Screen-by-Screen Checklist (Phase 2)

Legend: ✅ implemented in code · 🧪 needs on-device verification (`flutter run`) · 🔌 real integration arrives in a later phase

> Phase 2 was written in an environment **without the Flutter SDK** (Flutter downloads were blocked by the network allowlist). Code passed a Dart **syntax** check and an l10n consistency check, but **has not yet been compiled, analysed or run**. Every row is therefore 🧪 until `flutter analyze` and `flutter test` pass on a developer machine.

| # | Screen | File | FR | Status | Notes |
|---|---|---|---|---|---|
| 1 | Splash | `features/onboarding/splash_screen.dart` | A1 | ✅ 🧪 | Placeholder brand mark until final logo |
| 2 | Welcome | `onboarding/welcome_screen.dart` | A1 | ✅ 🧪 | |
| 3 | Language (onboarding + settings) | `onboarding/language_screen.dart` | A1, H1 | ✅ 🧪 | Live switch, RTL |
| 4 | Phone login | `auth/login_screen.dart` | A1–A2 | ✅ 🧪 🔌 | Firebase Phone Auth in Phase 4 |
| 5 | OTP | `auth/otp_screen.dart` | A3 | ✅ 🧪 🔌 | 60 s resend cooldown; demo code 123456 |
| 6 | Profile setup (name, city) | `onboarding/profile_setup_screen.dart` | A1 | ✅ 🧪 | Searchable city sheet |
| 7 | Interests | `onboarding/interest_screen.dart` | A1 | ✅ 🧪 | |
| 8 | Location (optional) | `onboarding/location_screen.dart` | A5 | ✅ 🧪 🔌 | OS permission prompt in Phase 4 |
| 9 | Home | `home/home_screen.dart` | B1–B2 | ✅ 🧪 | Weather tip only when relevant |
| 10 | Market browse + search | `market/market_screen.dart` | C1–C2 | ✅ 🧪 | Debounced search, infinite scroll, sort |
| 11 | Filters | `market/filter_sheet.dart` | C1 | ✅ 🧪 | Group/category/type/price/city |
| 12 | Listing details | `market/listing_detail_screen.dart` | C3 | ✅ 🧪 | Call, WhatsApp, share, save, report, block |
| 13 | Report listing | `market/report_sheet.dart` | C6 | ✅ 🧪 | |
| 14 | Post / edit listing (7 steps) | `market/post_listing_screen.dart` | C4, C7 | ✅ 🧪 | Drafts, restricted-species guard, AI improve/translate |
| 15 | My Listings | `market/my_listings_screen.dart` | C5 | ✅ 🧪 | Active / Drafts / Sold tabs |
| 16 | Saved listings | `market/saved_listings_screen.dart` | C1 | ✅ 🧪 | Optimistic save toggle |
| 17 | My Animals | `my_animals/animals_screen.dart` | D1–D3 | ✅ 🧪 | |
| 18 | Add / edit animal | `my_animals/animal_form_screen.dart` | D1 | ✅ 🧪 | Only category required |
| 19 | Animal profile | `my_animals/animal_detail_screen.dart` | D2 | ✅ 🧪 | Ask AI, plan housing, reminders |
| 20 | AI conversations | `ai/ai_home_screen.dart` | E5 | ✅ 🧪 | Swipe to delete |
| 21 | AI chat + voice | `ai/chat_screen.dart` | E1–E6 | ✅ 🧪 🔌 | Voice & audio simulated; real STT/TTS/LLM Phase 5 |
| 22 | Space Planner form | `planner/planner_screen.dart` | F1 | ✅ 🧪 | |
| 23 | Plan result | `planner/planner_result_screen.dart` | F2–F3 | ✅ 🧪 🔌 | Proportional conceptual layout |
| 24 | Saved designs | `planner/saved_designs_screen.dart` | F3 | ✅ 🧪 | |
| 25 | Reminders + editor | `reminders/reminders_screen.dart` | G3 | ✅ 🧪 🔌 | Push delivery in Phase 4 |
| 26 | Profile | `profile/profile_screen.dart` | H1 | ✅ 🧪 | |
| 27 | Edit profile | `profile/edit_profile_screen.dart` | H1 | ✅ 🧪 | |
| 28 | Notification settings | `profile/notification_settings_screen.dart` | G4 | ✅ 🧪 | Weather/market opt-in |
| 29 | Privacy + delete account | `profile/info_screens.dart` | A4, NFR-PR1 | ✅ 🧪 🔌 | Final policy text before release |
| 30 | Help & About | `profile/info_screens.dart` | H1 | ✅ 🧪 | Support contacts are placeholders |

## Frontend completion criteria (from the brief)

| Criterion | Status |
|---|---|
| Run the Flutter app | ⏳ needs Flutter SDK |
| Resolve compilation errors | ⏳ syntax-clean; type check pending `flutter analyze` |
| Navigation between all screens | ⏳ routes defined; verify on device |
| UI interactions / forms / validation | ⏳ |
| Responsive layouts | ⏳ |
| Urdu + English layouts | ⏳ (all 372 strings translated; RTL via locale) |
| Analyzer + tests | ⏳ 3 test files written (unit + widget), not yet run |
| Visual polish | ⏳ |
