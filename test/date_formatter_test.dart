import 'package:flutter_test/flutter_test.dart';
import 'package:thriftivy_mobile/utils/date_formatter.dart';

void main() {
  group('DateFormatter WIB (Asia/Jakarta, UTC+7)', () {
    test('mengonversi 2026-12-21T16:12:42+00:00 ke 21/12/2026 • 23:12 WIB', () {
      final utcDate = DateTime.parse('2026-12-21T16:12:42+00:00');
      expect(
        DateFormatter.formatDateTimeWib(utcDate),
        '21/12/2026 • 23:12 WIB',
      );
    });

    test('mengonversi 2026-12-21T04:12:42+00:00 ke 21/12/2026 • 11:12 WIB', () {
      final utcDate = DateTime.parse('2026-12-21T04:12:42+00:00');
      expect(
        DateFormatter.formatDateTimeWib(utcDate),
        '21/12/2026 • 11:12 WIB',
      );
    });

    test('menangani pergantian tanggal saat konversi UTC ke WIB', () {
      final utcLateNight = DateTime.parse('2026-12-21T18:30:00Z');
      expect(
        DateFormatter.formatDateTimeWib(utcLateNight),
        '22/12/2026 • 01:30 WIB',
      );
      expect(DateFormatter.formatDateWib(utcLateNight), '22/12/2026');
    });

    test('menangani nilai null dengan aman', () {
      expect(DateFormatter.formatDateTimeWib(null), '-');
      expect(
        DateFormatter.formatDateWib(null, fallback: 'Tanggal tidak tersedia'),
        'Tanggal tidak tersedia',
      );
    });
  });
}
