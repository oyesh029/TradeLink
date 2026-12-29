# TradeLink — Cybersecurity & Information Security Architecture

Defense-in-depth security controls implemented in **TradeLink**, aligned with **OWASP Mobile Top 10** and **CWE** best practices across identity, session lifecycle, cryptography, cloud authorization, platform hardening, file inspection, and tamper-evident auditing.

## 1. Identity, Authentication & Session Lifecycle
- **Firebase Authentication (cloud identity)**: email/password, Google (`GoogleAuthProvider`), Phone SMS OTP, password reset, and signed ID tokens verified by both Cloud Firestore and Supabase.
- **Account enumeration prevention (CWE-204)**: `FirebaseAuthService.mapAuthError()` unifies `user-not-found`, `wrong-password`, and `invalid-credential` responses and suppresses raw provider messages on unknown errors.
- **Salted PBKDF2-HMAC-SHA256 hashing (CWE-256 / OWASP M9)**: local/offline credentials use `SecurityService.hashPassword()` with a 16-byte `Random.secure()` salt and **20,000 PBKDF2-HMAC-SHA256 iterations** (backward-compatible with legacy 5,000-iteration hashes; plaintext legacy rows auto-upgrade on sign-in).
- **Strong password rotation (CWE-521)**: `SettingsProfileScreen` enforces `SecurityService.checkStrongPassword()` (8+ chars, uppercase, lowercase, digit, special character) and propagates updates to Firebase Auth when signed in (handling `requires-recent-login`).
- **Constant-time comparison (CWE-208)**: `SecurityService.constantTimeEquals()` runs over `max(a.length, b.length)` to prevent timing side-channel leaks.
- **Brute-force rate limiting (CWE-307)**: `LoginRateLimiter` wired into `AuthViewModel` locks an identifier for 30 seconds after 5 consecutive failed sign-in attempts.
- **Inactivity session timeout & lock overlay (OWASP M3 / CWE-613)**: `SessionManager` tracks pointer activity and app background/resume lifecycle (`WidgetsBindingObserver`) with a 15-minute idle timeout. Locked sessions display a blocking `_SessionLockOverlay` requiring biometric re-authentication or full password sign-in.
- **Biometric fail-closed**: on-device `local_auth` verification; explicit email lookup never falls back to another user, and production builds disable fallback demo accounts (`AppConfig.demoAccountsEnabled == false`).

## 2. Authorization & Data Isolation
- **Cloud Firestore Security Rules (`firestore.rules`)**: default-deny root rule, strict `request.auth.uid == userId` ownership checks on all 17 collections, immutable `createdAt`/`role`, server-clock timestamp checks, and exact field/type/range whitelists.
- **Supabase Row Level Security (RLS)**: enabled on `audit_events`, `fx_rates`, `hs_codes`, and `storage.objects`. `public.firebase_uid()` sets `search_path = ''` and verifies token issuer (`mad-auth-lab-03`).
  - Verified live: unauthenticated `audit_events` reads return `0` rows; unauthenticated writes to `fx_rates`, `hs_codes`, and `audit_events` return **HTTP `401`**; Firestore unauthenticated reads return **HTTP `403 PERMISSION_DENIED`**.
- **Secrets management**: configuration lives in git-ignored `env/dev.json` and `env/prod.json` injected via `--dart-define-from-file`; placeholder keys are rejected by `AppConfig.supabaseConfigured`.

## 3. Cryptography & Tamper-Evident Auditing
- **CSPRNG only (CWE-338)**: `SecurityService.randomBytes()` uses `Random.secure()` directly with no weak `Random()` fallback; `SecurityService.zeroBytes()` provides best-effort wiping for sensitive buffers.
- **Tamper-evident audit hash chain**: `AuditHashChain` links every redacted authentication event via SHA-256 (`index|timestamp|actor|event|status|prevHash`). Modifying, deleting, or reordering any historical entry causes `verifyIntegrity()` to return `false`.
- **Log & error redaction (CWE-532)**: `LocalDatabaseService.logLoginAttempt()` always redacts identifiers via `SecurityService.redactIdentifier()`. Release-mode uncaught errors in `main.dart` log only `runtimeType`. SQLite init omits filesystem paths, biometric logs redact emails, client saves log opaque IDs, and `getAllUsers()` omits password/hash fields.

## 4. Input, File Upload & Output Hygiene
- **Control & Trojan Source bidi sanitization (CWE-116)**: `SecurityService.sanitizePlainText()` and `hasUnsafeControlChars()` strip/reject ASCII control characters, null bytes, and Unicode bidi override/isolate characters (`U+200E–U+200F`, `U+202A–U+202E`, `U+2066–U+2069`), enforced in `ClientValidators`.
- **File upload magic-byte & path validation (CWE-22 / CWE-434)**: `SupabaseBackend.uploadDocument()` enforces safe UID segment validation, 10 MB size cap, extension allowlist (`pdf`, `png`, `jpg`, `jpeg`, `doc`, `docx`, `xls`, `xlsx`), and **real header magic-byte verification** (`%PDF`, PNG, JPEG, ZIP/OOXML, OLE2). `signedUrl()`, `deleteDocumentFile()`, and `deleteUserData()` enforce `isSafeStorageObjectPath()` / `isSafePathSegment()`.
- **CSV formula injection defense (CWE-1236)**: `toCsv()` neutralizes `=`, `+`, `-`, `@`, tab, and CR triggers while keeping pure numbers unchanged.
- **Safe external URLs (CWE-601)**: `SupabaseBackend.signedUrl()`, `DocumentsScreen._openFile()`, and `PrivacyPolicyScreen._launch()` require `https://` with a non-empty host.

## 5. Platform, Build & Web Hardening
- **HTTPS-only transport (CWE-319)**: `android:usesCleartextTraffic="false"` and `network_security_config.xml` permitting system trust anchors only.
- **Full backup & D2D transfer exclusion (CWE-530)**: `android:allowBackup="false"`, `res/xml/full_backup_content.xml` (Android 6–11), and `res/xml/data_extraction_rules.xml` (Android 12+) exclude all databases, preferences, and files.
- **Screen-capture & Recents protection (CWE-200)**: `MainActivity.kt` sets `FLAG_SECURE` in non-debuggable release builds.
- **R8 minification & log stripping**: `isMinifyEnabled = true`, `isShrinkResources = true`, and `android/app/proguard-rules.pro` stripping `Log.v`/`Log.d`/`Log.i` in release builds.
- **Web & Hosting security headers**: `web/index.html` sets `X-Content-Type-Options: nosniff` and `referrer: strict-origin-when-cross-origin`; `firebase.json` configures `Strict-Transport-Security`, `X-Content-Type-Options`, `X-Frame-Options: DENY`, `Referrer-Policy`, `Permissions-Policy`, and `Cross-Origin-Opener-Policy: same-origin-allow-popups`.

## 6. Verification
Automated tests covering every control above live in `test/security_test.dart`, `test/backend_reliability_test.dart`, `test/mvvm_view_models_test.dart`, `test/system_integration_test.dart`, and `test/module_audit_test.dart`.
