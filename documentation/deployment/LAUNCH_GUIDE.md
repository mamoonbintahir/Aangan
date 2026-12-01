# Aangan — Launch Guide (from zero to Google Play)

Follow the steps in order. Each step says exactly where to click and what to copy.
Total cost to start: **$25 one-time** (Google Play) + **~$7/month** (Render Starter) + OpenAI usage.
Everything else has a free tier.

You will collect these values along the way — keep them in a private note:

| # | Value | Where it goes |
|---|---|---|
| A | MongoDB connection string | Render → `MONGODB_URI` |
| B | Firebase service account (base64) | Render → `FIREBASE_SERVICE_ACCOUNT_BASE64` |
| C | Firebase app config (apiKey, appId, senderId, projectId, storageBucket) | GitHub → Variables |
| D | Cloudinary URL | Render → `CLOUDINARY_URL` |
| E | OpenAI API key | Render → `OPENAI_API_KEY` |
| F | Backend URL (e.g. `https://aangan-api.onrender.com`) | GitHub → Variable `API_BASE_URL` |
| G | Upload keystore + passwords | GitHub → Secrets |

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

## 2. Firebase (phone login + push notifications) — free tier

1. <https://console.firebase.google.com> → *Add project* → name `Aangan` → Google Analytics optional → *Create*.
2. **Build → Authentication → Get started → Sign-in method → Phone → Enable → Save.**
   - Optional for testing without SMS cost: *Phone numbers for testing* → add `+92 300 0000000` with code `123456`.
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
4. **SHA fingerprints** (required for phone auth on Android) — after step 6 (keystore) and after Play App Signing is enabled (step 9):
   *Project settings → Your apps → Android → Add fingerprint* and add:
   - SHA-1 and SHA-256 of your **upload key** (step 6 prints them), and
   - SHA-1 and SHA-256 of the **App signing key** from *Play Console → Test and release → Setup → App signing*.
5. **Project settings → Service accounts → Generate new private key** → downloads a JSON file. Base64-encode it on one line:
   - macOS/Linux: `base64 -w0 aangan-firebase-adminsdk.json` (macOS: `base64 -i aangan-firebase-adminsdk.json | tr -d '\n'`)
   - Windows PowerShell: `[Convert]::ToBase64String([IO.File]::ReadAllBytes("aangan-firebase-adminsdk.json"))`
   → **value B**. Keep the JSON file secret; never commit it.
6. Phone auth on real devices also needs **Play Integrity**: *Google Cloud Console → APIs & Services → Enable "Play Integrity API"* for the same project.

## 3. Cloudinary (photo storage) — free

1. <https://cloudinary.com/users/register_free> → sign up.
2. Dashboard → **API environment variable** → copy `cloudinary://KEY:SECRET@CLOUD_NAME` → **value D**.

## 4. OpenAI (AI answers + Urdu voice) — pay per use

1. <https://platform.openai.com> → sign up → *Billing* → add a payment method and a monthly **usage limit** (e.g. $20).
2. *API keys* → *Create new secret key* → copy → **value E**.
   Without this key the app still works, but AI gives basic built-in answers and voice is disabled.

## 5. Deploy the backend + admin panel on Render

1. <https://render.com> → sign up with GitHub → authorise access to the `Aangan` repository.
2. **New → Blueprint** → select the repo → branch with the code → Render reads `render.yaml` and shows two services: `aangan-api` and `aangan-admin`.
3. Fill the secret values it asks for:
   - `MONGODB_URI` = A
   - `FIREBASE_SERVICE_ACCOUNT_BASE64` = B
   - `CLOUDINARY_URL` = D
   - `OPENAI_API_KEY` = E
   - `CORS_ORIGINS` = the admin URL (fill after first deploy, e.g. `https://aangan-admin.onrender.com`)
   - `VITE_API_BASE_URL` (admin) = `https://aangan-api.onrender.com/api/v1`
   - Also add `SUPPORT_EMAIL` = your support email (Environment tab).
4. *Apply*. When `aangan-api` is live, open `https://aangan-api.onrender.com/health` — you should see `"status":"ok"` and `"db":true`. That URL is **value F**.
5. Check the legal pages (needed for Play): `/privacy`, `/terms`, `/account-deletion` on that URL.
6. **Create your admin login** — Render → `aangan-api` → **Shell**:
   ```bash
   ADMIN_EMAIL=you@example.com ADMIN_PASSWORD='a-long-strong-password' npm run create-admin
   npm run seed
   ```
   Then open the admin URL and sign in.
7. In the admin panel → **AI & safety → Knowledge sources**: review the starter notes (they are drafts), edit with vet-reviewed guidance and *Activate* the ones you trust.

> The `starter` plan keeps the API awake so reminders are delivered on time. The free plan sleeps after 15 minutes (first request then takes ~1 minute and reminders may be late) — fine only for testing.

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
   - App access: *All or some functionality is restricted* → provide a test phone number + code (Firebase test number from step 2.2) so reviewers can sign in.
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

| Service | Plan | Approx. cost |
|---|---|---|
| Google Play | developer account | $25 once |
| Render | API Starter + admin static (free) | ~$7 / month |
| MongoDB Atlas | M0 | free (upgrade at ~500 MB data) |
| Firebase | Spark | free; phone SMS beyond free quota are billed (Blaze plan needed for production SMS volume) |
| Cloudinary | Free | free up to 25 credits/month |
| OpenAI | pay-as-you-go | roughly $0.001–0.01 per question; voice adds a little; set a usage limit |
