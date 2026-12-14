/// Konfigurasi Supabase yang dibaca dari environment / --dart-define.
///
/// Jalankan tanpa nilai apa pun untuk tetap memakai layanan lokal (simulasi):
///   flutter run
///
/// Jalankan dengan backend Supabase:
///   flutter run \
///     --dart-define=SUPABASE_URL=https://PROJECT.supabase.co \
///     --dart-define=SUPABASE_ANON_KEY=anon-atau-publishable-key
///
/// Jangan pernah menaruh service_role key di aplikasi.
class SupabaseConfig {
  const SupabaseConfig._();

  static const String url = String.fromEnvironment('SUPABASE_URL');
  static const String anonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  static bool get isConfigured =>
      url.trim().isNotEmpty && anonKey.trim().isNotEmpty;
}
