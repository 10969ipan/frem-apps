import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_id.dart';
import 'app_localizations_ja.dart';
import 'app_localizations_ko.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('id'),
    Locale('ja'),
    Locale('ko'),
    Locale('zh'),
  ];

  /// No description provided for @appName.
  ///
  /// In id, this message translates to:
  /// **'Frem'**
  String get appName;

  /// No description provided for @tagline.
  ///
  /// In id, this message translates to:
  /// **'Precision edits, effortless flow.'**
  String get tagline;

  /// No description provided for @startEditing.
  ///
  /// In id, this message translates to:
  /// **'Mulai Mengedit'**
  String get startEditing;

  /// No description provided for @skip.
  ///
  /// In id, this message translates to:
  /// **'Lewati'**
  String get skip;

  /// No description provided for @selectLanguageTitle.
  ///
  /// In id, this message translates to:
  /// **'Pilih Bahasa'**
  String get selectLanguageTitle;

  /// No description provided for @selectLanguageSubtitle.
  ///
  /// In id, this message translates to:
  /// **'Bahasa dapat diubah kapan saja melalui Pengaturan.'**
  String get selectLanguageSubtitle;

  /// No description provided for @continueToStudio.
  ///
  /// In id, this message translates to:
  /// **'Lanjutkan ke Studio'**
  String get continueToStudio;

  /// No description provided for @navHome.
  ///
  /// In id, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navEdit.
  ///
  /// In id, this message translates to:
  /// **'Edit'**
  String get navEdit;

  /// No description provided for @navGallery.
  ///
  /// In id, this message translates to:
  /// **'Galeri'**
  String get navGallery;

  /// No description provided for @navSettings.
  ///
  /// In id, this message translates to:
  /// **'Pengaturan'**
  String get navSettings;

  /// No description provided for @tabLight.
  ///
  /// In id, this message translates to:
  /// **'Cahaya'**
  String get tabLight;

  /// No description provided for @tabColor.
  ///
  /// In id, this message translates to:
  /// **'Warna'**
  String get tabColor;

  /// No description provided for @tabMasking.
  ///
  /// In id, this message translates to:
  /// **'Masking'**
  String get tabMasking;

  /// No description provided for @tabLens.
  ///
  /// In id, this message translates to:
  /// **'Lensa'**
  String get tabLens;

  /// No description provided for @tabPreset.
  ///
  /// In id, this message translates to:
  /// **'Preset'**
  String get tabPreset;

  /// No description provided for @exportAction.
  ///
  /// In id, this message translates to:
  /// **'Ekspor'**
  String get exportAction;

  /// No description provided for @exportPhotoTitle.
  ///
  /// In id, this message translates to:
  /// **'Ekspor Foto'**
  String get exportPhotoTitle;

  /// No description provided for @exportingTitle.
  ///
  /// In id, this message translates to:
  /// **'Mengekspor'**
  String get exportingTitle;

  /// No description provided for @exportDoneTitle.
  ///
  /// In id, this message translates to:
  /// **'Ekspor Selesai'**
  String get exportDoneTitle;

  /// No description provided for @savedToGallery.
  ///
  /// In id, this message translates to:
  /// **'Tersimpan ke Galeri'**
  String get savedToGallery;

  /// No description provided for @saveToGallery.
  ///
  /// In id, this message translates to:
  /// **'Simpan ke Galeri'**
  String get saveToGallery;

  /// No description provided for @share.
  ///
  /// In id, this message translates to:
  /// **'Bagikan'**
  String get share;

  /// No description provided for @cancel.
  ///
  /// In id, this message translates to:
  /// **'Batalkan'**
  String get cancel;

  /// No description provided for @settingsTitle.
  ///
  /// In id, this message translates to:
  /// **'Pengaturan'**
  String get settingsTitle;

  /// No description provided for @recentEdits.
  ///
  /// In id, this message translates to:
  /// **'Hasil Edit Terakhir'**
  String get recentEdits;

  /// No description provided for @recentGalleryPhotos.
  ///
  /// In id, this message translates to:
  /// **'Foto Terbaru di Galeri'**
  String get recentGalleryPhotos;

  /// No description provided for @viewAll.
  ///
  /// In id, this message translates to:
  /// **'Lihat Semua'**
  String get viewAll;

  /// No description provided for @tapToEdit.
  ///
  /// In id, this message translates to:
  /// **'Ketuk untuk Edit'**
  String get tapToEdit;

  /// No description provided for @recommendedPresets.
  ///
  /// In id, this message translates to:
  /// **'Rekomendasi Preset Terakhir'**
  String get recommendedPresets;

  /// No description provided for @beforeLabel.
  ///
  /// In id, this message translates to:
  /// **'Sebelum'**
  String get beforeLabel;

  /// No description provided for @afterLabel.
  ///
  /// In id, this message translates to:
  /// **'Sesudah'**
  String get afterLabel;

  /// No description provided for @sliderMode.
  ///
  /// In id, this message translates to:
  /// **'Slider'**
  String get sliderMode;

  /// No description provided for @rgbCurveMode.
  ///
  /// In id, this message translates to:
  /// **'Kurva RGB'**
  String get rgbCurveMode;

  /// No description provided for @autoLabel.
  ///
  /// In id, this message translates to:
  /// **'Auto'**
  String get autoLabel;

  /// No description provided for @resetLabel.
  ///
  /// In id, this message translates to:
  /// **'Reset'**
  String get resetLabel;

  /// No description provided for @exposureLabel.
  ///
  /// In id, this message translates to:
  /// **'Eksposur'**
  String get exposureLabel;

  /// No description provided for @contrastLabel.
  ///
  /// In id, this message translates to:
  /// **'Kontras'**
  String get contrastLabel;

  /// No description provided for @highlightsLabel.
  ///
  /// In id, this message translates to:
  /// **'Highlight'**
  String get highlightsLabel;

  /// No description provided for @shadowsLabel.
  ///
  /// In id, this message translates to:
  /// **'Bayangan'**
  String get shadowsLabel;

  /// No description provided for @colorGradingHsl.
  ///
  /// In id, this message translates to:
  /// **'Color Grading & HSL'**
  String get colorGradingHsl;

  /// No description provided for @temperatureLabel.
  ///
  /// In id, this message translates to:
  /// **'Temperatur'**
  String get temperatureLabel;

  /// No description provided for @saturationVibrance.
  ///
  /// In id, this message translates to:
  /// **'Saturasi / Vibrance'**
  String get saturationVibrance;

  /// No description provided for @selectiveMaskingTitle.
  ///
  /// In id, this message translates to:
  /// **'Layer Masking Selektif'**
  String get selectiveMaskingTitle;

  /// No description provided for @addMask.
  ///
  /// In id, this message translates to:
  /// **'Tambah Mask'**
  String get addMask;

  /// No description provided for @skyAiDetect.
  ///
  /// In id, this message translates to:
  /// **'Langit · AI Deteksi'**
  String get skyAiDetect;

  /// No description provided for @linearGradientBottom.
  ///
  /// In id, this message translates to:
  /// **'Gradien Linear Bawah'**
  String get linearGradientBottom;

  /// No description provided for @autoBgRemovalAi.
  ///
  /// In id, this message translates to:
  /// **'Hapus Latar Otomatis · AI'**
  String get autoBgRemovalAi;

  /// No description provided for @readyLabel.
  ///
  /// In id, this message translates to:
  /// **'Siap'**
  String get readyLabel;

  /// No description provided for @bgTransparent.
  ///
  /// In id, this message translates to:
  /// **'Transparan'**
  String get bgTransparent;

  /// No description provided for @bgBlack.
  ///
  /// In id, this message translates to:
  /// **'Hitam'**
  String get bgBlack;

  /// No description provided for @bgWhite.
  ///
  /// In id, this message translates to:
  /// **'Putih'**
  String get bgWhite;

  /// No description provided for @bgBlur.
  ///
  /// In id, this message translates to:
  /// **'Blur'**
  String get bgBlur;

  /// No description provided for @refineEdge.
  ///
  /// In id, this message translates to:
  /// **'Perhalus Tepi'**
  String get refineEdge;

  /// No description provided for @restoreArea.
  ///
  /// In id, this message translates to:
  /// **'Pulihkan Area'**
  String get restoreArea;

  /// No description provided for @edgeSmoothness.
  ///
  /// In id, this message translates to:
  /// **'Kehalusan Tepi'**
  String get edgeSmoothness;

  /// No description provided for @geometryAndLens.
  ///
  /// In id, this message translates to:
  /// **'Geometri & Lensa'**
  String get geometryAndLens;

  /// No description provided for @autoCenterRotate.
  ///
  /// In id, this message translates to:
  /// **'Auto Center Rotasi'**
  String get autoCenterRotate;

  /// No description provided for @horizonRotation.
  ///
  /// In id, this message translates to:
  /// **'Rotasi Horizon'**
  String get horizonRotation;

  /// No description provided for @straightLabel.
  ///
  /// In id, this message translates to:
  /// **'Lurus'**
  String get straightLabel;

  /// No description provided for @lensDistortionFix.
  ///
  /// In id, this message translates to:
  /// **'Koreksi Distorsi Lensa'**
  String get lensDistortionFix;

  /// No description provided for @chromaticAberrationFix.
  ///
  /// In id, this message translates to:
  /// **'Hapus Aberasi Kromatik'**
  String get chromaticAberrationFix;

  /// No description provided for @filterAll.
  ///
  /// In id, this message translates to:
  /// **'Semua'**
  String get filterAll;

  /// No description provided for @filterFilm.
  ///
  /// In id, this message translates to:
  /// **'Film'**
  String get filterFilm;

  /// No description provided for @filterMono.
  ///
  /// In id, this message translates to:
  /// **'Mono'**
  String get filterMono;

  /// No description provided for @filterCustom.
  ///
  /// In id, this message translates to:
  /// **'Kustom'**
  String get filterCustom;

  /// No description provided for @savePreset.
  ///
  /// In id, this message translates to:
  /// **'Simpan'**
  String get savePreset;

  /// No description provided for @filterIntensity.
  ///
  /// In id, this message translates to:
  /// **'Intensitas Filter'**
  String get filterIntensity;

  /// No description provided for @readyToExport.
  ///
  /// In id, this message translates to:
  /// **'Siap Ekspor'**
  String get readyToExport;

  /// No description provided for @savedEdits.
  ///
  /// In id, this message translates to:
  /// **'Hasil Edit Tersimpan'**
  String get savedEdits;

  /// No description provided for @selectAll.
  ///
  /// In id, this message translates to:
  /// **'Pilih Semua'**
  String get selectAll;

  /// No description provided for @rawAdaptationTitle.
  ///
  /// In id, this message translates to:
  /// **'Adaptasi Warna RAW Otomatis'**
  String get rawAdaptationTitle;

  /// No description provided for @rawAdaptationSubtitle.
  ///
  /// In id, this message translates to:
  /// **'Samakan tone meski profil RAW berbeda'**
  String get rawAdaptationSubtitle;

  /// No description provided for @pasteAll.
  ///
  /// In id, this message translates to:
  /// **'Tempel Semua'**
  String get pasteAll;

  /// No description provided for @removeBackground.
  ///
  /// In id, this message translates to:
  /// **'Hapus Latar'**
  String get removeBackground;

  /// No description provided for @fileFormat.
  ///
  /// In id, this message translates to:
  /// **'Format File'**
  String get fileFormat;

  /// No description provided for @resolutionLabel.
  ///
  /// In id, this message translates to:
  /// **'Resolusi'**
  String get resolutionLabel;

  /// No description provided for @originalLabel.
  ///
  /// In id, this message translates to:
  /// **'Asli'**
  String get originalLabel;

  /// No description provided for @compressionQuality.
  ///
  /// In id, this message translates to:
  /// **'Kualitas Kompresi'**
  String get compressionQuality;

  /// No description provided for @keepTransparency.
  ///
  /// In id, this message translates to:
  /// **'Pertahankan Transparansi Latar'**
  String get keepTransparency;

  /// No description provided for @includeExif.
  ///
  /// In id, this message translates to:
  /// **'Sertakan Metadata EXIF'**
  String get includeExif;

  /// No description provided for @displayP3Profile.
  ///
  /// In id, this message translates to:
  /// **'Profil Warna Display P3'**
  String get displayP3Profile;

  /// No description provided for @viewInGallery.
  ///
  /// In id, this message translates to:
  /// **'Lihat di Galeri'**
  String get viewInGallery;

  /// No description provided for @renderingDisplayP3.
  ///
  /// In id, this message translates to:
  /// **'Merender warna Display P3...'**
  String get renderingDisplayP3;

  /// No description provided for @exportAndColor.
  ///
  /// In id, this message translates to:
  /// **'Ekspor & Warna'**
  String get exportAndColor;

  /// No description provided for @defaultExportFormat.
  ///
  /// In id, this message translates to:
  /// **'Format Ekspor Default'**
  String get defaultExportFormat;

  /// No description provided for @colorSpaceLabel.
  ///
  /// In id, this message translates to:
  /// **'Ruang Warna'**
  String get colorSpaceLabel;

  /// No description provided for @saveRawCopy.
  ///
  /// In id, this message translates to:
  /// **'Simpan Salinan RAW (DNG)'**
  String get saveRawCopy;

  /// No description provided for @aiAndAutomation.
  ///
  /// In id, this message translates to:
  /// **'AI & Otomatisasi'**
  String get aiAndAutomation;

  /// No description provided for @autoDetectSubject.
  ///
  /// In id, this message translates to:
  /// **'Deteksi Subjek Otomatis'**
  String get autoDetectSubject;

  /// No description provided for @autoSaveHistory.
  ///
  /// In id, this message translates to:
  /// **'Simpan Riwayat Edit Otomatis'**
  String get autoSaveHistory;

  /// No description provided for @appearanceAndStorage.
  ///
  /// In id, this message translates to:
  /// **'Tampilan & Penyimpanan'**
  String get appearanceAndStorage;

  /// No description provided for @displayMode.
  ///
  /// In id, this message translates to:
  /// **'Mode Tampilan'**
  String get displayMode;

  /// No description provided for @darkLabel.
  ///
  /// In id, this message translates to:
  /// **'Gelap'**
  String get darkLabel;

  /// No description provided for @lightLabel.
  ///
  /// In id, this message translates to:
  /// **'Terang'**
  String get lightLabel;

  /// No description provided for @systemLabel.
  ///
  /// In id, this message translates to:
  /// **'Sistem'**
  String get systemLabel;

  /// No description provided for @languageLabel.
  ///
  /// In id, this message translates to:
  /// **'Bahasa'**
  String get languageLabel;

  /// No description provided for @previewCache.
  ///
  /// In id, this message translates to:
  /// **'Cache Pratinjau'**
  String get previewCache;

  /// No description provided for @clearLabel.
  ///
  /// In id, this message translates to:
  /// **'Bersihkan'**
  String get clearLabel;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'id', 'ja', 'ko', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'id':
      return AppLocalizationsId();
    case 'ja':
      return AppLocalizationsJa();
    case 'ko':
      return AppLocalizationsKo();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
