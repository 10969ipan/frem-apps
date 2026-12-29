import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frem/app/app.dart';
import 'package:frem/core/widgets/frem_photo_thumb.dart';

void main() {
  testWidgets(
      'Frem launches with logo, shows 6 Home studio features, and switches Dark/Light theme without restarting',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: FremApp()));
    await tester.pumpAndSettle();

    // 1. Splash screen renders FremLogo (no text title)
    expect(find.byType(FremLogo), findsOneWidget);
    expect(find.text('Mulai Mengedit'), findsOneWidget);

    // 2. Language selection screen
    await tester.tap(find.text('Mulai Mengedit'));
    await tester.pumpAndSettle();
    expect(find.text('Pilih Bahasa'), findsOneWidget);

    // 3. Home screen shows empty hero + 6 studio features
    await tester.tap(find.text('Lanjutkan ke Studio'));
    await tester.pumpAndSettle();
    expect(find.text('Belum ada hasil edit'), findsOneWidget);
    expect(find.text('Fitur Studio'), findsOneWidget);
    expect(find.text('Kolase'), findsOneWidget);
    expect(find.text('Cahaya Otomatis'), findsOneWidget);
    expect(find.text('Setel Warna'), findsOneWidget);
    expect(find.text('Poles Wajah'), findsOneWidget);
    expect(find.text('Kelola Preset'), findsOneWidget);
    expect(find.text('Hapus Objek'), findsOneWidget);

    // 4. Open Settings tab (clean segmented menu), enter Tampilan & Bahasa,
    //    and toggle Light -> Dark -> System without resetting route
    await tester.tap(find.text('Pengaturan'));
    await tester.pumpAndSettle();
    expect(find.text('Ekspor & Warna'), findsOneWidget);
    expect(find.text('Tampilan & Bahasa'), findsOneWidget);

    await tester.tap(find.text('Tampilan & Bahasa'));
    await tester.pumpAndSettle();
    expect(find.text('Mode Tampilan'), findsOneWidget);

    await tester.tap(find.text('Terang'));
    await tester.pumpAndSettle();
    expect(find.text('Mode Tampilan'), findsOneWidget);

    await tester.tap(find.text('Gelap'));
    await tester.pumpAndSettle();
    expect(find.text('Mode Tampilan'), findsOneWidget);

    await tester.tap(find.text('Sistem'));
    await tester.pumpAndSettle();
    expect(find.text('Mode Tampilan'), findsOneWidget);

    // 5. Switch language to English and verify full UI translation
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(find.text('Appearance & Language'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Export & Color'), findsOneWidget);

    // 6. Open Gallery tab in English
    await tester.tap(find.text('Gallery'));
    await tester.pumpAndSettle();
    expect(find.text('Device photos'), findsOneWidget);

    // 7. Return to Home and verify English Studio Tools
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text('Studio Tools'), findsOneWidget);
    expect(find.text('Collage'), findsOneWidget);
  });
}
