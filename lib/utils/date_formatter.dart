/// Helper terpusat untuk konversi dan pemformatan tanggal/waktu aplikasi Thriftivy.
///
/// Seluruh timestamp tetap disimpan dalam UTC di database Supabase.
/// Saat ditampilkan ke pengguna, waktu selalu dikonversi ke zona
/// **Asia/Jakarta (WIB, UTC+7)** agar konsisten di Android, Windows, dan Web
/// tanpa bergantung pada timezone OS perangkat.
class DateFormatter {
  const DateFormatter._();

  static const Duration _wibOffset = Duration(hours: 7);

  /// Mengonversi [date] ke waktu dinding zona `Asia/Jakarta` (UTC+7).
  ///
  /// Aman terhadap pemanggilan berulang selama input [DateTime] merepresentasikan
  /// instant UTC atau local yang valid (`date.toUtc()` selalu menormalkan ke UTC
  /// terlebih dahulu sebelum menambahkan offset UTC+7).
  static DateTime toWib(DateTime date) {
    return date.toUtc().add(_wibOffset);
  }

  /// Memformat [date] menjadi `dd/MM/yyyy • HH:mm WIB`.
  ///
  /// Mengembalikan `fallback` (default `'-'`) bila [date] bernilai `null`.
  static String formatDateTimeWib(DateTime? date, {String fallback = '-'}) {
    if (date == null) return fallback;
    final wib = toWib(date);
    final day = wib.day.toString().padLeft(2, '0');
    final month = wib.month.toString().padLeft(2, '0');
    final year = wib.year.toString();
    final hour = wib.hour.toString().padLeft(2, '0');
    final minute = wib.minute.toString().padLeft(2, '0');
    return '$day/$month/$year • $hour:$minute WIB';
  }

  /// Memformat [date] menjadi `dd/MM/yyyy` (zona `Asia/Jakarta`).
  static String formatDateWib(DateTime? date, {String fallback = '-'}) {
    if (date == null) return fallback;
    final wib = toWib(date);
    final day = wib.day.toString().padLeft(2, '0');
    final month = wib.month.toString().padLeft(2, '0');
    final year = wib.year.toString();
    return '$day/$month/$year';
  }
}
