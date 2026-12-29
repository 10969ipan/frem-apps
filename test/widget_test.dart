import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frem/app/app.dart';

void main() {
  testWidgets(
      'Frem Phase 2 launches cleanly with empty default state and navigates across core screens',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: FremApp()));
    await tester.pumpAndSettle();

    // 1. Splash screen
    expect(find.text('frem'), findsOneWidget);
    expect(find.text('Mulai Mengedit'), findsOneWidget);

    // 2. Language selection screen
    await tester.tap(find.text('Mulai Mengedit'));
    await tester.pumpAndSettle();
    expect(find.text('Pilih Bahasa'), findsOneWidget);

    // 3. Home screen (empty default state — no dummy template photos)
    await tester.tap(find.text('Lanjutkan ke Studio'));
    await tester.pumpAndSettle();
    expect(find.text('Hasil Edit Terakhir'), findsOneWidget);
    expect(find.text('Belum ada hasil edit'), findsOneWidget);
    expect(find.text('FREM_2026_0042.DNG'), findsNothing);

    // 4. Open Settings tab
    await tester.tap(find.text('Pengaturan'));
    await tester.pumpAndSettle();
    expect(find.text('Ekspor & Warna'), findsOneWidget);
    expect(find.text('Cache Pratinjau'), findsOneWidget);

    // 5. Open Gallery tab (real device gallery tab)
    await tester.tap(find.text('Galeri'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Foto Perangkat'), findsOneWidget);
  });
}
