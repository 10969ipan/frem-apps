import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:frem/core/engine/photo_proxy_loader.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frem/app/app.dart';
import 'package:frem/features/export/presentation/export_options_screen.dart';
import 'package:frem/core/services/app_startup.dart';
import 'package:frem/core/engine/edit_history_controller.dart';
import 'package:frem/core/models/edit_config.dart';
import 'package:frem/core/l10n/app_localizations.dart';
import 'package:frem/core/models/photo_asset.dart';
import 'package:frem/core/services/photo_library_provider.dart';
import 'package:frem/core/widgets/copied_preset_banner.dart';
import 'package:frem/core/widgets/frem_floating_action_dock.dart';
import 'package:frem/core/widgets/frem_photo_thumb.dart';
import 'package:frem/features/editor/presentation/edit_hub_screen.dart';
import 'package:frem/features/editor/presentation/editor_workspace_screen.dart';
import 'package:frem/features/home/presentation/studio_feature_preview.dart';
import 'package:frem/features/tools/presentation/preset_manager_screen.dart';
import 'package:image/image.dart' as img;
import 'package:material_symbols_icons/symbols.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  testWidgets(
      'Frem launches with logo, shows 6 Home studio features, and switches Dark/Light theme without restarting',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: FremApp()));
    await tester.pump(const Duration(milliseconds: 350));

    // 1. Splash screen renders FremLogo (no text title)
    expect(find.byType(FremLogo), findsOneWidget);
    expect(find.text('Mulai'), findsOneWidget);

    // 2. Language selection screen
    await tester.tap(find.text('Mulai'));
    await tester.pumpAndSettle();
    expect(find.text('Pilih Bahasa'), findsOneWidget);

    // 3. Home screen shows empty hero + 6 Before/After realistic studio feature sample cards
    await tester.tap(find.text('Lanjutkan'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Studio'));
    await tester.tap(find.text('Studio'));
    await tester.pump();
    await tester.tap(find.text('Mulai dengan Studio'));
    await tester.pumpAndSettle();
    expect(find.text('Belum ada hasil edit'), findsOneWidget);
    expect(find.byTooltip('Studio Canvas'), findsOneWidget);
    expect(find.text('Studio Canvas'), findsOneWidget);
    expect(find.text('Fitur Studio'), findsOneWidget);
    expect(find.byType(StudioFeatureSampleCard), findsNWidgets(6));
    expect(find.text('Kolase'), findsOneWidget);
    expect(find.text('Cahaya Otomatis'), findsOneWidget);
    expect(find.text('Setel Warna'), findsOneWidget);
    expect(find.text('Poles Wajah'), findsOneWidget);
    expect(find.text('Kelola Preset'), findsOneWidget);
    expect(find.text('Hapus Latar'), findsOneWidget);
    expect(find.text('Hapus Objek'), findsNothing);
    expect(find.text('Frame & Stiker'), findsNothing);

    // 4. Open Settings tab (clean segmented menu), enter Tampilan & Bahasa,
    //    and toggle Light -> Dark -> System without resetting route
    await tester.tap(find.text('Pengaturan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mode Ruang Kerja'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Basic').last);
    await tester.pumpAndSettle();
    expect(find.text('Basic'), findsOneWidget);
    expect(find.text('Preset & Cadangan'), findsNothing);
    expect(find.text('Otomatisasi & Performa'), findsNothing);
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

    // 7. Return to Home and verify English Basic tools + Before/After labels
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text('Quick tools'), findsOneWidget);
    expect(find.byTooltip('Studio Canvas'), findsNothing);
    expect(find.text('Studio Canvas'), findsNothing);
    expect(find.text('Face Retouch'), findsOneWidget);
    expect(find.text('Manage Presets'), findsNothing);
    expect(find.text('Collage'), findsOneWidget);
    expect(find.text('Before'), findsWidgets);
    expect(find.text('After'), findsWidgets);
  });

  testWidgets(
      'Editor supports left/right photo swipe, ⋮ copy/paste menu, and full-width vertical Efek & Detail sliders',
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

    final container = ProviderContainer(overrides: [
      photoProxyLoaderProvider.overrideWithValue(_PreviewLoader()),
    ]);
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

    await tester.pump();
    await tester.tap(find.byType(InteractiveViewer).first);
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump();
    expect(find.text('Auto').hitTestable(), findsNothing);
    await tester.tap(find.byType(InteractiveViewer).last);
    await tester.pumpAndSettle();
    // Photo counter badge shows 1 / 2, no "Kontrol Pro" badge, and ALL 6 Effects sliders stacked vertically
    expect(find.text('1 / 2'), findsOneWidget);
    expect(find.byType(FremLogo), findsNothing);
    expect(tester.widget<AppBar>(find.byType(AppBar)).backgroundColor, Colors.transparent);
    expect(find.text('Auto').hitTestable(), findsOneWidget);
    expect(find.text('Kontrol Pro'), findsNothing);
    expect(find.text('Frame'), findsNothing);
    expect(find.text('Tekstur'), findsOneWidget);
    final controls = Theme.of(tester.element(find.text('Tekstur')));
    expect(controls.colorScheme.primary, Colors.black);
    expect(controls.sliderTheme.thumbColor, Colors.black);
    expect(find.text('Kejernihan'), findsOneWidget);
    expect(find.text('Efek Kabut'), findsOneWidget);
    expect(find.text('Vignette'), findsOneWidget);
    expect(find.text('Grain'), findsOneWidget);
    expect(find.text('Sinar'), findsOneWidget);

    final modes = container.read(workspaceProvider.notifier);
    final edits = container.read(editHistoryProvider.notifier);
    const config = EditConfig(
      color: ColorAdjustment(saturation: 15, hsl: {
        HslColorBand.blue: HslChannelAdjustment(saturation: 20),
      }),
      light: LightAdjustment(contrast: 15, curvePoints: [
        CurvePoint(0, 0), CurvePoint(.5, .6), CurvePoint(1, 1),
      ]),
      masks: [MaskLayer(id: 'gradient', label: 'Gradient',
          type: MaskLayerType.linearGradient, enabled: true, localContrast: 8)],
    );
    edits.update(config);
    final before = container.read(editHistoryProvider);
    expect(await modes.select(WorkspaceMode.basic), isTrue);
    await tester.pump();
    expect(find.text('Tekstur'), findsNothing);
    expect(container.read(editHistoryProvider), same(before));
    expect(find.byIcon(Symbols.details_rounded), findsNothing);
    expect(find.text('Hapus Latar'), findsOneWidget);
    expect(find.text('Auto').hitTestable(), findsOneWidget);
    expect(find.text('Film'), findsOneWidget);
    await tester.tap(find.text('Teks'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byIcon(Icons.add).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(find.byType(TextFormField), 'Hello Frem');
    await tester.pump();
    await tester.tap(find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(FilledButton),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(container.read(editHistoryProvider).current.layers.single.text, 'Hello Frem');
    expect(find.byIcon(Icons.east), findsNothing);
    await tester.tap(find.byIcon(Icons.category_outlined));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.east));
    await tester.pump();
    expect(container.read(editHistoryProvider).current.layers.length, 2);
    edits.undo();
    edits.undo();
    await tester.pump();
    expect(container.read(editHistoryProvider).current.layers, isEmpty);
    await tester.tap(find.text('Poles'));
    await tester.pump();
    expect(find.text('Poles Wajah'), findsOneWidget);
    await tester.tap(find.text('Crop'));
    await tester.pump();
    final first = tester.getCenter(find.text('Bebas'));
    final second = tester.getCenter(find.text('Asli'));
    final third = tester.getCenter(find.text('IG Feed'));
    expect(second.dy, greaterThan(first.dy));
    expect(third.dx, greaterThan(first.dx));
    expect(third.dy, first.dy);
    await tester.tap(find.text('Cahaya'));
    await tester.pump();
    expect(find.text('Kurva RGB'), findsNothing);
    expect(find.text('Auto'), findsOneWidget);
    await tester.tap(find.text('Reset'));
    await tester.pump();
    final light = container.read(editHistoryProvider).current.light;
    expect(light.contrast, 0);
    expect(light.curvePoints, config.light.curvePoints);
    await tester.tap(find.text('Warna'));
    await tester.pump();
    expect(find.text('Biru'), findsNothing);
    await tester.tap(find.text('Reset'));
    await tester.pump();
    final color = container.read(editHistoryProvider).current.color;
    expect(color.saturation, 0);
    expect(color.hsl, config.color.hsl);
    edits.undo();
    edits.undo();
    await tester.pump();
    final adjusted = config.copyWith(
      light: config.light.copyWith(exposureEv: .5),
    );
    edits.update(adjusted);
    expect(await modes.select(WorkspaceMode.studio), isTrue);
    await tester.pump();
    expect(container.read(editHistoryProvider).current.toJson(), adjusted.toJson());
    edits.undo();
    expect(container.read(editHistoryProvider).current, same(config));
    edits.redo();
    expect(container.read(editHistoryProvider).current, same(adjusted));

    // Switch to Detail tab: Menajamkan, Noise, Noise Warna (no Pro badge)
    await tester.tap(find.byIcon(Symbols.details_rounded));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Kontrol Pro'), findsNothing);
    expect(find.text('Menajamkan'), findsOneWidget);
    expect(find.text('Noise'), findsOneWidget);
    expect(find.text('Noise Warna'), findsOneWidget);

    // Verify Bokeh tab exists & AI Text-to-Edit icon is removed
    expect(find.byIcon(Symbols.auto_awesome_rounded), findsNothing);
    await tester.tap(find.text('Bokeh'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Intensitas Blur'), findsOneWidget);
    expect(find.text('Kilau Bokeh'), findsOneWidget);

    // Verify Color tab includes 3-Way Color Grading mode
    await tester.tap(find.text('Warna'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Grading 3-Way'), findsOneWidget);
    await tester.tap(find.text('Grading 3-Way'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Keseimbangan'), findsOneWidget);

    // Open top-right ⋮ menu -> Copy Preset / Settings & Snapshots (no AI Enhance 2x)
    await tester.tap(find.byIcon(Symbols.more_vert_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Salin Preset / Pengaturan'), findsOneWidget);
    expect(find.text('Versi & Snapshot'), findsOneWidget);
    expect(find.text('AI Perjelas 2× & Deblur'), findsNothing);
    await tester.tap(find.text('Salin Preset / Pengaturan'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(container.read(photoLibraryProvider).hasCopiedPreset, isTrue);

    // Swipe left on the editor canvas PageView -> advances to photo 2 / 2
    await tester.fling(find.byType(PageView), const Offset(-500, 0), 1200);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('2 / 2'), findsOneWidget);

    // Swipe right back to photo 1 / 2
    await tester.fling(find.byType(PageView), const Offset(500, 0), 1200);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('1 / 2'), findsOneWidget);
  });

  testWidgets('EditHubScreen supports Hold-to-Select with floating action dock',
      (WidgetTester tester) async {
    final tmpDir = Directory.systemTemp.createTempSync('frem_hub_hold_');
    addTearDown(() {
      PaintingBinding.instance.imageCache.clear();
      try {
        if (tmpDir.existsSync()) tmpDir.deleteSync(recursive: true);
      } catch (_) {}
    });

    final sample = img.Image(width: 64, height: 64);
    img.fill(sample, color: img.ColorRgb8(120, 140, 160));
    final f = File('${tmpDir.path}${Platform.pathSeparator}h1.jpg')
      ..writeAsBytesSync(img.encodeJpg(sample));

    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(photoLibraryProvider.notifier).registerDevicePhoto(
      PhotoAsset(
        id: 'hub-1',
        title: 'Hub 1',
        fileName: 'h1.jpg',
        filePath: f.path,
        updatedAt: DateTime.now(),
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
          home: EditHubScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));

    final library = container.read(photoLibraryProvider.notifier);
    for (final name in ['Older style', 'Newest style']) {
      library.recordPresetUsage(
        presetId: name, name: name, shaderIndex: 0, config: const EditConfig(),
      );
    }
    await tester.pump();
    expect(find.text('Newest style'), findsOneWidget);
    expect(find.text('Older style'), findsNothing);
    expect(container.read(photoLibraryProvider).recentPresets.length, 2);

    // Long-press photo in Hasil Edit Terakhir -> enters selection mode with floating dock
    await tester.longPress(find.byType(FremPhotoThumb).first);
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('1 dipilih'), findsOneWidget);
    expect(find.byType(FremFloatingActionDock), findsOneWidget);
    expect(find.text('Bagikan'), findsOneWidget);
    expect(find.text('Simpan'), findsOneWidget);
    expect(find.text('Kolase'), findsOneWidget);
    expect(find.text('Tempelkan'), findsOneWidget);
    expect(find.text('Hapus'), findsOneWidget);
    final modes = container.read(workspaceProvider.notifier);
    expect(await modes.select(WorkspaceMode.basic), isTrue);
    await tester.pumpAndSettle();
    expect(find.byType(FremFloatingActionDock), findsNothing);
    final gestures = tester.widgetList<GestureDetector>(find.ancestor(
      of: find.byType(FremPhotoThumb).first,
      matching: find.byType(GestureDetector),
    ));
    expect(gestures.any((g) => g.onLongPress != null), isFalse);
    expect(gestures.any((g) => g.onTap != null), isTrue);
    await tester.pumpWidget(const SizedBox.shrink());

    await tester.pumpWidget(UncontrolledProviderScope(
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
        home: ExportOptionsScreen(photoId: 'hub-1'),
      ),
    ));
    await tester.pump();
    await tester.drag(find.byType(ListView).first, const Offset(0, -650));
    await tester.pumpAndSettle();
    expect(find.text('Asli'), findsOneWidget);
    expect(find.text('Sertakan Metadata EXIF'), findsOneWidget);
    expect(find.text('Kualitas Kompresi'), findsNothing);
    expect(await modes.select(WorkspaceMode.studio), isTrue);
    await tester.pump();
    expect(find.text('Kualitas Kompresi'), findsOneWidget);

  });

  testWidgets('PresetManagerScreen shows visual preview thumbnails & one-tap Copy Preset',
      (WidgetTester tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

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
          home: PresetManagerScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));

    // Built-in presets render live FremPhotoThumb previews and Salin buttons
    expect(find.byType(FremPhotoThumb), findsWidgets);
    expect(find.text('Salin'), findsWidgets);

    await tester.tap(find.text('Salin').first);
    await tester.pump(const Duration(milliseconds: 250));

    expect(container.read(photoLibraryProvider).hasCopiedPreset, isTrue);
    expect(find.byType(CopiedPresetBanner), findsOneWidget);
  });
}

class _PreviewLoader extends PhotoProxyLoader {
  @override
  Future<DecodedPhotoProxy> load(PhotoAsset asset) async {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawColor(Colors.red, BlendMode.src);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(64, 64);
    picture.dispose();
    return DecodedPhotoProxy(
      previewImage: image,
      histogramRgba: Uint8List(96 * 96 * 4),
      maskProxyRgba: Uint8List(64 * 64 * 4),
      maskWidth: 64,
      maskHeight: 64,
    );
  }
}
