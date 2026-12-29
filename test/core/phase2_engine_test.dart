import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frem/core/engine/ai_enhance_engine.dart';
import 'package:frem/core/engine/dng_raw_decoder.dart';
import 'package:frem/core/engine/export_pipeline.dart';
import 'package:frem/core/engine/gpu_shader_renderer.dart';
import 'package:frem/core/engine/icc_exif_writer.dart';
import 'package:frem/core/engine/lightroom_xmp_codec.dart';
import 'package:frem/core/engine/on_device_ai_engine.dart';
import 'package:frem/core/engine/subject_mask_engine.dart';
import 'package:frem/core/models/edit_config.dart';
import 'package:frem/core/models/export_options.dart';
import 'package:frem/core/models/photo_asset.dart';
import 'package:frem/core/models/preset_change_summary.dart';
import 'package:frem/core/services/ai_text_edit_service.dart';
import 'package:frem/core/services/app_preferences_provider.dart';
import 'package:frem/core/services/cloud_studio_ai_service.dart';
import 'package:frem/core/services/edited_thumb_cache.dart';
import 'package:frem/core/services/photo_library_provider.dart';
import 'package:frem/core/services/share_service.dart';
import 'package:frem/features/editor/crop/presentation/crop_overlay.dart';
import 'package:frem/features/tools/presentation/object_removal_screen.dart';
import 'package:image/image.dart' as img;

void main() {
  group('Phase 2 DngRawDecoder', () {
    test('detects valid little-endian TIFF/DNG header with DNGVersion tag', () {
      // Minimal valid little-endian TIFF with 1 IFD entry: tag 0xC612 (DNGVersion = 1.4.0.0)
      final data = Uint8List(32);
      final bd = ByteData.sublistView(data);
      data[0] = 0x49; // 'I'
      data[1] = 0x49; // 'I'
      bd.setUint16(2, 42, Endian.little);
      bd.setUint32(4, 8, Endian.little); // IFD0 offset = 8
      bd.setUint16(8, 1, Endian.little); // 1 entry
      bd.setUint16(10, 0xC612, Endian.little); // DNGVersion tag
      bd.setUint16(12, 1, Endian.little); // BYTE
      bd.setUint32(14, 4, Endian.little); // count = 4
      data[18] = 1;
      data[19] = 4;
      data[20] = 0;
      data[21] = 0;

      final info = DngRawDecoder.parseHeader(data);
      expect(info.isValidTiff, isTrue);
      expect(info.isDng, isTrue);
      expect(info.versionString, '1.4.0.0');
    });

    test('builds valid Adobe CRS / Frem XMP sidecar', () {
      const config = EditConfig(
        light: LightAdjustment(exposureEv: 0.45, contrast: 15),
        lens: LensAdjustment(
          horizonDegrees: -1.5,
          lensDistortionEnabled: true,
          distortionStrength: -22,
          vignetteCorrection: 18,
          chromaticAberrationFix: true,
        ),
      );
      final xmp = DngRawDecoder.buildXmpSidecar(config);
      expect(xmp, contains('crs:Exposure2012="0.45"'));
      expect(xmp, contains('crs:LensProfileEnable="1"'));
      expect(xmp, contains('crs:AutoLateralCA="1"'));
    });
  });

  group('Phase 2 IccExifWriter (Display P3 + EXIF)', () {
    test('builds valid Display P3 ICC v2.1 profile and injects into JPEG & PNG', () {
      final icc = IccExifWriter.buildIccProfile(ExportColorSpace.displayP3);
      expect(icc.length, greaterThan(250));
      expect(ascii.decode(icc.sublist(36, 40)), 'acsp');

      final tiny = img.Image(width: 4, height: 4);
      final jpg = Uint8List.fromList(img.encodeJpg(tiny));
      final jpgWithP3 = IccExifWriter.injectIntoJpeg(
        jpegBytes: jpg,
        colorSpace: ExportColorSpace.displayP3,
      );
      expect(jpgWithP3[0], 0xFF);
      expect(jpgWithP3[1], 0xD8);
      expect(jpgWithP3[2], 0xFF);
      expect(jpgWithP3[3], 0xE2); // APP2 ICC_PROFILE marker

      final png = Uint8List.fromList(img.encodePng(tiny));
      final pngWithP3 = IccExifWriter.injectIntoPng(
        pngBytes: png,
        colorSpace: ExportColorSpace.displayP3,
      );
      // After 8-byte signature + 25-byte IHDR = byte 33 -> iCCP chunk type at 37..41
      expect(ascii.decode(pngWithP3.sublist(37, 41)), 'iCCP');
      // Still decodes cleanly with standard PNG decoder
      expect(img.decodePng(pngWithP3)?.width, 4);
    });
  });

  group('Crop, Recent Presets & Real-Time Export', () {
    test('CropAdjustment JSON roundtrip & CropTemplate centered aspect math', () {
      const crop = CropAdjustment(
        left: 0.1,
        top: 0.2,
        right: 0.9,
        bottom: 0.8,
        aspectPresetId: 'ig_feed',
        flipHorizontal: true,
        quarterTurns: 1,
      );
      final parsed = CropAdjustment.fromJson(crop.toJson());
      expect(parsed.left, closeTo(0.1, 1e-6));
      expect(parsed.right, closeTo(0.9, 1e-6));
      expect(parsed.aspectPresetId, 'ig_feed');
      expect(parsed.flipHorizontal, isTrue);
      expect(parsed.quarterTurns, 1);

      // 16:9 image cropped to 1:1 square
      final sq = CropTemplate.centeredForAspect(
        const CropAdjustment(),
        presetId: 'ig_square',
        imageAspect: 16 / 9,
        targetAspect: 1.0,
      );
      final (outW, outH) = FremGpuPhotoView.croppedDimensions(1600, 900, sq);
      expect(outW, closeTo(outH, 2));
    });

    test('PhotoLibrary tracks recent presets & strips crop on copyPresetToClipboard', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final ctrl = container.read(photoLibraryProvider.notifier);
      const source = EditConfig(
        light: LightAdjustment(exposureEv: 0.6),
        crop: CropAdjustment(left: 0.2, top: 0.2, right: 0.8, bottom: 0.8),
        preset: PresetAdjustment(presetId: 'noir', intensity: 0.9, shaderIndex: 2),
      );
      ctrl.recordPresetUsage(
        presetId: 'noir',
        name: 'Noir',
        shaderIndex: 2,
        config: source,
      );
      ctrl.copyPresetToClipboard(source, label: 'Noir');

      final st = container.read(photoLibraryProvider);
      expect(st.recentPresets.length, 1);
      expect(st.recentPresets.first.name, 'Noir');
      expect(st.hasCopiedPreset, isTrue);
      expect(st.copiedPresetName, 'Noir');
      expect(st.copiedPresetConfig!.crop.isModified, isFalse);
      expect(st.copiedPresetConfig!.light.exposureEv, closeTo(0.6, 1e-6));
    });

    test('FremExportPipeline streams real-time progress and applies crop & rotate', () async {
      final tmpDir = await Directory.systemTemp.createTemp('frem_export_test_');
      addTearDown(() => tmpDir.delete(recursive: true));

      final sample = img.Image(width: 120, height: 80);
      img.fill(sample, color: img.ColorRgb8(180, 120, 90));
      final srcFile = File('${tmpDir.path}${Platform.pathSeparator}sample.jpg');
      await srcFile.writeAsBytes(img.encodeJpg(sample, quality: 90));

      final asset = PhotoAsset(
        id: 'test-1',
        title: 'sample',
        fileName: 'sample.jpg',
        filePath: srcFile.path,
        updatedAt: DateTime.now(),
        isAsset: false,
        width: 120,
        height: 80,
      );
      const cfg = EditConfig(
        crop: CropAdjustment(
          left: 0.0,
          top: 0.0,
          right: 0.5,
          bottom: 1.0,
          quarterTurns: 1, // 120x80 -> 80x120 -> 50% width crop -> 40x120
        ),
      );

      final progressEvents = <double>[];
      final result = await FremExportPipeline().export(
        asset: asset,
        config: cfg,
        options: const ExportOptions(format: ExportFormat.jpeg),
        saveToGallery: false,
        onProgress: (p, _) => progressEvents.add(p),
      );

      expect(progressEvents.length, greaterThan(10));
      expect(progressEvents.last, 1.0);
      expect(result.width, 40);
      expect(result.height, 120);
    });

    test('StudioPreset ships 18 filters and deleteCustomPreset cleans history & clipboard', () {
      expect(StudioPreset.builtIn.length, 18);

      final container = ProviderContainer();
      addTearDown(container.dispose);
      final ctrl = container.read(photoLibraryProvider.notifier);

      final created = ctrl.saveCustomPreset(
        'Warm Studio',
        const EditConfig(
          preset: PresetAdjustment(presetId: 'kodak_gold', intensity: 0.85, shaderIndex: 5),
        ),
      );
      ctrl.recordPresetUsage(
        presetId: created.id,
        name: created.name,
        shaderIndex: created.shaderIndex,
        config: created.customConfig!,
      );
      ctrl.copyPresetToClipboard(created.customConfig!, label: created.name);

      expect(container.read(photoLibraryProvider).customPresets.length, 1);
      expect(container.read(photoLibraryProvider).recentPresets.length, 1);
      expect(container.read(photoLibraryProvider).hasCopiedPreset, isTrue);

      ctrl.deleteCustomPreset(created.id);
      final after = container.read(photoLibraryProvider);
      expect(after.customPresets, isEmpty);
      expect(after.recentPresets, isEmpty);
      expect(after.hasCopiedPreset, isFalse);
    });

    test('Share link generator and studio settings preferences work cleanly', () {
      final link = FremShareService.buildPresetShareCode(
        const EditConfig(
          preset: PresetAdjustment(presetId: 'teal_orange', intensity: 0.8, shaderIndex: 11),
        ),
        'Teal Orange',
      );
      expect(link, startsWith('${FremShareService.appShareUrl}#preset='));

      final container = ProviderContainer();
      addTearDown(container.dispose);
      final prefsCtrl = container.read(appPreferencesProvider.notifier);
      prefsCtrl.setDefaultExportResolution(ExportResolution.qhd2k);
      prefsCtrl.setDefaultCompressionQuality(85);
      prefsCtrl.setDefaultIncludeExif(false);
      prefsCtrl.setLowRamPreviewMode(true);

      final st = container.read(appPreferencesProvider);
      expect(st.defaultExportResolution, ExportResolution.qhd2k);
      expect(st.defaultCompressionQuality, 85);
      expect(st.defaultIncludeExif, isFalse);
      expect(st.lowRamPreviewMode, isTrue);

      // Recommended Studio Settings: Watermark, Save Album, Grid, Auto-clean
      prefsCtrl.setWatermarkEnabled(true);
      prefsCtrl.setWatermarkText('© Studio Frem');
      prefsCtrl.setWatermarkPosition(WatermarkPosition.bottomCenter);
      prefsCtrl.setWatermarkOpacity(0.8);
      prefsCtrl.setSaveAlbumName('Frem Studio');
      prefsCtrl.setDefaultGridMode(EditorGridMode.goldenRatio);
      prefsCtrl.setAutoCleanHistory30Days(true);

      final st2 = container.read(appPreferencesProvider);
      expect(st2.watermarkEnabled, isTrue);
      expect(st2.watermarkText, '© Studio Frem');
      expect(st2.watermarkPosition, WatermarkPosition.bottomCenter);
      expect(st2.saveAlbumName, 'Frem Studio');
      expect(st2.defaultGridMode, EditorGridMode.goldenRatio);
      expect(st2.autoCleanHistory30Days, isTrue);
    });

    test('Backup & Import custom presets JSON roundtrip works cleanly', () {
      final sourceContainer = ProviderContainer();
      addTearDown(sourceContainer.dispose);
      final srcCtrl = sourceContainer.read(photoLibraryProvider.notifier);
      srcCtrl.saveCustomPreset(
        'Sunset Gold',
        const EditConfig(
          light: LightAdjustment(exposureEv: 0.35),
          preset: PresetAdjustment(presetId: 'golden_hour', intensity: 0.9, shaderIndex: 8),
        ),
      );
      final backupJson = srcCtrl.exportCustomPresetsJson();
      expect(backupJson, contains('frem_presets_v1'));
      expect(backupJson, contains('Sunset Gold'));

      final targetContainer = ProviderContainer();
      addTearDown(targetContainer.dispose);
      final dstCtrl = targetContainer.read(photoLibraryProvider.notifier);
      final imported = dstCtrl.importCustomPresetsJson(backupJson);
      expect(imported, 1);
      expect(
        targetContainer.read(photoLibraryProvider).customPresets.first.name,
        'Sunset Gold',
      );
      // Duplicate import is deduplicated cleanly
      expect(dstCtrl.importCustomPresetsJson(backupJson), 0);
    });

    test('Studio copy deletion preserves original RAW/Gallery file untouched', () async {
      final tmpDir = await Directory.systemTemp.createTemp('frem_raw_sep_');
      addTearDown(() => tmpDir.delete(recursive: true));

      final rawFile = File('${tmpDir.path}${Platform.pathSeparator}IMG_RAW.jpg');
      await rawFile.writeAsBytes([1, 2, 3, 4, 5]);

      final container = ProviderContainer();
      addTearDown(container.dispose);
      final ctrl = container.read(photoLibraryProvider.notifier);

      final source = PhotoAsset(
        id: 'dev-999',
        title: 'IMG_RAW',
        fileName: 'IMG_RAW.jpg',
        filePath: rawFile.path,
        updatedAt: DateTime.now(),
        isAsset: false,
      );
      final studioCopy = await ctrl.importDevicePhotoAsStudioCopy(source);
      expect(container.read(photoLibraryProvider).photos.length, 1);

      final deleted = await ctrl.deleteStudioPhotos({studioCopy.id});
      expect(deleted, 1);
      expect(container.read(photoLibraryProvider).photos, isEmpty);
      // Original RAW file MUST still exist on disk untouched!
      expect(await rawFile.exists(), isTrue);
    });

    test('PresetChangeSummary extracts custom and built-in parameter changes', () {
      const customCfg = EditConfig(
        light: LightAdjustment(exposureEv: 0.45, contrast: 18, shadows: 22),
        color: ColorAdjustment(temperatureK: 6200, saturation: 14),
        retouch: RetouchAdjustment(skinSmooth: 0.35),
        preset: PresetAdjustment(
          presetId: 'kodak_gold',
          intensity: 0.85,
          shaderIndex: 5,
        ),
      );
      final items = PresetChangeSummary.fromConfig(customCfg);
      final labels = items.map((e) => e.label).toList();
      expect(labels, containsAll(['Eksposur', 'Kontras', 'Bayangan', 'Temperatur', 'Saturasi', 'Haluskan Kulit']));
      expect(PresetChangeSummary.compactSummary(items), contains('+0.45 EV'));

      final builtInItems = PresetChangeSummary.builtInChangesFor('teal_orange');
      expect(builtInItems.length, greaterThanOrEqualTo(3));
    });

    test('FremExportPipeline composites PNG image watermark at custom X/Y and scale', () async {
      final tmpDir = await Directory.systemTemp.createTemp('frem_wm_img_');
      addTearDown(() => tmpDir.delete(recursive: true));

      final base = img.Image(width: 120, height: 120);
      img.fill(base, color: img.ColorRgb8(20, 20, 20));
      final baseFile = File('${tmpDir.path}${Platform.pathSeparator}base.jpg');
      await baseFile.writeAsBytes(img.encodeJpg(base, quality: 95));

      final logo = img.Image(width: 32, height: 32, numChannels: 4);
      img.fill(logo, color: img.ColorRgba8(255, 255, 255, 255));
      final logoFile = File('${tmpDir.path}${Platform.pathSeparator}logo.png');
      await logoFile.writeAsBytes(img.encodePng(logo));

      final asset = PhotoAsset(
        id: 'wm-test',
        title: 'base',
        fileName: 'base.jpg',
        filePath: baseFile.path,
        updatedAt: DateTime.now(),
        isAsset: false,
        width: 120,
        height: 120,
      );
      final result = await FremExportPipeline().export(
        asset: asset,
        config: const EditConfig(
          preset: PresetAdjustment(presetId: 'natural', intensity: 1.0),
        ),
        options: const ExportOptions(format: ExportFormat.pngTransparent),
        saveToGallery: false,
        watermark: WatermarkExportSpec(
          imagePath: logoFile.path,
          x: 0.50,
          y: 0.50,
          scale: 0.30,
          opacity: 1.0,
        ),
        onProgress: (_, _) {},
      );
      expect(result.width, 120);
      expect(result.height, 120);
      final outBytes = await File(result.outputPath).readAsBytes();
      final decodedOut = img.decodePng(outBytes)!;
      // Center pixel (60, 60) should now be bright white from logo watermark!
      expect(decodedOut.getPixel(60, 60).r, greaterThan(200));
      // Corner pixel (2, 2) should remain dark!
      expect(decodedOut.getPixel(2, 2).r, lessThan(40));
    });

    test('LightroomXmpPresetCodec roundtrips Adobe Lightroom .xmp presets & selective JSON backup', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final ctrl = container.read(photoLibraryProvider.notifier);

      final p1 = ctrl.saveCustomPreset(
        'Cinematix',
        const EditConfig(
          light: LightAdjustment(exposureEv: 0.35, contrast: 22, shadows: 18),
          color: ColorAdjustment(
            temperatureK: 6100,
            tint: 6,
            saturation: 12,
            hsl: {
              HslColorBand.orange: HslChannelAdjustment(hue: -5, saturation: 14, luminance: 8),
            },
          ),
          preset: PresetAdjustment(presetId: 'teal_orange', intensity: 0.9, shaderIndex: 11),
        ),
      );
      ctrl.saveCustomPreset(
        'Monochrome X',
        const EditConfig(
          preset: PresetAdjustment(presetId: 'noir', intensity: 1.0, shaderIndex: 2),
        ),
      );

      // Selective JSON backup exports ONLY p1
      final selectiveJson = ctrl.exportCustomPresetsJson(onlyIds: {p1.id});
      expect(selectiveJson, contains('Cinematix'));
      expect(selectiveJson, isNot(contains('Monochrome X')));

      // Export p1 to standard Adobe Lightroom .xmp and parse it back
      final xmp = LightroomXmpPresetCodec.exportPresetToXmp(p1);
      expect(xmp, contains('crs:PresetType="Normal"'));
      expect(xmp, contains('crs:Exposure2012="0.35"'));
      expect(xmp, contains('crs:HueAdjustmentOrange="-5"'));

      final parsed = LightroomXmpPresetCodec.parseXmpToPreset(xmp);
      expect(parsed.name, 'Cinematix');
      expect(parsed.customConfig!.light.exposureEv, closeTo(0.35, 1e-4));
      expect(parsed.customConfig!.light.contrast, closeTo(22, 1e-4));
      expect(parsed.customConfig!.color.temperatureK, 6100);
      expect(
        parsed.customConfig!.color.channelFor(HslColorBand.orange).saturation,
        closeTo(14, 1e-4),
      );
    });

    test('Pro Effects & Detail roundtrip in EditConfig, XMP, PresetChangeSummary, and CPU Export', () async {
      const fx = EffectsAdjustment(
        texture: 35,
        clarity: 28,
        dehaze: 24,
        vignette: -45,
        grain: 30,
        glow: 40,
      );
      const det = DetailAdjustment(
        sharpen: 42,
        noiseReduction: 25,
        colorNoiseReduction: 32,
      );
      const cfg = EditConfig(effects: fx, detail: det);

      // JSON roundtrip
      final restored = EditConfig.fromJson(cfg.toJson());
      expect(restored.effects.texture, 35);
      expect(restored.effects.clarity, 28);
      expect(restored.effects.dehaze, 24);
      expect(restored.effects.vignette, -45);
      expect(restored.effects.grain, 30);
      expect(restored.effects.glow, 40);
      expect(restored.detail.sharpen, 42);
      expect(restored.detail.noiseReduction, 25);
      expect(restored.detail.colorNoiseReduction, 32);

      // Summary inspection
      final summaryLabels =
          PresetChangeSummary.fromConfig(cfg).map((e) => e.label).toList();
      expect(
        summaryLabels,
        containsAll([
          'Tekstur',
          'Kejernihan',
          'Efek Kabut',
          'Vignette',
          'Grain',
          'Sinar',
          'Menajamkan',
          'Noise',
          'Noise Warna',
        ]),
      );

      // Adobe Lightroom XMP roundtrip
      const preset = StudioPreset(
        id: 'pro-fx',
        name: 'Pro Film Detail',
        category: PresetCategory.custom,
        shaderIndex: 0,
        customConfig: cfg,
      );
      final xmp = LightroomXmpPresetCodec.exportPresetToXmp(preset);
      expect(xmp, contains('crs:Texture="35"'));
      expect(xmp, contains('crs:Clarity2012="28"'));
      expect(xmp, contains('crs:Dehaze="24"'));
      expect(xmp, contains('crs:PostCropVignetteAmount="-45"'));
      expect(xmp, contains('crs:GrainAmount="30"'));
      expect(xmp, contains('frem:Glow="40"'));
      expect(xmp, contains('crs:Sharpness="42"'));
      expect(xmp, contains('crs:LuminanceSmoothing="25"'));
      expect(xmp, contains('crs:ColorNoiseReduction="32"'));

      final parsed = LightroomXmpPresetCodec.parseXmpToPreset(xmp);
      expect(parsed.customConfig!.effects.clarity, closeTo(28, 1e-4));
      expect(parsed.customConfig!.effects.glow, closeTo(40, 1e-4));
      expect(parsed.customConfig!.detail.sharpen, closeTo(42, 1e-4));
      expect(parsed.customConfig!.detail.colorNoiseReduction, closeTo(32, 1e-4));

      // CPU Export pipeline with all Pro Effects & Detail enabled
      final tmpDir = await Directory.systemTemp.createTemp('frem_profx_test_');
      addTearDown(() => tmpDir.delete(recursive: true));
      final sample = img.Image(width: 96, height: 96);
      img.fill(sample, color: img.ColorRgb8(150, 150, 150));
      final srcFile = File('${tmpDir.path}${Platform.pathSeparator}pro.jpg');
      await srcFile.writeAsBytes(img.encodeJpg(sample, quality: 92));

      final asset = PhotoAsset(
        id: 'pro-1',
        title: 'pro',
        fileName: 'pro.jpg',
        filePath: srcFile.path,
        updatedAt: DateTime.now(),
        isAsset: false,
        width: 96,
        height: 96,
      );
      final out = await FremExportPipeline().export(
        asset: asset,
        config: cfg,
        options: const ExportOptions(format: ExportFormat.pngTransparent),
        saveToGallery: false,
        onProgress: (_, _) {},
      );
      expect(out.width, 96);
      expect(out.height, 96);
      final decoded = img.decodePng(await File(out.outputPath).readAsBytes())!;
      // Dark creative vignette (-45) makes corner noticeably darker than center
      expect(decoded.getPixel(2, 2).r, lessThan(decoded.getPixel(48, 48).r));
    });

    test('AI Studio features: 3-Way Color Grading, Lens Blur Bokeh, Perspective V/H & Snapshots roundtrip', () async {
      const cfg = EditConfig(
        colorGrading: ColorGradingAdjustment(
          shadowHue: 215,
          shadowSat: 32,
          midtoneHue: 185,
          midtoneSat: 12,
          highlightHue: 38,
          highlightSat: 28,
          balance: -15,
        ),
        lens: LensAdjustment(
          verticalPerspective: 18,
          horizontalPerspective: -12,
        ),
        lensBlur: LensBlurAdjustment(
          amount: 0.65,
          bokehBoost: 0.45,
          invertFocus: false,
        ),
      );

      // JSON roundtrip
      final restored = EditConfig.fromJson(cfg.toJson());
      expect(restored.colorGrading.shadowHue, closeTo(215, 1e-4));
      expect(restored.colorGrading.shadowSat, closeTo(32, 1e-4));
      expect(restored.colorGrading.midtoneHue, closeTo(185, 1e-4));
      expect(restored.colorGrading.highlightHue, closeTo(38, 1e-4));
      expect(restored.colorGrading.balance, closeTo(-15, 1e-4));
      expect(restored.lens.verticalPerspective, closeTo(18, 1e-4));
      expect(restored.lens.horizontalPerspective, closeTo(-12, 1e-4));
      expect(restored.lensBlur.amount, closeTo(0.65, 1e-4));
      expect(restored.lensBlur.bokehBoost, closeTo(0.45, 1e-4));
      expect(restored.lensBlur.apertureLabel, startsWith('f/'));

      // PresetChangeSummary coverage
      final summaryLabels =
          PresetChangeSummary.fromConfig(cfg).map((e) => e.label).toList();
      expect(
        summaryLabels,
        containsAll([
          'Bayangan',
          'Midtone',
          'Sorotan',
          'Perspektif V',
          'Perspektif H',
          'Lens Blur',
        ]),
      );

      // Adobe Lightroom XMP roundtrip for 3-Way Color Grading
      const preset = StudioPreset(
        id: 'grade-3way',
        name: 'Teal & Gold 3-Way',
        category: PresetCategory.custom,
        shaderIndex: 0,
        customConfig: cfg,
      );
      final xmp = LightroomXmpPresetCodec.exportPresetToXmp(preset);
      expect(xmp, contains('crs:SplitToningShadowHue="215"'));
      expect(xmp, contains('crs:ColorGradeMidtoneHue="185"'));
      expect(xmp, contains('crs:SplitToningHighlightHue="38"'));
      final parsedXmp = LightroomXmpPresetCodec.parseXmpToPreset(xmp);
      expect(parsedXmp.customConfig!.colorGrading.shadowHue, closeTo(215, 1e-4));
      expect(parsedXmp.customConfig!.colorGrading.highlightSat, closeTo(28, 1e-4));

      // Edit Snapshots in PhotoLibraryController & Gemini API key preference
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final libCtrl = container.read(photoLibraryProvider.notifier);
      final snap = libCtrl.saveEditSnapshot('photo-a', 'Look Senja v1', cfg);
      expect(container.read(photoLibraryProvider).snapshotsFor('photo-a').length, 1);
      expect(snap.name, 'Look Senja v1');
      libCtrl.deleteEditSnapshot('photo-a', snap.id);
      expect(container.read(photoLibraryProvider).snapshotsFor('photo-a'), isEmpty);

      final prefsCtrl = container.read(appPreferencesProvider.notifier);
      prefsCtrl.setGeminiApiKey('AIzaTestKey123');
      expect(container.read(appPreferencesProvider).hasGeminiApiKey, isTrue);
      prefsCtrl.setGeminiApiKey('');
      expect(container.read(appPreferencesProvider).hasGeminiApiKey, isFalse);

      // CPU Export with 3-Way Grading + Perspective + Portrait Bokeh
      final tmpDir = await Directory.systemTemp.createTemp('frem_ai_exp_');
      addTearDown(() => tmpDir.delete(recursive: true));
      final sample = img.Image(width: 96, height: 96);
      img.fill(sample, color: img.ColorRgb8(130, 140, 155));
      final srcFile = File('${tmpDir.path}${Platform.pathSeparator}ai_src.jpg');
      await srcFile.writeAsBytes(img.encodeJpg(sample, quality: 92));

      final out = await FremExportPipeline().export(
        asset: PhotoAsset(
          id: 'ai-exp-1',
          title: 'ai_src',
          fileName: 'ai_src.jpg',
          filePath: srcFile.path,
          updatedAt: DateTime.now(),
          isAsset: false,
          width: 96,
          height: 96,
        ),
        config: cfg,
        options: const ExportOptions(format: ExportFormat.jpeg),
        saveToGallery: false,
        onProgress: (_, _) {},
      );
      expect(out.width, 96);
      expect(out.height, 96);
    });

    test('On-Device AI Scene Classifier, AI Smart Crop, Offline Text-to-Edit & 2x Super-Resolution Enhance', () async {
      // 1. Scene Classifier detects Portrait when faces are provided
      final hist = Uint8List(96 * 96 * 4);
      for (var i = 0; i < 96 * 96; i++) {
        hist[i * 4] = 160;
        hist[i * 4 + 1] = 135;
        hist[i * 4 + 2] = 120;
        hist[i * 4 + 3] = 255;
      }
      final portraitScene = FremOnDeviceAiEngine.analyzeScene(
        histogramRgba96: hist,
        currentConfig: const EditConfig(),
        detectedFaces: const [Rect.fromLTWH(0.60, 0.15, 0.25, 0.28)],
      );
      expect(portraitScene.scene, FremSceneType.portrait);
      expect(portraitScene.recommendedPresetIds.length, 3);

      // 2. AI Smart Crop shifts crop toward detected face on right side of landscape frame
      final smartCrop = FremOnDeviceAiEngine.computeSmartCrop(
        current: const CropAdjustment(),
        imageAspect: 16 / 9,
        targetAspect: 1.0,
        presetId: 'ig_square',
        detectedFaces: const [Rect.fromLTWH(0.65, 0.18, 0.22, 0.30)],
      );
      expect(smartCrop.left, greaterThan(0.30));
      expect(smartCrop.aspectPresetId, 'ig_square');

      // 3. Offline AI Text-to-Edit parses Indonesian/English natural-language prompts
      final textRes = FremAiTextEditService.applyOfflinePrompt(
        prompt: 'Hangat seperti senja dramatis dengan bokeh f/1.8 dan grain',
        current: const EditConfig(),
      );
      expect(textRes.usedCloudAi, isFalse);
      expect(textRes.config.color.temperatureK, greaterThan(5500));
      expect(textRes.config.lensBlur.amount, greaterThan(0.3));
      expect(textRes.config.effects.grain, greaterThan(0));

      // 4. AI 2x Super-Resolution Enhance doubles resolution cleanly
      final tmpDir = await Directory.systemTemp.createTemp('frem_enhance_2x_');
      addTearDown(() => tmpDir.delete(recursive: true));
      final lowRes = img.Image(width: 60, height: 40);
      img.fill(lowRes, color: img.ColorRgb8(110, 140, 180));
      final srcFile = File('${tmpDir.path}${Platform.pathSeparator}low.jpg');
      await srcFile.writeAsBytes(img.encodeJpg(lowRes, quality: 85));

      final enhanced = await FremAiEnhanceEngine.enhanceAndUpscale2x(
        sourcePath: srcFile.path,
      );
      addTearDown(() {
        final f = File(enhanced.outputPath);
        if (f.existsSync()) f.deleteSync();
      });
      expect(enhanced.originalWidth, 60);
      expect(enhanced.originalHeight, 40);
      expect(enhanced.enhancedWidth, 120);
      expect(enhanced.enhancedHeight, 80);
      expect(File(enhanced.outputPath).existsSync(), isTrue);
    });

    test('Object Removal top-level Isolate inpaint, Aspect-Preserving Rotation, ML Kit Defringe & EditedThumbCache', () async {
      // 1. Object removal inpaint removes a bright dot on dark uniform photo cleanly
      final bg = img.Image(width: 96, height: 72);
      img.fill(bg, color: img.ColorRgb8(40, 45, 50));
      for (var y = 30; y < 42; y++) {
        for (var x = 42; x < 54; x++) {
          bg.setPixelRgb(x, y, 240, 240, 240);
        }
      }
      final srcBytes = Uint8List.fromList(img.encodeJpg(bg, quality: 95));
      final cleanedBytes = await runFremObjectRemovalInpaint(
        srcBytes,
        const [
          [0.5, 0.5, 0.14],
        ],
      );
      final cleaned = img.decodeImage(cleanedBytes)!;
      expect(cleaned.width, 96);
      expect(cleaned.height, 72);
      // Bright white center dot should now blend down close to surrounding dark color
      expect(cleaned.getPixel(48, 36).r, lessThan(95));

      // 2. Non-square portrait Horizon Rotation (-30 deg) keeps exact 80x120 dimensions & no black corners
      final tmpDir = await Directory.systemTemp.createTemp('frem_rot_test_');
      addTearDown(() => tmpDir.delete(recursive: true));
      final portrait = img.Image(width: 80, height: 120);
      img.fill(portrait, color: img.ColorRgb8(180, 120, 90));
      final pFile = File('${tmpDir.path}${Platform.pathSeparator}p.jpg')
        ..writeAsBytesSync(img.encodeJpg(portrait, quality: 95));
      final rotOut = await FremExportPipeline().export(
        asset: PhotoAsset(
          id: 'rot-1',
          title: 'p',
          fileName: 'p.jpg',
          filePath: pFile.path,
          updatedAt: DateTime.now(),
          isAsset: false,
          width: 80,
          height: 120,
        ),
        config: const EditConfig(lens: LensAdjustment(horizonDegrees: -30.0)),
        options: const ExportOptions(format: ExportFormat.pngTransparent),
        saveToGallery: false,
        onProgress: (_, _) {},
      );
      expect(rotOut.width, 80);
      expect(rotOut.height, 120);
      final rotImg = img.decodePng(await File(rotOut.outputPath).readAsBytes())!;
      // Corner pixel must remain warm photo color (no black rotation triangles!)
      expect(rotImg.getPixel(2, 2).r, greaterThan(140));

      // 3. ML Kit Matte Defringe suppresses red halo pixels on subject rim
      const sz = SubjectMaskEngine.maskSize;
      final rgba = Uint8List(sz * sz * 4);
      final rawMatte = Uint8List(sz * sz);
      for (var y = 0; y < sz; y++) {
        for (var x = 0; x < sz; x++) {
          final inside = x >= 80 && x <= 240 && y >= 60 && y <= 260;
          final onRedHaloRim = !inside && x >= 77 && x <= 243 && y >= 57 && y <= 263;
          final o = (y * sz + x) * 4;
          if (inside) {
            rgba[o] = 30;
            rgba[o + 1] = 30;
            rgba[o + 2] = 35;
            rgba[o + 3] = 255;
            rawMatte[y * sz + x] = 255;
          } else {
            rgba[o] = 215;
            rgba[o + 1] = 30;
            rgba[o + 2] = 30;
            rgba[o + 3] = 255;
            rawMatte[y * sz + x] = onRedHaloRim ? 160 : 0;
          }
        }
      }
      final refined = SubjectMaskEngine.refineMlKitMatte(rawMatte, rgba);
      // Red-contaminated halo pixel at (78, 160) should be pruned well below 160
      expect(refined[160 * sz + 78], lessThan(90));
      // Deep interior subject stays crisp
      expect(refined[160 * sz + 160], greaterThan(230));

      // 4. FremEditedThumbCache detects complex edits & hashes deterministically
      const bgCfg = EditConfig(
        backgroundRemoval: BackgroundRemovalAdjustment(
          mode: BackgroundReplacementMode.color,
          backgroundColorValue: 0xFF2563EB,
        ),
      );
      expect(FremEditedThumbCache.needsRenderedThumbnail(bgCfg), isTrue);
      expect(
        FremEditedThumbCache.keyFor('p1', bgCfg),
        FremEditedThumbCache.keyFor('p1', bgCfg.copyWith(showOriginal: true)),
      );

      // 5. Cloud Studio AI helpers (ClipDrop LaMa mask PNG & Remove.bg alpha matte extraction)
      final maskPng = await FremCloudStudioAiService.buildBinaryMaskPng(
        width: 80,
        height: 60,
        strokes: const [
          [0.5, 0.5, 0.15],
        ],
      );
      final decodedMask = img.decodePng(maskPng)!;
      expect(decodedMask.width, 80);
      expect(decodedMask.height, 60);
      expect(decodedMask.getPixel(40, 30).r, 255); // White masked center
      expect(decodedMask.getPixel(2, 2).r, 0); // Black unmasked corner

      final cutPngImg = img.Image(width: 64, height: 64, numChannels: 4);
      img.fill(cutPngImg, color: img.ColorRgba8(0, 0, 0, 0));
      for (var y = 16; y < 48; y++) {
        for (var x = 16; x < 48; x++) {
          cutPngImg.setPixelRgba(x, y, 200, 180, 160, 255);
        }
      }
      final extractedMatte =
          await FremCloudStudioAiService.extractAlphaMatteFromPng(
        Uint8List.fromList(img.encodePng(cutPngImg)),
      );
      expect(extractedMatte, isNotNull);
      expect(
        extractedMatte!.length,
        SubjectMaskEngine.maskSize * SubjectMaskEngine.maskSize,
      );
      expect(extractedMatte[4 * SubjectMaskEngine.maskSize + 4], 0);
      expect(
        extractedMatte[(SubjectMaskEngine.maskSize ~/ 2) *
                SubjectMaskEngine.maskSize +
            (SubjectMaskEngine.maskSize ~/ 2)],
        255,
      );

      // 6. Optional ClipDrop & Remove.bg API keys in AppPreferencesController
      final prefsContainer = ProviderContainer();
      addTearDown(prefsContainer.dispose);
      final pCtrl = prefsContainer.read(appPreferencesProvider.notifier);
      pCtrl.setClipDropApiKey('cd_test_key');
      pCtrl.setRemoveBgApiKey('rbg_test_key');
      final pState = prefsContainer.read(appPreferencesProvider);
      expect(pState.hasClipDropApiKey, isTrue);
      expect(pState.hasRemoveBgApiKey, isTrue);
      expect(pState.hasCloudBgRemovalKey, isTrue);
      expect(pState.hasAnyCloudAiKey, isTrue);

      // 7. Gemini Generative Object Removal: annotated highlight + seamless masked compositing
      final origImg = img.Image(width: 80, height: 60);
      img.fill(origImg, color: img.ColorRgb8(30, 50, 180)); // Blue original
      final genImg = img.Image(width: 80, height: 60);
      img.fill(genImg, color: img.ColorRgb8(40, 190, 60)); // Green generated fill
      final origBytes = Uint8List.fromList(img.encodeJpg(origImg, quality: 96));
      final genBytes = Uint8List.fromList(img.encodeJpg(genImg, quality: 96));

      final annotated =
          await FremCloudStudioAiService.buildAnnotatedHighlightJpeg(
        originalBytes: origBytes,
        strokes: const [
          [0.5, 0.5, 0.16],
        ],
      );
      final decAnn = img.decodeImage(annotated)!;
      // Center stroke is painted bright magenta (high R, low G)
      expect(decAnn.getPixel(40, 30).r, greaterThan(200));
      expect(decAnn.getPixel(40, 30).g, lessThan(50));

      final blended =
          await FremCloudStudioAiService.compositeSeamlessMaskedFill(
        originalBytes: origBytes,
        generatedBytes: genBytes,
        strokes: const [
          [0.5, 0.5, 0.16],
        ],
      );
      final decBlend = img.decodeImage(blended)!;
      // Center takes green generated fill; corner stays 100% untouched blue original!
      expect(decBlend.getPixel(40, 30).g, greaterThan(150));
      expect(decBlend.getPixel(4, 4).b, greaterThan(150));
      expect(decBlend.getPixel(4, 4).g, lessThan(80));

      // 8. Cloudflare Workers AI 512x512 square context patch prep & seamless merge back
      final wideImg = img.Image(width: 320, height: 200);
      img.fill(wideImg, color: img.ColorRgb8(25, 45, 190)); // Blue base
      final wideBytes = Uint8List.fromList(img.encodeJpg(wideImg, quality: 95));
      final patch = await FremCloudStudioAiService.prepareSquareInpaintPatch(
        originalBytes: wideBytes,
        strokes: const [
          [0.72, 0.50, 0.14],
        ],
      );
      final decPatchImg = img.decodeImage(patch.patchImageBytes)!;
      final decPatchMask = img.decodePng(patch.patchMaskBytes)!;
      expect(decPatchImg.width, 512);
      expect(decPatchImg.height, 512);
      expect(decPatchMask.width, 512);
      expect(decPatchMask.height, 512);

      // Simulate Cloudflare AI returning a 512x512 green inpainted patch
      final fakeCfOut = img.Image(width: 512, height: 512);
      img.fill(fakeCfOut, color: img.ColorRgb8(35, 200, 65));
      final cfMergedBytes =
          await FremCloudStudioAiService.compositeSquarePatchBack(
        originalBytes: wideBytes,
        inpaintedPatchBytes: Uint8List.fromList(img.encodePng(fakeCfOut)),
        cropX: patch.cropX,
        cropY: patch.cropY,
        cropSize: patch.cropSize,
        strokes: const [
          [0.72, 0.50, 0.14],
        ],
      );
      final decCfMerged = img.decodeImage(cfMergedBytes)!;
      expect(decCfMerged.width, 320);
      expect(decCfMerged.height, 200);
      // Erased region at (230, 100) takes green AI fill; far left (15, 100) stays untouched blue!
      expect(decCfMerged.getPixel(230, 100).g, greaterThan(150));
      expect(decCfMerged.getPixel(15, 100).b, greaterThan(150));
      expect(decCfMerged.getPixel(15, 100).g, lessThan(80));

      pCtrl.setCloudflareWorkerUrl('https://frem-ai-worker.demo.workers.dev/');
      expect(
        prefsContainer.read(appPreferencesProvider).cloudflareWorkerUrl,
        'https://frem-ai-worker.demo.workers.dev',
      );
      expect(
        prefsContainer.read(appPreferencesProvider).hasCloudflareWorkerUrl,
        isTrue,
      );
    });
  });
}
