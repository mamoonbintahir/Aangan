# Aangan — Requirements Specification (v0.1)

> Your Animals. Your Space. Your Companion.
> Status: Phase 1 baseline. Concise by design — this is a working spec, not a thesis.

## 1. Scope

Aangan is an Android-first Flutter app for Pakistani bird and livestock keepers, with a Node/Express + MongoDB backend and a React admin panel.

**V1 includes:** phone-OTP auth, onboarding, marketplace (browse/search/filter/post/save/share/report, call + WhatsApp contact), private My Animals collection, Aangan AI assistant (text, Urdu voice push-to-talk, image questions), Smart Space Planner, weather-aware suggestions, user-created reminders + push notifications, profile/settings, admin moderation.

**V1 excludes:** in-app payments, in-app messaging, verified-seller programme, health/breeding records, community features (see §8).

## 2. Actors & roles

| Role | Description | Access |
|---|---|---|
| Guest | Not signed in | Splash, welcome, language, login only |
| User | Verified phone number | All mobile features; only own private data |
| Moderator | Staff | Admin panel: listings, reports, users (suspend) |
| Admin | Staff | Everything incl. categories, breeds, AI config, knowledge sources, staff roles |

## 3. Business rules

- **BR-1** Prohibited/protected wildlife cannot be listed. Client blocks known keywords; backend enforces a server-side blocklist; moderators can remove listings.
- **BR-2** Seller-provided information is labelled "Seller-provided". Nothing is shown as "Verified" unless a real verification process exists (none in V1).
- **BR-3** The AI never invents breed purity, age, vaccination, pedigree, health status or ownership in listings — it only rewrites facts the seller entered.
- **BR-4** The AI never diagnoses definitively or prescribes medication/dosages; urgent symptoms → "contact a veterinarian now".
- **BR-5** My Animals, reminders, AI conversations and saved designs are private to their owner.
- **BR-6** Space Planner output is conceptual guidance, not certified construction plans, and must not claim capacity without species-specific data.
- **BR-7** Reminders are user-created or based on clearly identified guidance; no fabricated care schedules.
- **BR-8** Prices in PKR (whole rupees). Phone numbers stored in E.164 (+92XXXXXXXXXX).
- **BR-9** Permissions (location, mic, camera, photos, notifications) are requested only when the feature needs them; denial always has a fallback.

## 4. Functional requirements

IDs are referenced from the screen checklist and test plan.

### A. Onboarding & authentication
- **FR-A1** Splash → welcome → language (Urdu/English) → phone → OTP → name + city → interests (Birds/Livestock/Both) → optional location.
- **FR-A2** Accept 03XXXXXXXXX, 3XXXXXXXXX, +923XXXXXXXXX; normalise to +92.
- **FR-A3** OTP: 6 digits, resend with 60 s cooldown, clear invalid/expired errors.
- **FR-A4** Session persists across restarts; logout; account deletion (with confirmation) removes user data server-side.
- **FR-A5** Location is optional; manual city selection always available.

### B. Home
- **FR-B1** Greeting, prominent "Ask Aangan AI" card, shortcuts (Market, My Animals, Space Planner, Saved).
- **FR-B2** My Animals preview, upcoming reminders, weather-aware tip (only when relevant), recommended listings filtered by interest and city.

### C. Marketplace
- **FR-C1** Paginated browse; text search (title, breed); filters: group, category, city, price range, listing type (For sale / Wanted); sort newest / price ↑ / price ↓.
- **FR-C2** Listing card: image, title, PKR price, city, category/breed.
- **FR-C3** Detail: photo gallery, title, category, breed, price, city, seller-provided age & quantity, description, seller, call / WhatsApp, save, share, report, block seller.
- **FR-C4** Post flow: group → type → photos (1–6) → details → price, type & city → description (+ AI improve) → preview → publish. Save as draft at any step.
- **FR-C5** My Listings: active / drafts / sold tabs; edit, delete, mark as sold.
- **FR-C6** Reports with reason + optional details; moderation queue in admin.
- **FR-C7** AI Listing Assistant: improve, translate (EN↔UR), suggest category — using seller facts only (BR-3).

### D. My Animals
- **FR-D1** Add individual or group (quantity) with category/type, optional breed, name, photo, age, acquisition date, notes.
- **FR-D2** Image-based cards; profile with details, notes, reminders, "Ask AI about this animal", "Plan housing".
- **FR-D3** Edit/delete; private by default (BR-5).

### E. Aangan AI
- **FR-E1** Text chat (English, Urdu, Roman Urdu, mixed).
- **FR-E2** Push-to-talk Urdu voice: record → STT → LLM → text answer → TTS audio with play/replay/stop; text fallback on failure.
- **FR-E3** Image attachment for animal questions (vision model).
- **FR-E4** Context: species/breed/age (from My Animals when linked), city, weather, season, recent turns, curated knowledge — fetched only when relevant.
- **FR-E5** Conversation list, auto titles, new, delete; private per user.
- **FR-E6** Safety rules BR-4; disclaimer visible in chat.

### F. Smart Space Planner
- **FR-F1** Input: animal type, length, width, optional height, indoor/outdoor, city, optional notes (feet).
- **FR-F2** Output: conceptual layout, zones, ventilation, shade/shelter, weather considerations, welfare notes, improvements.
- **FR-F3** Save, reopen, regenerate, delete designs.

### G. Weather & reminders
- **FR-G1** City weather + 7-day forecast (provider permitting), cached server-side.
- **FR-G2** Weather-aware tips (heat ≥ 38 °C, cold ≤ 5 °C, rain in next 3 days).
- **FR-G3** User-created reminders (once/daily/weekly/monthly), optional link to an animal; push via FCM.
- **FR-G4** Notification preferences: reminders, weather alerts, marketplace updates.

### H. Profile & settings
- **FR-H1** Profile, edit (name, city), My Listings, Saved Listings, Saved Designs, My Animals, Reminders, language, city, notifications, privacy, help, about, logout, delete account.

### I. Admin panel
- **FR-I1** Admin login (separate staff accounts, role-based), dashboard counts, users (suspend/activate), listings (remove/restore), reports queue, categories & breeds, AI configuration (model, system prompt version, safety settings), knowledge sources, feedback.

## 5. Non-functional requirements (measurable)

| ID | Requirement | Target / verification |
|---|---|---|
| NFR-P1 | API latency (excl. AI/weather) | p95 < 500 ms at expected load (k6/autocannon) |
| NFR-P2 | Image upload | Client-side resize ≤ 1600 px, JPEG q≈80; Cloudinary transformations for thumbnails |
| NFR-P3 | Lists | Pagination (20/page), lazy images |
| NFR-S1 | Auth | Firebase ID token verified on every request; RBAC middleware |
| NFR-S2 | Abuse | Rate limits on OTP-adjacent, AI, report and upload endpoints |
| NFR-S3 | Secrets | Server env / secret manager only; none in the APK |
| NFR-S4 | Logging | Never log OTPs, tokens, phone numbers in full, or conversation content |
| NFR-R1 | Availability | 99.5 % monthly backend target |
| NFR-R2 | Degradation | AI/voice/weather failures show fallback UI, never crash |
| NFR-U1 | Accessibility | Touch targets ≥ 48 dp, contrast ≥ 4.5:1 for body text, semantics labels on icon buttons, status never colour-only |
| NFR-U2 | Localisation | Full EN/UR strings, RTL layout in Urdu |
| NFR-C1 | Devices | Android 7.0+ (final minSdk set by plugins), tested on low/mid-range devices |
| NFR-M1 | Maintainability | Feature-first structure, repositories behind interfaces, lint clean |
| NFR-PR1 | Privacy | Data minimisation, deletion workflow, published privacy policy, retention policy (§7) |

## 6. Gaps found in the brief (decisions taken)

1. **Listing type** was undefined → V1 uses *For sale* and *Wanted*.
2. **Protected species list** not provided → seed blocklist in code; admin-managed list in backend (needs legal review of provincial wildlife acts before launch).
3. **Admin authentication** — Firebase phone auth is for users; admin uses email/password staff accounts with role claims (decision for Phase 6).
4. **Units** for Space Planner → feet (common in Pakistan); metres later.
5. **Data retention** not specified → proposal: deleted accounts purged within 30 days; AI conversations kept until user deletes; reports kept 1 year.
6. **Moderation SLA / listing approval** → V1 publishes immediately, post-moderation via reports + keyword checks.
7. **Urdu font** → system font in Phase 2; bundle Noto Nastaliq Urdu before release (licence: OFL).
8. **AI providers** not fixed → kept behind `AiRepository` / backend service interfaces; choose during Phase 5 based on Urdu STT/TTS quality and cost.
9. **Listing expiry** → proposal: auto-expire after 60 days with "renew" action (post-V1).

## 7. Key user journeys

1. **First run:** open app → choose Urdu → enter number → OTP → name + Lahore → "Both" → skip location → Home.
2. **Buy:** Home → Market → search "Beetal" → filter Lahore, Rs 50k–150k → open listing → WhatsApp seller.
3. **Sell:** Market → Post → Livestock → Goats → 3 photos → details → price + city → "Improve with AI" → preview → publish → My Listings → later "Mark as sold".
4. **Care question by voice:** Home → Ask AI → hold mic → speaks Urdu → reads + hears Urdu answer → replay.
5. **Plan housing:** My Animals → "My Lovebirds" → Plan housing → 6×4 ft indoor → result → save.
6. **Reminder:** Animal profile → add reminder "Deworming check" weekly → receives push.
