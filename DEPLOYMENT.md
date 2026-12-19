# TradeLink — Production deployment checklist

Work through the sections in order. Items marked **(you)** need your own accounts or
secrets and cannot be automated from the repository.

## 1. Firebase (Auth + Firestore)

1. **(you)** Firebase Console → project `mad-auth-lab-03` → Authentication → enable
   **Email/Password**.
2. **(you)** Firestore Database → create the database in production mode (pick the
   region closest to your users, e.g. `asia-south1`).
3. Install the CLI and deploy rules and indexes:
   ```powershell
   npm install -g firebase-tools
   firebase login
   firebase deploy --only firestore:rules,firestore:indexes
   ```
4. **(you)** Authentication → Settings → Authorized domains: keep only domains you own.
5. **(you)** Google Cloud Console → APIs & Services → Credentials → restrict the Android
   API key to package `com.tradelink.tradelink` + your release SHA-1.

## 2. Supabase (Storage, audit trail, reference data)

1. **(you)** Create a project at supabase.com (same region as Firestore).
2. Authentication → Sign In / Providers → **Third-party auth → Add Firebase**, project id
   `mad-auth-lab-03`. Supabase recommends giving every Firebase user the custom claim
   `role: "authenticated"` (Firebase Admin SDK `setCustomUserClaims`, or a blocking
   Cloud Function). The policies in the migration also accept tokens without that claim
   as long as they carry a verified Firebase UID — after setup, upload one document from
   the app and check Settings → Cloud & data → Audit trail to confirm.
3. SQL Editor → run `supabase/migrations/20261219000000_tradelink_init.sql`
   (or `supabase db push` with the Supabase CLI). This creates `audit_events`,
   `fx_rates`, `hs_codes`, the private `trade-documents` bucket and all RLS policies.
4. Project Settings → API → copy the **Project URL** and **publishable (anon) key**.
5. Copy `env/example.json` to `env/prod.json` and fill in the values. `env/*.json`
   is git-ignored.

Reference data (FX rates, HS codes) is updated by an admin with the service-role key
(SQL editor or a scheduled job). The app only reads it.

## 3. Android signing

```powershell
keytool -genkey -v -keystore $env:USERPROFILE\tradelink-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

Create `android/key.properties` (git-ignored):

```properties
storePassword=<password>
keyPassword=<password>
keyAlias=upload
storeFile=C:/Users/<you>/tradelink-upload.jks
```

Back up the keystore and passwords. Losing them means you can never update the app.

## 4. Build

```powershell
flutter test
flutter build appbundle --release --dart-define-from-file=env/prod.json
```

Upload `build/app/outputs/bundle/release/app-release.aab` to Google Play Console.
`APP_ENV=production` (set in `env/prod.json`) removes the offline demo accounts and
pre-filled credentials from the build.

Before each release, bump `version:` in `pubspec.yaml` (e.g. `1.0.1+2`).

## 5. Google Play listing

* App icon: `store/play_store_icon_512.png`
* Privacy policy URL: the published `PRIVACY.md` (or your own page) — set the same URL
  in `PRIVACY_POLICY_URL`.
* Data safety form: collects name, e-mail, phone (account management), user content
  (trade records, files). Data is encrypted in transit, not shared with third parties,
  and users can delete it in the app (Settings → Cloud & data → Delete account).
* Content rating questionnaire, target audience (18+, business), screenshots
  (phone 1080 × 1920 or larger).

## 6. After launch

* Firebase Console → Usage: set budget alerts.
* Supabase → Reports: watch storage and database size.
* Consider Firebase Crashlytics and App Check for crash reporting and abuse protection.
