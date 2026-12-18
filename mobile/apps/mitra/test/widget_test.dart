import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mitra/main.dart';

void main() {
  testWidgets('MitraApp menampilkan layar autentikasi awal', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: MitraApp()));
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pump(const Duration(milliseconds: 450));

    expect(find.text('Solusi Rumah Ku Mitra'), findsOneWidget);
    expect(find.text('Portal Teknisi Makassar'), findsOneWidget);
    expect(find.text('Kirim OTP'), findsOneWidget);
  });
}
