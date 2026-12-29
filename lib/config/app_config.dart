/// Build-time configuration. Nothing secret lives in source control: values
/// are injected with `--dart-define-from-file=env/prod.json` (see
/// `env/example.json` and DEPLOYMENT.md).
class AppConfig {
  AppConfig._();

  /// `development`, `staging` or `production`.
  static const environment = String.fromEnvironment('APP_ENV', defaultValue: 'development');

  /// Supabase project URL, e.g. https://abcd1234.supabase.co
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');

  /// Supabase publishable (anon) key. Safe to ship in the app: every table
  /// and bucket is protected by Row Level Security.
  static const supabasePublishableKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  /// Private Supabase Storage bucket for trade documents.
  static const documentsBucket =
      String.fromEnvironment('SUPABASE_DOCUMENTS_BUCKET', defaultValue: 'trade-documents');

  /// Public URL of the privacy policy (required by Google Play / App Store).
  static const privacyPolicyUrl = String.fromEnvironment(
    'PRIVACY_POLICY_URL',
    defaultValue: 'https://github.com/oyesh029/TradeLink/blob/main/PRIVACY.md',
  );

  /// Support e-mail shown in Help & in the store listing.
  static const supportEmail = String.fromEnvironment('SUPPORT_EMAIL');

  static bool get supabaseConfigured =>
      supabaseUrl.isNotEmpty &&
      supabasePublishableKey.isNotEmpty &&
      !supabaseUrl.contains('YOUR-PROJECT-REF') &&
      supabasePublishableKey != 'sb_publishable_or_anon_key';

  static const bool isProduction = environment == 'production';

  /// Offline demo accounts in the local SQLite database. Compiled out of
  /// production builds so no shared password ships to real users.
  static const bool demoAccountsEnabled = !isProduction;
}

/// Credentials of the offline demo accounts (development & classroom builds only).
/// Override locally with `--dart-define=DEMO_PHONE=... --dart-define=DEMO_PASSWORD=...`.
class DemoAccounts {
  DemoAccounts._();
  static const phone = String.fromEnvironment('DEMO_PHONE', defaultValue: '03000000000');
  static const password = String.fromEnvironment('DEMO_PASSWORD', defaultValue: 'Demo@Pass#2026');
}
