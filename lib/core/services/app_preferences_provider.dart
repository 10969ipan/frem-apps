import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/export_options.dart';

class AppPreferencesState {
  const AppPreferencesState({
    this.themeMode = ThemeMode.dark,
    this.locale = const Locale('id'),
    this.defaultExportFormat = ExportFormat.pngTransparent,
    this.defaultColorSpace = ExportColorSpace.displayP3,
    this.saveRawCopy = true,
    this.autoDetectSubject = true,
    this.autoSaveEditHistory = true,
  });

  final ThemeMode themeMode;
  final Locale locale;
  final ExportFormat defaultExportFormat;
  final ExportColorSpace defaultColorSpace;
  final bool saveRawCopy;
  final bool autoDetectSubject;
  final bool autoSaveEditHistory;

  AppPreferencesState copyWith({
    ThemeMode? themeMode,
    Locale? locale,
    ExportFormat? defaultExportFormat,
    ExportColorSpace? defaultColorSpace,
    bool? saveRawCopy,
    bool? autoDetectSubject,
    bool? autoSaveEditHistory,
  }) {
    return AppPreferencesState(
      themeMode: themeMode ?? this.themeMode,
      locale: locale ?? this.locale,
      defaultExportFormat: defaultExportFormat ?? this.defaultExportFormat,
      defaultColorSpace: defaultColorSpace ?? this.defaultColorSpace,
      saveRawCopy: saveRawCopy ?? this.saveRawCopy,
      autoDetectSubject: autoDetectSubject ?? this.autoDetectSubject,
      autoSaveEditHistory: autoSaveEditHistory ?? this.autoSaveEditHistory,
    );
  }
}

class AppPreferencesController extends Notifier<AppPreferencesState> {
  @override
  AppPreferencesState build() => const AppPreferencesState();

  void setThemeMode(ThemeMode mode) => state = state.copyWith(themeMode: mode);
  void setLocale(Locale locale) => state = state.copyWith(locale: locale);
  void setSaveRawCopy(bool value) => state = state.copyWith(saveRawCopy: value);
  void setAutoDetectSubject(bool value) =>
      state = state.copyWith(autoDetectSubject: value);
  void setAutoSaveEditHistory(bool value) =>
      state = state.copyWith(autoSaveEditHistory: value);
}

final appPreferencesProvider =
    NotifierProvider<AppPreferencesController, AppPreferencesState>(
  AppPreferencesController.new,
);
