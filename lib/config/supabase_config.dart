class SupabaseConfig {
  static const String supabaseUrl = 'https://gbbmhrduwmnzxvqgwbgo.supabase.co';

  /// Ambil dari Supabase Dashboard -> Project Settings (ikon gerigi) -> API Keys -> anon / publishable key
  static const String supabaseAnonKey = 'sb_publishable_eHe3YuAlx-CxjEo1fjCbSQ_0-w0AU3a';

  static String get gdriveProxyUrl => '$supabaseUrl/functions/v1/gdrive-proxy';
}
