# Aangan · آنگن

**Your Animals. Your Space. Your Companion.**

Aangan is an Android app for people in Pakistan who keep, buy or sell birds and livestock. It has a marketplace, a private animal collection, an Urdu-speaking AI assistant (text and voice), a Smart Space Planner, weather-aware tips and reminders. It comes with a production backend and an admin panel.

| Part | Stack | Folder |
|---|---|---|
| Mobile app | Flutter · Riverpod · GoRouter · Firebase Auth/Messaging | `mobile/` |
| Backend API | Node.js 22 · Express · MongoDB (Mongoose) · Firebase Admin · Google Gemini (free tier; OpenAI optional) · Cloudinary | `backend/` |
| Admin panel | React 18 · Vite | `admin/` |
| Docs | Requirements, architecture, launch guide, Play Store material | `documentation/` |

**➡ To publish: follow [`documentation/deployment/LAUNCH_GUIDE.md`](documentation/deployment/LAUNCH_GUIDE.md).**

## What CI verifies on every push

GitHub Actions (`.github/workflows/ci.yml`):

| Job | What it does |
|---|---|
| Backend | ESLint + 100+ Jest/Supertest tests against a real MongoDB 7 |
| Mobile | `flutter analyze`, unit and widget tests, **signed release AAB and APK** (artifact `aangan-android-release`) |
| End-to-end | Starts the real backend and runs the app's API layer against it (sign-in, marketplace with uploads, animals, reminders, AI, planner, account deletion) |
| Admin | Vitest tests + production build |

Log tails are attached to each check run, and full logs are pushed to `ci-logs-<job>-<sha>` branches. Those branches are safe to delete.

## Repository layout

```
mobile/          Flutter app
  lib/core/        config, l10n (EN/UR, 400 strings), router, theme, widgets
  lib/data/        models, repository interfaces, api/ (real), mock/ (demo), services/ (voice, push, location)
  lib/features/    onboarding, auth, home, market, my_animals, ai, planner, reminders, profile
  test/            unit + widget tests
  integration_api/ end-to-end contract tests (run by CI against the backend)
backend/
  src/routes       REST API (/api/v1), admin API
  src/services     AI (safety prompt, fallback), planner, reminders, catalog
  src/integrations Gemini/OpenAI (llm.js picks), Firebase, Cloudinary, weather (Open-Meteo + MET Norway fallback)
  tests/           Jest integration tests
  public/          privacy policy, terms, account-deletion pages (served at /privacy, /terms, /account-deletion)
  docs/openapi.yaml  API docs (served at /docs)
admin/           React admin panel
scripts/         CI helpers, Android release config, brand asset generator
render.yaml      one-click deploy of API + admin on Render
```

## Run locally

### Backend
```bash
cd backend
cp .env.example .env          # set MONGODB_URI (Atlas or local); AUTH_MODE=dev for local testing
npm install
npm run seed                  # categories + draft knowledge notes
ADMIN_EMAIL=you@example.com ADMIN_PASSWORD='long-password' npm run create-admin
npm run dev                   # http://localhost:4000/health · docs at /docs
npm test                      # needs MongoDB at MONGODB_URI_TEST (default mongodb://127.0.0.1:27017/aangan_test)
```

### Mobile
```bash
cd mobile
flutter create . --org pk.aangan --project-name aangan --platforms android   # generates Gradle files once
bash ../scripts/configure_android.sh                                         # app id pk.aangan.app, minSdk 23, release signing
flutter pub get

flutter run                                   # demo mode: fake data, no backend needed (OTP 123456)

# against a local backend (AUTH_MODE=dev, OTP 123456, emulator → host):
flutter run --dart-define=USE_MOCKS=false --dart-define=API_BASE_URL=http://10.0.2.2:4000/api/v1

# production-like (Google sign-in through Firebase):
flutter run --dart-define=USE_MOCKS=false --dart-define=API_BASE_URL=https://<your-api>/api/v1 \
  --dart-define=FIREBASE_API_KEY=... --dart-define=FIREBASE_APP_ID=... \
  --dart-define=FIREBASE_MESSAGING_SENDER_ID=... --dart-define=FIREBASE_PROJECT_ID=... \
  --dart-define=FIREBASE_STORAGE_BUCKET=...
```

### Admin
```bash
cd admin
cp .env.example .env          # VITE_API_BASE_URL
npm install && npm run dev    # http://localhost:5173
```

## Configuration and secrets

- Server secrets (`MONGODB_URI`, `FIREBASE_SERVICE_ACCOUNT_BASE64`, `OPENAI_API_KEY`, `CLOUDINARY_URL`, `ADMIN_JWT_SECRET`) live only in the host's environment (see `backend/.env.example`).
- The app receives only public values (API URL, Firebase client IDs) via `--dart-define`, which CI sets from GitHub Variables.
- The signing keystore is a GitHub Secret. `.gitignore` blocks `.env`, keystores, `key.properties`, `google-services.json` and service-account files.

## Behaviour without optional services

| Missing | App behaviour |
|---|---|
| `OPENAI_API_KEY` | AI gives basic built-in answers (safety keywords still detected), voice says "not available", planner uses rule-based plans |
| `CLOUDINARY_URL` | Photos stored on the server's disk (fine for development, not for production) |
| Firebase service account | Production refuses to start (`AUTH_MODE=firebase` requires it) |
| Weather provider down | Falls back to MET Norway, then cached data, then a clear "weather unavailable" message |

## Documentation

- [Launch guide (accounts, deploy, signing, Play Console)](documentation/deployment/LAUNCH_GUIDE.md)
- [Play Store listing, data safety, permissions](documentation/deployment/PLAY_STORE_LISTING.md)
- [Release checklist (manual device tests)](documentation/deployment/RELEASE_CHECKLIST.md)
- [Test report](documentation/testing/test-report.md)
- [Requirements](documentation/requirements/requirements-specification.md) · [Architecture](documentation/architecture/architecture.md) · [Design system](documentation/architecture/design-system.md)
