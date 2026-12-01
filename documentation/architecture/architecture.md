# Aangan — Architecture

## System overview

```
Flutter app (Android) ──HTTPS /api/v1──▶ Node.js + Express (modular monolith) ──▶ MongoDB Atlas
   │  Firebase Auth (phone OTP)              │  verifies Firebase ID tokens
   │  FCM (push)                             ├─▶ LLM / vision API      (server-side keys)
   └─ Cloudinary signed uploads ◀────────────├─▶ Urdu STT / TTS        (server-side keys)
                                             ├─▶ Weather API (+ WeatherCache)
React admin panel ──HTTPS /api/v1/admin─────▶└─▶ FCM Admin SDK, Cloudinary Admin
```

- **Modular monolith**, stateless instances, horizontal scaling behind a load balancer. No microservices in V1.
- All third-party keys live on the server. The app only holds Firebase client config (public by design) and the API base URL.
- Image uploads: backend issues a short-lived Cloudinary signature → app uploads directly → backend stores the public ID.

## Mobile (`mobile/`)

Feature-first, with data access behind repository interfaces so mock services can be swapped for API services in Phase 4 without touching UI.

```
lib/
  main.dart, app.dart            # bootstrap, ProviderScope, MaterialApp.router
  core/
    config/                      # AppConfig (useMocks, apiBaseUrl via --dart-define)
    l10n/                        # AppStrings (en/ur) + context.tr()
    router/                      # GoRouter, auth redirects, bottom-nav shell
    theme/                       # colours, spacing, ThemeData
    utils/                       # formatters (PKR, dates), validators (PK phone…)
    widgets/                     # shared design-system components
  data/
    models/                      # plain immutable models
    repositories/                # abstract interfaces (contract for API layer)
    mock/                        # in-memory mock implementations + seed data
    catalog.dart                 # categories, breeds, cities, restricted keywords
    providers.dart               # Riverpod providers wiring interfaces → impls
  features/
    onboarding/ auth/ shell/ home/ market/ my_animals/ ai/ planner/ reminders/ profile/
```

- **State:** Riverpod (`Notifier`, `FutureProvider`). Business logic in controllers/repositories, not widgets.
- **Navigation:** GoRouter with `StatefulShellRoute` (4 tabs keep their own stacks) and a redirect guard driven by the session.
- **Localisation:** `MaterialApp.locale` switches between `en` and `ur`; Flutter's global delegates give RTL for Urdu automatically.
- **Mocks:** everything under `data/mock/` is demo-only and clearly labelled in UI where the user could mistake it for real output (AI, weather, voice).

## Backend (`backend/`, Phase 3)

```
src/
  app.js, server.js
  config/            # env loading + validation
  middleware/        # auth (Firebase), rbac, validate (zod/joi), rateLimit, errorHandler, requestId
  modules/
    auth/ users/ listings/ animals/ reminders/ saved/ reports/
    ai/ (conversations, voice, listing-assistant) planner/ weather/ notifications/ admin/ catalog/
      each: *.routes.js, *.controller.js, *.service.js, *.model.js, *.schema.js
  integrations/      # llm, stt, tts, vision, weather, cloudinary, fcm — interfaces + providers
  utils/
tests/               # jest + supertest + mongodb-memory-server
docs/openapi.yaml
```

Response envelope: `{ success, data, error: { code, message }, meta: { page, limit, total } }`.

## Data model (MongoDB, summary)

| Collection | Key fields | Indexes |
|---|---|---|
| users | firebaseUid, phone, name, city, interest, lang, role, status, fcmTokens | uid (unique), phone (unique) |
| listings | sellerId, title, categoryId, breed, price, city, type, status, photos[], description, ageText, quantity | status+createdAt, categoryId+city+price, text(title, breed) |
| animals | ownerId, categoryId, breed, name, quantity, ageText, acquiredOn, photo, notes | ownerId |
| reminders | ownerId, animalId?, title, at, repeat, enabled | ownerId+at |
| savedListings | userId, listingId | userId+listingId (unique) |
| savedDesigns | ownerId, input, plan | ownerId+createdAt |
| reports | reporterId, targetType, targetId, reason, details, status | status+createdAt |
| aiConversations | ownerId, title, messages[], animalId? | ownerId+updatedAt |
| aiKnowledge | title, species[], lang, body, source, status | species, text |
| weatherCache | city, data, fetchedAt | city (unique), TTL fetchedAt |
| categories / breeds | group, names (en/ur), active | — |
| notifications | userId, type, payload, sentAt, readAt | userId+sentAt |

## Security

Firebase ID token verified per request → user loaded → RBAC (`user`, `moderator`, `admin`). Ownership checks on every private resource. Helmet, CORS allowlist, rate limits, input validation, Mongo sanitisation, upload type/size limits, no sensitive data in logs.
