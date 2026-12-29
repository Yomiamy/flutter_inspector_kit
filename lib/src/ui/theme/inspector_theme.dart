import 'package:flutter/material.dart';

import 'theme_color.dart';
import 'theme_size.dart';

/// Immutable graphite dark theme used internally by the inspector dashboard
/// and detail routes.
///
/// Not exported from `lib/flutter_inspector_kit.dart`: host apps interact with
/// the inspector through its public API while the inspector keeps its own
/// visual identity independent from the host theme.
abstract final class InspectorTheme {
  /// Cached dark [ThemeData] shared across all inspector entry points.
  static final ThemeData dark = _createDark();

  static final Color _primaryContainer = Color.alphaBlend(
    ThemeColor.color2BB5A3.withValues(alpha: ThemeColor.tintAlpha),
    ThemeColor.color1B1F25,
  );

  static final RoundedRectangleBorder _borderedShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(ThemeSize.radius8),
    side: const BorderSide(color: ThemeColor.color2C323B),
  );

  static ThemeData _createDark() => ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: _colorScheme(),
    scaffoldBackgroundColor: ThemeColor.color13161B,
    canvasColor: ThemeColor.color13161B,
    cardColor: ThemeColor.color1B1F25,
    dividerColor: ThemeColor.color2C323B,
    hintColor: ThemeColor.color8A93A0,
    disabledColor: ThemeColor.color8A93A0,
    textTheme: const TextTheme(
      bodySmall: TextStyle(color: ThemeColor.colorA0A8B4),
      labelSmall: TextStyle(color: ThemeColor.colorA0A8B4),
    ),
    appBarTheme: const AppBarThemeData(
      backgroundColor: ThemeColor.color13161B,
      foregroundColor: ThemeColor.colorE6E9EE,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    tabBarTheme: _tabBarTheme(),
    badgeTheme: const BadgeThemeData(
      backgroundColor: ThemeColor.colorF07676,
      textColor: ThemeColor.color13161B,
    ),
    inputDecorationTheme: _inputDecorationTheme(),
    chipTheme: _chipTheme(),
    cardTheme: CardThemeData(
      color: ThemeColor.color1B1F25,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: _borderedShape,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: ThemeColor.color1B1F25,
      surfaceTintColor: Colors.transparent,
      shape: _borderedShape,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: ThemeColor.color1B1F25,
      modalBackgroundColor: ThemeColor.color1B1F25,
      surfaceTintColor: Colors.transparent,
    ),
    dividerTheme: const DividerThemeData(
      color: ThemeColor.color2C323B,
      thickness: 1,
    ),
  );

  static TabBarThemeData _tabBarTheme() => TabBarThemeData(
    indicatorSize: TabBarIndicatorSize.tab,
    indicator: BoxDecoration(
      color: ThemeColor.color2BB5A3,
      borderRadius: BorderRadius.circular(ThemeSize.radius8),
    ),
    labelColor: ThemeColor.color13161B,
    unselectedLabelColor: ThemeColor.colorA0A8B4,
    dividerColor: ThemeColor.color2C323B,
  );

  static ColorScheme _colorScheme() => ColorScheme.dark(
    surface: ThemeColor.color13161B,
    onSurface: ThemeColor.colorE6E9EE,
    onSurfaceVariant: ThemeColor.colorA0A8B4,
    surfaceContainerLowest: ThemeColor.color13161B,
    surfaceContainerLow: ThemeColor.color1B1F25,
    surfaceContainer: ThemeColor.color1B1F25,
    surfaceContainerHigh: ThemeColor.color1B1F25,
    surfaceContainerHighest: ThemeColor.color1B1F25,
    primary: ThemeColor.color2BB5A3,
    onPrimary: ThemeColor.color13161B,
    primaryContainer: _primaryContainer,
    onPrimaryContainer: ThemeColor.color2BB5A3,
    secondary: ThemeColor.color2BB5A3,
    onSecondary: ThemeColor.color13161B,
    secondaryContainer: _primaryContainer,
    onSecondaryContainer: ThemeColor.color2BB5A3,
    error: ThemeColor.colorF07676,
    onError: ThemeColor.color13161B,
    outline: ThemeColor.color2C323B,
    outlineVariant: ThemeColor.color2C323B,
  );

  static OutlineInputBorder _inputBorder(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(ThemeSize.radius8),
    borderSide: BorderSide(color: color),
  );

  static InputDecorationThemeData _inputDecorationTheme() =>
      InputDecorationThemeData(
        filled: true,
        fillColor: ThemeColor.color1B1F25,
        hintStyle: const TextStyle(color: ThemeColor.color8A93A0),
        labelStyle: const TextStyle(color: ThemeColor.colorA0A8B4),
        prefixIconColor: ThemeColor.colorA0A8B4,
        suffixIconColor: ThemeColor.colorA0A8B4,
        border: _inputBorder(ThemeColor.color2C323B),
        enabledBorder: _inputBorder(ThemeColor.color2C323B),
        disabledBorder: _inputBorder(ThemeColor.color2C323B),
        focusedBorder: _inputBorder(ThemeColor.color2BB5A3),
        errorBorder: _inputBorder(ThemeColor.colorF07676),
        focusedErrorBorder: _inputBorder(ThemeColor.colorF07676),
      );

  static ChipThemeData _chipTheme() => ChipThemeData(
    backgroundColor: ThemeColor.color1B1F25,
    selectedColor: ThemeColor.color2BB5A3.withValues(
      alpha: ThemeColor.tintAlpha,
    ),
    checkmarkColor: ThemeColor.color2BB5A3,
    surfaceTintColor: Colors.transparent,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(ThemeSize.radius8),
    ),
    side: WidgetStateBorderSide.resolveWith((states) {
      final color = states.contains(WidgetState.selected)
          ? ThemeColor.color2BB5A3
          : ThemeColor.color2C323B;
      return BorderSide(color: color);
    }),
    labelStyle: TextStyle(
      fontWeight: FontWeight.w500,
      color: WidgetStateColor.resolveWith((states) {
        return states.contains(WidgetState.selected)
            ? ThemeColor.color2BB5A3
            : ThemeColor.colorE6E9EE;
      }),
    ),
  );
}
