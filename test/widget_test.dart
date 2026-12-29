import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frem/app/app.dart';
import 'package:frem/core/l10n/app_localizations.dart';
import 'package:frem/core/models/photo_asset.dart';
import 'package:frem/core/services/photo_library_provider.dart';
import 'package:frem/core/widgets/frem_photo_thumb.dart';
import 'package:frem/features/editor/presentation/editor_workspace_screen.dart';
import 'package:frem/features/home/presentation/studio_feature_preview.dart';
import 'package:image/image.dart' as img;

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

    // 3. Home screen shows empty hero + 6 Before/After studio feature sample cards
    await tester.tap(find.text('Lanjutkan ke Studio'));
    await tester.pumpAndSettle();
    expect(find.text('Belum ada hasil edit'), findsOneWidget);
    expect(find.text('Fitur Studio'), findsOneWidget);
    expect(find.byType(StudioFeatureSampleCard), findsNWidgets(6));
    expect(find.text('Asli'), findsNWidgets(6));
    expect(find.text('Hasil'), findsNWidgets(6));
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

    // 7. Return to Home and verify English Studio Tools + Before/After labels
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text('Studio Tools'), findsOneWidget);
    expect(find.text('Collage'), findsOneWidget);
    expect(find.text('Before'), findsNWidgets(6));
    expect(find.text('After'), findsNWidgets(6));
  });

  testWidgets(
      'Editor supports left/right photo swipe and exposes Pro Efek & Detail tools',
      (WidgetTester tester) async {
    final tmpDir = Directory.systemTemp.createTempSync('frem_editor_swipe_');
    addTearDown(() {
      PaintingBinding.instance.imageCache.clear();
      try {
        if (tmpDir.existsSync()) tmpDir.deleteSync(recursive: true);
      } catch (_) {}
    });

    final img1 = img.Image(width: 64, height: 64);
    img.fill(img1, color: img.ColorRgb8(180, 90, 90));
    final f1 = File('${tmpDir.path}${Platform.pathSeparator}p1.jpg')
      ..writeAsBytesSync(img.encodeJpg(img1));

    final img2 = img.Image(width: 64, height: 64);
    img.fill(img2, color: img.ColorRgb8(80, 120, 200));
    final f2 = File('${tmpDir.path}${Platform.pathSeparator}p2.jpg')
      ..writeAsBytesSync(img.encodeJpg(img2));

    final container = ProviderContainer();
    addTearDown(container.dispose);
    final libCtrl = container.read(photoLibraryProvider.notifier);
    final now = DateTime.now();
    libCtrl.registerDevicePhoto(
      PhotoAsset(
        id: 'photo-2',
        title: 'Photo 2',
        fileName: 'p2.jpg',
        filePath: f2.path,
        updatedAt: now,
        isAsset: false,
        width: 64,
        height: 64,
      ),
    );
    libCtrl.registerDevicePhoto(
      PhotoAsset(
        id: 'photo-1',
        title: 'Photo 1',
        fileName: 'p1.jpg',
        filePath: f1.path,
        updatedAt: now.add(const Duration(seconds: 1)),
        isAsset: false,
        width: 64,
        height: 64,
      ),
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          locale: Locale('id'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: EditorWorkspaceScreen(photoId: 'photo-1', initialTab: 'effects'),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    // Photo counter badge shows 1 / 2 and Pro Effects Basic sliders are visible
    expect(find.text('1 / 2'), findsOneWidget);
    expect(find.text('Tekstur'), findsOneWidget);
    expect(find.text('Kejernihan'), findsOneWidget);
    expect(find.text('Efek Kabut'), findsOneWidget);

    // Switch to Advanced Effects (Kompleks): Vignette, Grain, Sinar
    await tester.tap(find.text('Kompleks'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Vignette'), findsOneWidget);
    expect(find.text('Grain'), findsOneWidget);
    expect(find.text('Sinar'), findsOneWidget);

    // Switch to Pro Detail tab: Menajamkan, Noise, Noise Warna
    await tester.tap(find.text('Detail'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Menajamkan'), findsOneWidget);
    expect(find.text('Noise'), findsOneWidget);
    expect(find.text('Noise Warna'), findsOneWidget);

    // Swipe left on the editor canvas PageView -> advances to photo 2 / 2
    await tester.fling(find.byType(PageView), const Offset(-500, 0), 1200);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('2 / 2'), findsOneWidget);

    // Swipe right back to photo 1 / 2
    await tester.fling(find.byType(PageView), const Offset(500, 0), 1200);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('1 / 2'), findsOneWidget);
  });
}
