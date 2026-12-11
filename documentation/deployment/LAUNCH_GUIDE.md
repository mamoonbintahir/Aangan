# Aangan — Launch Guide (from zero to Google Play, all free plans)

Follow the steps in order. Each step says exactly where to click and what to copy.

**Total cost: $25 one-time** for the Google Play developer account. Google charges this to every
developer and it cannot be avoided. **Everything else below is on a free plan with no card needed**:

| Service | What it does | Free plan |
|---|---|---|
| MongoDB Atlas M0 | database | 512 MB storage |
| Firebase (Spark) | Google sign-in + push notifications | free (we do **not** use SMS OTP, which needs the paid Blaze plan) |
| Cloudinary Free | photos | 25 credits / month |
| Google Gemini API (AI Studio) | AI answers, photo checks, listing help | free tier with daily limits |
| Phone's own speech engine | Urdu voice input and read-aloud | free, on the device |
| Render Free | API + admin panel | 750 hours / month; sleeps after 15 min idle |
| cron-job.org | daily weather alerts, keeps API warm | free |
| Open-Meteo + MET Norway | weather | free, no key |
| Pollinations.ai | AI sample pictures in the Space Planner | free; optional free key removes the rate limit and watermark |

Reminders and expected birth / hatch dates are scheduled **on the phone** (no server cost), so they
work even while the free server sleeps.

You will collect these values along the way — keep them in a private note:

| # | Value | Where it goes |
|---|---|---|
| A | MongoDB connection string | Render → `MONGODB_URI` |
| B | Firebase service account (base64) | Render → `FIREBASE_SERVICE_ACCOUNT_BASE64` |
| C | Firebase app config (apiKey, appId, senderId, projectId, storageBucket) | GitHub → Variables |
| D | Cloudinary URL | Render → `CLOUDINARY_URL` |
| E | Gemini API key | Render → `GEMINI_API_KEY` |
| F | Backend URL (e.g. `https://aangan-api.onrender.com`) | GitHub → Variable `API_BASE_URL` |
| G | Upload keystore + passwords | GitHub → Secrets |
| H | `CRON_SECRET` (Render generates it) | cron-job.org header |

---

## 1. MongoDB Atlas (database) — free

1. Go to <https://www.mongodb.com/cloud/atlas/register> and sign up.
2. **Create a cluster** → choose **M0 Free** → provider **AWS**, region **Mumbai (ap-south-1)** (closest to Pakistan) → *Create*.
3. **Database Access** → *Add New Database User* → username `aangan`, *Autogenerate Secure Password* → copy it → role *Read and write to any database* → *Add User*.
4. **Network Access** → *Add IP Address* → *Allow access from anywhere* (`0.0.0.0/0`) → *Confirm*. (Render uses changing IPs; the password protects the database.)
5. **Database** → *Connect* → *Drivers* → copy the string. Replace `<password>` and add the database name `aangan` before the `?`:
   ```
   mongodb+srv://aangan:YOUR_PASSWORD@cluster0.xxxxx.mongodb.net/aangan?retryWrites=true&w=majority
   ```
   → this is **value A**.

## 2. Firebase (Google sign-in + push notifications) — free Spark plan

1. <https://console.firebase.google.com> → *Add project* → name `Aangan` → Google Analytics optional → *Create*. Stay on the **Spark (free)** plan.
2. **Build → Authentication → Get started → Sign-in method → Google → Enable** → choose a support email → *Save*.
   (Do not enable *Phone*: SMS verification requires the paid Blaze plan.)
3. **Project settings (gear) → General → Your apps → Android icon**:
   - Android package name: **`pk.aangan.app`** (must match exactly)
   - App nickname: Aangan → *Register app*.
   - Download `google-services.json` (you only need it to read the values; **do not commit it**). Open it and copy:
     - `current_key` → **FIREBASE_API_KEY**
     - `mobilesdk_app_id` → **FIREBASE_APP_ID**
     - `project_number` → **FIREBASE_MESSAGING_SENDER_ID**
     - `project_id` → **FIREBASE_PROJECT_ID**
     - `storage_bucket` → **FIREBASE_STORAGE_BUCKET**
     → these are **values C** (public identifiers, not secrets).
4. **SHA fingerprints — required, or Google sign-in fails with an error.** After step 6 (keystore) and after Play App Signing is enabled (step 9):
   *Project settings → Your apps → Android → Add fingerprint* and add:
   - SHA-1 and SHA-256 of your **upload key** (step 6 prints them), and
   - SHA-1 and SHA-256 of the **App signing key** from *Play Console → Test and release → Setup → App signing*.
5. **Project settings → Service accounts → Generate new private key** → downloads a JSON file. Base64-encode it on one line:
   - macOS/Linux: `base64 -w0 aangan-firebase-adminsdk.json` (macOS: `base64 -i aangan-firebase-adminsdk.json | tr -d '\n'`)
   - Windows PowerShell: `[Convert]::ToBase64String([IO.File]::ReadAllBytes("aangan-firebase-adminsdk.json"))`
   → **value B**. Keep the JSON file secret; never commit it.

## 3. Cloudinary (photo storage) — free

1. <https://cloudinary.com/users/register_free> → sign up.
2. Dashboard → **API environment variable** → copy `cloudinary://KEY:SECRET@CLOUD_NAME` → **value D**.

## 4. Google Gemini API key (AI) — free

1. <https://aistudio.google.com/apikey> → sign in with a Google account → **Create API key** → choose (or create) a Google Cloud project → copy the key → **value E**.
2. No billing account is needed. The free tier has per-minute and per-day limits; if they are hit, the app shows a friendly "AI is busy, try again" message and everything else keeps working.
3. On the free tier Google may use prompts to improve its products. The app's privacy policy already says this, and the app tells users not to type personal details into the AI.
   Without this key the app still works, but the AI gives basic built-in answers.

Voice: the app uses the phone's own speech recognition and text-to-speech (free). For Urdu voice,
the phone needs the Urdu language for *Speech Services by Google* (most Android phones have it;
users can add it in *Settings → System → Languages*). If it is missing, the app falls back to typing.

## 5. Deploy the backend + admin panel on Render

1. <https://render.com> → sign up with GitHub → authorise access to the `Aangan` repository.
2. **New → Blueprint** → select the repo → branch with the code → Render reads `render.yaml` and shows two services: `aangan-api` and `aangan-admin`.
3. Fill the secret values it asks for:
   - `MONGODB_URI` = A
   - `FIREBASE_SERVICE_ACCOUNT_BASE64` = B
   - `CLOUDINARY_URL` = D
   - `GEMINI_API_KEY` = E
   - `PUBLIC_BASE_URL` = `https://aangan-api.onrender.com`
   - `CORS_ORIGINS` = the admin URL (fill after first deploy, e.g. `https://aangan-admin.onrender.com`)
   - `VITE_API_BASE_URL` (admin) = `https://aangan-api.onrender.com/api/v1`
   - `SUPPORT_EMAIL` = your support email.
   - `CRON_SECRET` is generated automatically — open *aangan-api → Environment* and copy it → **value H**.
4. *Apply*. When `aangan-api` is live, open `https://aangan-api.onrender.com/health` — you should see `"status":"ok"` and `"db":true`. That URL is **value F**.
5. Check the legal pages (needed for Play): `/privacy`, `/terms`, `/account-deletion` on that URL.
6. **Create your admin login** — Render → `aangan-api` → **Shell**:
   ```bash
   ADMIN_EMAIL=you@example.com ADMIN_PASSWORD='a-long-strong-password' npm run create-admin
   npm run seed
   ```
   Then open the admin URL and sign in.
7. In the admin panel → **AI & safety → Knowledge sources**: review the starter notes (they are drafts), edit with vet-reviewed guidance and *Activate* the ones you trust.

8. **Free scheduled jobs with cron-job.org** (<https://cron-job.org> → free account → *Create cronjob*):
   - **Daily weather alerts:** URL `https://aangan-api.onrender.com/internal/cron/daily`, method **POST**,
     schedule every day at **06:55** (time zone Asia/Karachi), *Advanced → Headers* → `x-cron-secret` = value H.
   - **Keep warm (optional):** URL `https://aangan-api.onrender.com/health`, method GET, every **14 minutes** between 07:00 and 23:59.
     This avoids the ~1 minute wake-up delay during the day while staying inside Render's 750 free hours per month.

> Render Free sleeps after 15 minutes without traffic. The first request after that takes about a minute; the app shows a loading state and retries.
> Reminders and due-date alerts do not depend on the server — they are scheduled on the phone.

## 6. Create the app signing (upload) key — once, keep it forever

Requires Java (comes with Android Studio). In any folder:

```bash
keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```
Choose a strong password and remember it. Then print the fingerprints for Firebase (step 2.4):
```bash
keytool -list -v -keystore upload-keystore.jks -alias upload
```
Base64-encode the keystore for GitHub:
```bash
base64 -w0 upload-keystore.jks > keystore.b64        # Windows: [Convert]::ToBase64String([IO.File]::ReadAllBytes("upload-keystore.jks")) > keystore.b64
```
**Back up `upload-keystore.jks` and its password somewhere safe (not in the repo).** With Play App Signing, a lost upload key can be reset via Google support, but it takes days.

## 7. Configure GitHub so CI builds the real app

Repository → **Settings → Secrets and variables → Actions**.

**Secrets** (tab *Secrets* → *New repository secret*):

| Name | Value |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | contents of `keystore.b64` |
| `ANDROID_KEYSTORE_PASSWORD` | keystore password |
| `ANDROID_KEY_PASSWORD` | key password (same as above if you pressed Enter) |
| `ANDROID_KEY_ALIAS` | `upload` |

**Variables** (tab *Variables* → *New repository variable*):

| Name | Value |
|---|---|
| `API_BASE_URL` | `https://aangan-api.onrender.com/api/v1` (F + `/api/v1`) |
| `FIREBASE_API_KEY` | from C |
| `FIREBASE_APP_ID` | from C |
| `FIREBASE_MESSAGING_SENDER_ID` | from C |
| `FIREBASE_PROJECT_ID` | from C |
| `FIREBASE_STORAGE_BUCKET` | from C |
| `SUPPORT_EMAIL` | your support email |
| `SUPPORT_WHATSAPP` | your support WhatsApp, e.g. `+923001234567` |
| `PRIVACY_POLICY_URL` | `https://aangan-api.onrender.com/privacy` |

Then **Actions → CI → Run workflow** (or push any commit). When the *Mobile* job is green, open the run → **Artifacts → aangan-android-release** → download. Inside:
- `app-release.aab` → upload to Google Play
- `app-release.apk` → install directly on your phone for testing

> Without `API_BASE_URL` CI builds a **demo** app (fake data). Without the keystore secrets the build is debug-signed and Google Play will reject it.

## 8. Test on your phone before Play

1. Copy `app-release.apk` to the phone and open it (allow "install unknown apps").
2. Go through the checklist in [`RELEASE_CHECKLIST.md`](RELEASE_CHECKLIST.md) on a low-end and a mid-range phone, in Urdu and English.

## 9. Google Play Console

1. <https://play.google.com/console/signup> → pay **$25** → complete identity verification (can take a few days).
2. **Create app** → name *Aangan* → default language *Urdu – ur* or *English* → App → Free → accept declarations.
3. **Test and release → Setup → App signing** → use *Google-generated key* (Play App Signing). Copy the app-signing SHA-1/SHA-256 into Firebase (step 2.4).
4. **Grow → Store presence → Main store listing**: paste texts from [`PLAY_STORE_LISTING.md`](PLAY_STORE_LISTING.md), upload icon (512×512), feature graphic (1024×500) and at least 2 phone screenshots.
5. **Policy → App content** — complete every section:
   - Privacy policy: `https://aangan-api.onrender.com/privacy`
   - App access: *All or some functionality is restricted* → reviewers sign in with **any Google account** (explain: "Tap *Continue with Google*"). No test credentials are needed.
   - Ads: *No ads*
   - Content rating: run the questionnaire (category *Utility/Productivity*; user-generated content and user-to-user contact: **Yes**) — see listing doc.
   - Target audience: 18+ (or 13+ excluding children)
   - Data safety: answers in [`PLAY_STORE_LISTING.md`](PLAY_STORE_LISTING.md#data-safety-form)
   - Account deletion: in-app path + URL `https://aangan-api.onrender.com/account-deletion`
   - Government app / financial features / health: No (it does not provide medical services for humans)
6. **Test and release → Testing → Closed testing** → create track → upload `app-release.aab` → add testers (email list or Google Group) → *Start rollout*.
   **New personal developer accounts must run a closed test with at least 12 testers for 14 continuous days** before applying for production.
7. After 14 days: **Production → Create release** → upload the latest AAB → roll out (start with 20% staged rollout).

## 10. Every update afterwards

1. Push code → CI tests and builds automatically (version code = CI run number, always increasing).
2. Download the new AAB → Play Console → *Create new release* on the track → upload → roll out.
3. Backend changes deploy automatically on Render when you push.

## Costs at a glance

| Service | Plan | Cost |
|---|---|---|
| Google Play | developer account | **$25 once (unavoidable)** |
| Render | API Free + admin static Free | free (sleeps after 15 min idle) |
| MongoDB Atlas | M0 | free (512 MB) |
| Firebase | Spark — Google sign-in, push | free |
| Cloudinary | Free | free up to 25 credits/month |
| Gemini API | Free tier | free (rate-limited) |
| cron-job.org | Free | free |
| Voice | phone's built-in speech engine | free |

**When you outgrow free:** upgrade Render to Starter (~$7/month) to stop sleeping, and add billing to Gemini for higher limits. No code changes are needed.
