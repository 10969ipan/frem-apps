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
