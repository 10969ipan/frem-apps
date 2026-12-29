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

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    // 5. Open Gallery tab (Lightroom-style clean dropdown header)
    await tester.tap(find.text('Galeri'));
    await tester.pumpAndSettle();
    expect(find.text('Foto di perangkat'), findsOneWidget);
  });
}
