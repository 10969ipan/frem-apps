import 'package:flutter/material.dart';

import 'frem_colors.dart';
import 'frem_tokens.dart';
import 'frem_typography.dart';

abstract final class FremTheme {
  static final ThemeData darkTheme = _buildDark();
  static final ThemeData lightTheme = _buildLight();

  static ThemeData dark() => darkTheme;
  static ThemeData light() => lightTheme;

  static ThemeData _buildDark() {
    const scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: FremColors.darkPrimary,
      onPrimary: FremColors.darkOnPrimary,
      primaryContainer: FremColors.darkPrimaryContainer,
      onPrimaryContainer: FremColors.darkOnPrimaryContainer,
      secondary: FremColors.darkSecondary,
      onSecondary: FremColors.darkOnSecondary,
      secondaryContainer: FremColors.darkSecondaryContainer,
      onSecondaryContainer: FremColors.darkOnSecondaryContainer,
      tertiary: FremColors.darkTertiary,
      onTertiary: FremColors.darkOnTertiary,
      tertiaryContainer: FremColors.darkTertiaryContainer,
      onTertiaryContainer: FremColors.darkOnTertiaryContainer,
      error: FremColors.darkError,
      onError: FremColors.darkOnError,
      errorContainer: FremColors.darkErrorContainer,
      onErrorContainer: FremColors.darkOnErrorContainer,
      surface: FremColors.darkSurface,
      surfaceDim: FremColors.darkSurfaceDim,
      surfaceContainerLowest: FremColors.darkSurfaceContainerLowest,
      surfaceContainerLow: FremColors.darkSurfaceContainerLow,
      surfaceContainer: FremColors.darkSurfaceContainer,
      surfaceContainerHigh: FremColors.darkSurfaceContainerHigh,
      surfaceContainerHighest: FremColors.darkSurfaceContainerHighest,
      onSurface: FremColors.darkOnSurface,
      onSurfaceVariant: FremColors.darkOnSurfaceVariant,
      outline: FremColors.darkOutline,
      outlineVariant: FremColors.darkOutlineVariant,
    );

    return _buildTheme(scheme);
  }

  static ThemeData _buildLight() {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: FremColors.lightPrimary,
      onPrimary: FremColors.lightOnPrimary,
      primaryContainer: FremColors.lightPrimaryContainer,
      onPrimaryContainer: FremColors.lightOnPrimaryContainer,
      secondary: FremColors.lightSecondary,
      onSecondary: FremColors.lightOnSecondary,
      secondaryContainer: FremColors.lightSecondaryContainer,
      onSecondaryContainer: FremColors.lightOnSecondaryContainer,
      tertiary: FremColors.lightTertiary,
      onTertiary: FremColors.lightOnTertiary,
      tertiaryContainer: FremColors.lightTertiaryContainer,
      onTertiaryContainer: FremColors.lightOnTertiaryContainer,
      error: FremColors.lightError,
      onError: FremColors.lightOnError,
      errorContainer: FremColors.lightErrorContainer,
      onErrorContainer: FremColors.lightOnErrorContainer,
      surface: FremColors.lightSurface,
      surfaceDim: FremColors.lightSurfaceDim,
      surfaceContainerLowest: FremColors.lightSurfaceContainerLowest,
      surfaceContainerLow: FremColors.lightSurfaceContainerLow,
      surfaceContainer: FremColors.lightSurfaceContainer,
      surfaceContainerHigh: FremColors.lightSurfaceContainerHigh,
      surfaceContainerHighest: FremColors.lightSurfaceContainerHighest,
      onSurface: FremColors.lightOnSurface,
      onSurfaceVariant: FremColors.lightOnSurfaceVariant,
      outline: FremColors.lightOutline,
      outlineVariant: FremColors.lightOutlineVariant,
    );

    return _buildTheme(scheme);
  }

  static ThemeData _buildTheme(ColorScheme scheme) {
    final instant = ButtonStyle(
      animationDuration: Duration.zero,
      overlayColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.pressed) ? Colors.transparent : null,
      ),
    );
    return ThemeData(
      textButtonTheme: TextButtonThemeData(style: instant),
      outlinedButtonTheme: OutlinedButtonThemeData(style: instant),
      iconButtonTheme: IconButtonThemeData(style: instant),
      elevatedButtonTheme: ElevatedButtonThemeData(style: instant),
      useMaterial3: true,
      splashFactory: NoSplash.splashFactory,
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      pageTransitionsTheme: PageTransitionsTheme(
        builders: {
          for (final platform in TargetPlatform.values)
            platform: const _InstantPage(),
        },
      ),
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      iconTheme: IconThemeData(
        color: scheme.onSurface,
        weight: 350,
        grade: 0,
        opticalSize: 24,
      ),
      textTheme: FremTypography.textTheme(
        scheme.onSurface,
        scheme.onSurfaceVariant,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 48,
      ),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainerLow,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(FremRadius.md),
          side: BorderSide(color: scheme.outlineVariant, width: 1),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: scheme.primaryContainer,
        inactiveTrackColor: scheme.surfaceContainerHighest,
        thumbColor: scheme.primary,
        overlayShape: SliderComponentShape.noOverlay,
        trackHeight: 2,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: instant.merge(
          FilledButton.styleFrom(
            backgroundColor: scheme.primaryContainer,
            foregroundColor: scheme.onPrimaryContainer,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(FremRadius.base),
            ),
          ),
        ),
      ),
    );
  }
}

class _InstantPage extends PageTransitionsBuilder {
  const _InstantPage();

  @override
  Duration get transitionDuration => Duration.zero;

  @override
  Duration get reverseTransitionDuration => Duration.zero;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => child;
}
