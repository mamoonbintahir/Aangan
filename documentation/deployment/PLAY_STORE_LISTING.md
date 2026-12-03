# Google Play — Store Listing & Policy Answers

## App details

- **App name:** Aangan – Birds & Livestock (30 chars max) · Urdu: آنگن – پرندے اور مویشی
- **Package:** `pk.aangan.app`
- **Category:** Lifestyle (alternative: Shopping)
- **Contact email:** your support email · **Privacy policy:** `https://<api-host>/privacy`

### Short description (80 chars)
- EN: `Buy & sell birds and livestock, track your animals, ask AI in Urdu by voice.`
- UR: `پرندے اور مویشی خریدیں بیچیں، اپنے جانوروں کا ریکارڈ رکھیں، اردو میں AI سے پوچھیں`

### Full description (EN)
```
Aangan is made for people in Pakistan who love and keep birds and livestock — from parrots, lovebirds, finches and pigeons to hens, goats, sheep, cows and buffaloes.

MARKETPLACE
• Browse and search animals by type, breed, city and price
• Post a listing in a few simple steps with photos
• Call or WhatsApp sellers directly — no middleman, no fees
• Save listings, report suspicious ones, block sellers

MY ANIMALS
• Keep a private record of your animals, single or in groups
• Photos, notes and reminders for feeding, cleaning and vet visits

AANGAN AI — IN URDU
• Ask questions about care, feeding, housing and seasonal precautions
• Speak in Urdu and hear the answer in Urdu
• Answers consider your city's weather and your animal
• Recognises urgent symptoms and tells you to contact a vet

SMART SPACE PLANNER
• Enter your space size and get a simple, animal-friendly layout with ventilation, shade and weather tips

WEATHER-AWARE TIPS
• Heat, rain and cold precautions for your city

SAFE & RESPONSIBLE
• Protected wildlife cannot be listed
• Your animals, notes and AI chats are private
• Delete your account any time

AI guidance is general information, not a veterinary diagnosis. For emergencies, contact a qualified veterinarian.
```

### Full description (UR)
```
آنگن پاکستان میں پرندے اور مویشی پالنے والوں کے لیے بنایا گیا ہے — طوطے، لو برڈز، فنچ، کبوتر، مرغیاں، بکریاں، بھیڑ، گائے اور بھینسیں۔

منڈی
• جانور کی قسم، نسل، شہر اور قیمت سے تلاش کریں
• چند آسان مراحل میں تصاویر کے ساتھ اشتہار لگائیں
• فروخت کنندہ کو براہِ راست کال یا واٹس ایپ کریں — کوئی فیس نہیں

میرے جانور
• اپنے جانوروں کا نجی ریکارڈ، تصاویر، نوٹس اور یاددہانیاں

آنگن AI — اردو میں
• دیکھ بھال، خوراک اور رہائش کے بارے میں پوچھیں
• اردو میں بولیں اور اردو میں جواب سنیں
• ہنگامی علامات پر ویٹرنری ڈاکٹر سے رابطے کا مشورہ

اسمارٹ اسپیس پلانر • موسم کے مطابق تجاویز

محفوظ جنگلی جانوروں کا اشتہار ممنوع ہے۔ AI مشورہ عمومی رہنمائی ہے، ویٹرنری تشخیص نہیں۔
```

### Graphics checklist
- App icon 512×512 PNG (no transparency rules: 32-bit PNG allowed)
- Feature graphic 1024×500
- Phone screenshots (min 2, recommended 6): Home, Market, Listing detail, AI chat with voice, Space Planner result, My Animals — capture in Urdu and English
- **Replace the placeholder brand mark** in `mobile/lib/features/onboarding/brand_mark.dart` and the launcher icon (`flutter_launcher_icons` or Android Studio *Image Asset*) before release.

---

## Content rating questionnaire (IARC) — suggested answers
- Category: **All other app types** (utility/marketplace)
- Violence / sexual content / profanity / drugs / gambling: **No**
- User-generated content shared with others: **Yes** (marketplace listings with photos and text) — moderated, reporting available
- Users can interact or exchange contact info: **Yes** (phone/WhatsApp contact from listings)
- Shares user location with other users: **No** (only the city on listings)
- Digital purchases: **No**

## Data safety form
**Does your app collect or share user data?** Yes, collects. **Shared with third parties?** Yes — declare **Messages → Other in-app messages** and **Photos** as *shared* (purpose: App functionality), because AI questions and photos go to the Google Gemini API free tier, where Google may use them to improve its products. Everything else is processed only by service providers on our behalf, which Play does not count as sharing. **Encrypted in transit:** Yes. **Users can request deletion:** Yes (in-app + web URL).

| Data type | Collected | Optional? | Purpose |
|---|---|---|---|
| Personal info → Name | Yes | Required | Account management, App functionality |
| Personal info → Email address | Yes | Required | Account management (Google sign-in) — never shown to other users |
| Personal info → Phone number | Yes | Required | App functionality (buyers contact sellers; shown on listings) |
| Location → Approximate location | Yes | Optional | App functionality (choose nearest city) — only the city is stored |
| Photos and videos → Photos | Yes | Optional | App functionality (listing/animal photos, AI photo questions) |
| Audio → Voice or sound recordings | Yes | Optional | App functionality (voice questions; usually processed on the phone, otherwise transcribed and not stored) |
| Messages → Other in-app messages | Yes | Optional | App functionality (AI assistant conversations) |
| App activity → Other user-generated content | Yes | Optional | App functionality (listings, community posts and comments, animal and breeding records, notes, reminders, reports) |
| App info and performance → Crash logs / Diagnostics | Yes | Required | Analytics/diagnostics (server error logs, no content) |
| Device or other IDs | Yes | Optional | App functionality (push notification token) |

Not collected: financial info, health info (human), contacts, calendar, web history, precise location.

## Permissions declared (and why)
| Permission | Why | When asked |
|---|---|---|
| INTERNET | Talk to the Aangan server | — |
| RECORD_AUDIO | Ask the AI by voice | First tap on the microphone |
| ACCESS_COARSE_LOCATION | Choose nearest city (optional) | Only when tapping "Allow location" |
| POST_NOTIFICATIONS (Android 13+) | Reminders, expected birth/hatch dates and alerts | When the first reminder or breeding record is scheduled |
| RECEIVE_BOOT_COMPLETED | Restore scheduled reminders after the phone restarts | — (no prompt) |
| Camera/photos | Photo picker / camera intents via system UI | When adding a photo (no permission needed for the Android photo picker) |
