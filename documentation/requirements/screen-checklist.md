# Aangan — Feature Checklist

✅ implemented and covered by automated tests · 📱 needs a manual check on a real device (requires your Firebase/OpenAI accounts)

| Area | Screens / endpoints | Status |
|---|---|---|
| Onboarding | Splash, welcome, language, phone, OTP (60 s resend), name and city, interests, optional location | ✅ · 📱 real SMS and location |
| Auth | Firebase Phone Auth → backend verifies ID token; logout; account deletion (in-app + web page) | ✅ (dev auth in CI) · 📱 Firebase |
| Home | Greeting, Ask AI (text/voice), shortcuts, weather tip, animals, reminders, recommendations | ✅ |
| Marketplace | Browse, search, filters, sort, pagination, detail, Call/WhatsApp/share, save, report, block | ✅ |
| Post listing | 7 steps, photo upload, drafts, AI improve/translate, protected-species guard, edit, sold, delete | ✅ |
| My Animals | Add/edit/delete with photo, private, notes, reminders, Ask AI about it, plan housing | ✅ |
| AI assistant | Text (EN/UR/Roman Urdu), photo questions, push-to-talk Urdu voice → STT → answer → TTS playback, history, urgent banner | ✅ · 📱 mic and audio |
| Space Planner | Form, AI or rule plan, proportional layout, save, reopen, regenerate | ✅ |
| Weather | City weather, 7-day forecast, tips, AI context, two providers + cache, daily opt-in alerts | ✅ |
| Reminders | User-created, repeat, push delivery job | ✅ · 📱 push |
| Profile & settings | Edit profile, language, city, notifications (synced), privacy, help, about | ✅ |
| Admin panel | Login, dashboard, reports, listings, users, feedback, categories and breeds, AI config, knowledge, blocklist | ✅ |
| Play readiness | App ID `pk.aangan.app`, icon, signed AAB in CI, version code = CI run, permissions at use time, privacy/terms/deletion pages, listing texts, data safety | ✅ · requires your Play account |
