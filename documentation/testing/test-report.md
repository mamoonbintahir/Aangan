# Aangan — Test Report

Every push runs all of the tests below in GitHub Actions (`.github/workflows/ci.yml`). Results for each commit can be read on the commit's check runs or in the `ci-logs-<job>-<sha>` branches.

## Summary (branch `feature/phase1-2-frontend`)

| Suite | Environment | Result |
|---|---|---|
| Backend lint (ESLint) | Node 22 | ✅ 0 problems |
| Backend tests (Jest + Supertest) | Node 22 + **real MongoDB 7** | ✅ 102 / 102 |
| Mobile static analysis (`flutter analyze`) | Flutter stable | ✅ 0 errors, 0 warnings (informational deprecation notices only) |
| Mobile unit + widget tests | Flutter stable | ✅ 26 / 26 |
| **End-to-end contract tests**: the app's real API code against a running backend | Flutter + Node + MongoDB | ✅ 7 / 7 |
| Android release build | Gradle, JDK 21 | ✅ `app-release.aab` + `app-release.apk` |
| Admin tests (Vitest) + production build | Node 22 | ✅ 2 / 2, build OK |

## What the tests cover

### Backend (`backend/tests`)
- **Auth:** missing/invalid tokens; phone normalisation; one user per phone; suspended accounts blocked; role escalation via profile rejected.
- **Profile:** per-field validation errors, hidden private fields, notification preferences, push token registration, feedback.
- **Account deletion:** user and all related data removed.
- **Marketplace:** publish rules (photo required for sale, not for wanted); protected-species blocking in English, Roman Urdu and Urdu; unknown category, price and city validation; private drafts; text search, combined filters, price sort, pagination; recommended listings by interest and city; owner-only edit, sell and delete; sold listings locked; restricted words re-checked on edit; saved listings (idempotent); reports (deduplicated, not your own listing); blocking hides a seller.
- **My Animals and reminders:** CRUD; privacy (other users get 404); reminders linked to animals; past times rejected; the dispatcher sends each reminder exactly once, reschedules repeating ones, removes dead push tokens, respects preferences and disables finished one-off reminders. **Regression tests:** partial updates must not reset other fields.
- **AI:** fallback without a key; urgent-symptom flag; with OpenAI (mocked), checks the safety prompt, city and history are sent and `[URGENT]` is parsed; provider failure falls back; conversations are private; animal context is passed; voice endpoints report "unavailable" without a key and work with one; the listing assistant never adds health, vaccination or pedigree claims.
- **Planner:** rule-based plans never state capacity; AI JSON is validated and sanitised; invalid AI output falls back to rules; saved designs are private.
- **Weather:** Open-Meteo mapping and caching; **MET Norway fallback**; stale cache served when providers are down; clean 503 when there is nothing cached; daily opt-in weather alerts sent once per day.
- **Admin:** login, role permissions (moderator vs admin), stats, reports queue (with listing removal), restore, suspend (hides listings), categories (duplicate key rejected), restricted keyword list enforced, AI config (strict), knowledge CRUD, feedback.
- **Uploads:** real images stored and served; non-images with image names rejected; authentication required.
- **Legal pages:** `/privacy`, `/terms` and `/account-deletion` are public.

### Mobile (`mobile/test`)
- PK phone number formats, validators, PKR (lakh/crore) formatting, relative times.
- Restricted-species matcher, including no false positives ("bowl" vs "owl", "بازار" vs "باز").
- Demo services: search, filter, sort and pagination; urgent detection; listing-assistant honesty; reminder recurrence; weather tips.
- Every English string has an Urdu translation.
- Widget flows: welcome → language → phone validation; signed-in user lands on Home with navigation; Market tab; Urdu renders right-to-left.

### End-to-end (`mobile/integration_api`)
The app's production API code (`ApiAuthRepository`, `ApiListingRepository`, …) running against the real backend:
1. Sign-in (wrong OTP rejected), profile update, notification preferences
2. Catalog loaded from the server
3. Publish a listing with a real **photo upload**; protected species rejected; search, pagination, detail, save/unsave, report, recommended, edit, mark sold, draft
4. Animals with photo (private to the owner); reminders created, disabled and listed
5. AI conversation with a photo, urgent flag, listing assistant, voice "unavailable" without a key
6. Space Planner generate, save, reopen and delete; weather (or a clean error)
7. Account deletion for both users

## Not covered by automated tests (do these manually; see `deployment/RELEASE_CHECKLIST.md`)
- Real SMS delivery through Firebase Phone Auth (needs your Firebase project and SHA fingerprints)
- Real microphone recording, real Urdu speech recognition and real audio playback (needs a device and an OpenAI key)
- Push notification delivery to a device (needs Firebase)
- Location permission on a device
- Visual review on low- and mid-range phones with large font sizes

## Update — free-plan release, breeding records, community feed (Dec 2026)

All four CI jobs green on `feature/phase1-2-frontend`:

| Job | Result |
|---|---|
| Backend (lint + Jest with MongoDB 7) | pass — includes `breeding_feed.test.js`: goat AI insemination → expected date +150 days, budgie clutch +18 days, averages / hatch rate, privacy, feed (post, like, comment, report, block, admin removal), THI/season, Gemini chat/vision/STT (mocked), cron endpoint, account-deletion counters |
| Mobile (flutter analyze, 34 tests, release AAB + APK) | pass — new unit tests for gestation/incubation figures, breeding stats, age, seasons, THI bands and climate-based demo weather |
| End-to-end (real backend ↔ app API code) | pass — breeding records with photo upload and expected dates; community feed end to end; required age/sex on animals |
| Admin (Vitest + Vite build) | pass — new Community posts page, gestation days on categories |

Not testable in CI (verify on a real phone with `RELEASE_CHECKLIST.md`): Google sign-in (needs your Firebase project + SHA fingerprints), Urdu speech recognition / read-aloud (depends on the phone's speech services), scheduled notifications firing with the app closed.
