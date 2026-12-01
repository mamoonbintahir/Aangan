# Release Checklist

Tick every line before uploading to a Play track.

## Automated (CI must be green)
- [ ] Backend: lint + all integration tests (real MongoDB)
- [ ] Mobile: `flutter analyze` (0 errors/warnings) + unit & widget tests
- [ ] Admin: tests + production build
- [ ] Release AAB built with `API_BASE_URL` and Firebase variables set (not demo mode)
- [ ] AAB signed with the upload key (keystore secrets present)

## Configuration
- [ ] Render `aangan-api` `/health` → `status: ok`, `db: true`, `services.ai/firebase/cloudinary: true`
- [ ] `NODE_ENV=production`, `AUTH_MODE=firebase` on the server
- [ ] Admin account created; starter knowledge notes reviewed/activated
- [ ] Firebase: Phone auth enabled, SHA-1/SHA-256 (upload + Play app-signing keys) added, Play Integrity API enabled
- [ ] Test phone number configured for Play reviewers
- [ ] OpenAI usage limit set
- [ ] Support email/WhatsApp variables set (no placeholder contacts)
- [ ] Final logo and launcher icon replaced
- [ ] Privacy policy, terms and account-deletion pages open publicly

## Manual test on real devices (low-end + mid-range, Urdu + English)
1. [ ] Fresh install → language → phone number → SMS code → profile → interests → location allow and deny
2. [ ] Home shows weather tip (if relevant), animals, reminders, recommended listings
3. [ ] Market: search "beetal", filter city + price, sort by price, scroll to load more
4. [ ] Open listing → photos swipe → Call → WhatsApp → Share → Save → Report
5. [ ] Post a listing with 3 photos → AI improve → publish → appears in Market
6. [ ] Try listing "falcon" → blocked
7. [ ] Edit listing → mark as sold → delete; save draft and resume
8. [ ] Add animal with photo → open → Ask AI about it → plan housing → add reminder
9. [ ] AI: typed Urdu question; Roman Urdu question; photo question; urgent symptom shows vet banner
10. [ ] Voice: hold mic, speak Urdu → transcript → answer in Urdu → audio plays → stop/replay; deny mic permission → message shown
11. [ ] Space Planner → generate → save → reopen from Saved designs → regenerate
12. [ ] Create a reminder 2 minutes ahead → push notification arrives (app closed)
13. [ ] Notification settings toggles; language switch to Urdu → RTL everywhere
14. [ ] Admin: report shows in queue → remove listing → it disappears in the app
15. [ ] Logout → login again → data still there
16. [ ] Delete account → back to welcome; signing in again starts a new empty account
17. [ ] Airplane mode: friendly error + retry everywhere, no crashes
18. [ ] Large font size (Settings → Display) → no cut-off text

## Play Console
- [ ] Store listing texts and graphics
- [ ] App content: privacy, app access (test login), ads, content rating, target audience, data safety, account deletion URL
- [ ] Closed testing: ≥12 testers for 14 days (new personal accounts)
- [ ] Staged production rollout (e.g. 20%) and monitor crashes/ANRs
