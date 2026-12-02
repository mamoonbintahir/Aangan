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
- [ ] Firebase (Spark, free): Google sign-in enabled, SHA-1/SHA-256 (upload + Play app-signing keys) added
- [ ] `GEMINI_API_KEY` set (free key from AI Studio); `/api/v1/ai/status` shows `provider: gemini`
- [ ] cron-job.org: daily `POST /internal/cron/daily` with `x-cron-secret` header returns 200
- [ ] Support email/WhatsApp variables set (no placeholder contacts)
- [ ] Final logo and launcher icon replaced
- [ ] Privacy policy, terms and account-deletion pages open publicly

## Manual test on real devices (low-end + mid-range, Urdu + English)
1. [ ] Fresh install → language → Continue with Google → profile (name, contact number, city) → interests → location allow and deny
2. [ ] Home shows weather tip (if relevant), animals, reminders, recommended listings
3. [ ] Market: search "beetal", filter city + price, sort by price, scroll to load more
4. [ ] Open listing → photos swipe → Call → WhatsApp → Share → Save → Report
5. [ ] Post a listing with 3 photos → AI improve → publish → appears in Market
6. [ ] Try listing "falcon" → blocked
7. [ ] Edit listing → mark as sold → delete; save draft and resume
8. [ ] Add animal without age/sex → blocked with message; add with photo, sex, age → open → Ask AI about it → plan housing → add reminder
8a. [ ] Female goat → Add cross (AI semen, today) → expected delivery ≈ 150 days shown → mark Born with 2 kids + photos → averages update
8b. [ ] Female budgie → Add clutch (5 eggs) → expected hatch ≈ 18 days → Home shows "Expected births & hatching"
8c. [ ] Community: post with photo and shared animal → like, comment, report from a second account, block author → admin removes a post
8d. [ ] Weather screen: season, THI / heat stress and bird advice match the city
9. [ ] AI: typed Urdu question; Roman Urdu question; photo question; urgent symptom shows vet banner
10. [ ] Voice: tap mic, speak Urdu → live words appear → answer in Urdu → read aloud by the phone → stop/replay; deny mic permission → message shown
11. [ ] Space Planner → generate → save → reopen from Saved designs → regenerate
12. [ ] Create a reminder a few minutes ahead → notification arrives with the app closed and phone in airplane mode (scheduled on the device; Android may delay by a few minutes)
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
