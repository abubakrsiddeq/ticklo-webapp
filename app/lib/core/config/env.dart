/// Settings passed at build time with `--dart-define-from-file=env.json`
/// (see env.example.json). The anon key is public by design: Row Level
/// Security in Postgres decides what each user may read or change.
class Env {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  /// The TickLO website. Used for links the app does not handle yet
  /// (booking, password reset) and for the email confirmation redirect.
  static const siteUrl = String.fromEnvironment('SITE_URL', defaultValue: 'https://ticklo.pk');

  static bool get isConfigured => supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  static Uri site(String path) => Uri.parse('$siteUrl$path');
}
