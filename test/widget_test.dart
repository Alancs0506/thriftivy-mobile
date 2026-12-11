import 'package:flutter_test/flutter_test.dart';
import 'package:thriftivy_mobile/main.dart';

void main() {
  testWidgets('Menampilkan Dashboard awal Thriftivy dengan label placeholder', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const ThriftivyApp());

    expect(find.text('Thriftivy'), findsOneWidget);
    expect(find.text('Halo, Tim Thriftivy!'), findsOneWidget);
    expect(find.text('Mitra Usaha: Vinny Lavesia Angelika'), findsOneWidget);
    expect(find.text('Total Produk'), findsOneWidget);
    expect(find.text('Stok Available'), findsOneWidget);
    expect(find.text('Booking Aktif'), findsOneWidget);
    expect(find.text('Penjualan'), findsOneWidget);
    expect(find.text('Data Contoh'), findsWidgets);
  });
}
