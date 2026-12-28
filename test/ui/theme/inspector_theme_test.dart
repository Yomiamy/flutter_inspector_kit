import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_inspector_kit/src/ui/theme/theme.dart';
import 'package:flutter_test/flutter_test.dart';

class _Data {
  static const double wcagAaThreshold = 4.5;
  static const String selectedFilterLabel = 'Filter Selected';
  static const String unselectedFilterLabel = 'Filter Unselected';
  static const String selectedChoiceLabel = 'Choice Selected';
  static const String unselectedChoiceLabel = 'Choice Unselected';
}

double _contrastRatio(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  final lighter = math.max(l1, l2);
  final darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  group('InspectorTheme.dark', () {
    test('returns a cached singleton dark Material 3 ThemeData', () {
      final first = InspectorTheme.dark;
      final second = InspectorTheme.dark;

      expect(identical(first, second), isTrue);
      expect(first.useMaterial3, isTrue);
      expect(first.brightness, Brightness.dark);
    });

    test('configures graphite surfaces, colorScheme, and legacy compatibility '
        'colors', () {
      final theme = InspectorTheme.dark;
      final scheme = theme.colorScheme;
      final expectedPrimaryContainer = Color.alphaBlend(
        ThemeColor.color2BB5A3.withValues(alpha: ThemeColor.tintAlpha),
        ThemeColor.color1B1F25,
      );

      expect(theme.scaffoldBackgroundColor, ThemeColor.color13161B);
      expect(theme.canvasColor, ThemeColor.color13161B);
      expect(theme.cardColor, ThemeColor.color1B1F25);
      expect(theme.dividerColor, ThemeColor.color2C323B);
      expect(theme.hintColor, ThemeColor.color8A93A0);
      expect(theme.disabledColor, ThemeColor.color8A93A0);

      expect(scheme.surface, ThemeColor.color13161B);
      expect(scheme.onSurface, ThemeColor.colorE6E9EE);
      expect(scheme.onSurfaceVariant, ThemeColor.colorA0A8B4);
      expect(scheme.surfaceContainerLowest, ThemeColor.color13161B);
      expect(scheme.surfaceContainerLow, ThemeColor.color1B1F25);
      expect(scheme.surfaceContainer, ThemeColor.color1B1F25);
      expect(scheme.surfaceContainerHigh, ThemeColor.color1B1F25);
      expect(scheme.surfaceContainerHighest, ThemeColor.color1B1F25);
      expect(scheme.primary, ThemeColor.color2BB5A3);
      expect(scheme.onPrimary, ThemeColor.color13161B);
      expect(scheme.primaryContainer, expectedPrimaryContainer);
      expect(scheme.onPrimaryContainer, ThemeColor.color2BB5A3);
      expect(scheme.secondary, ThemeColor.color2BB5A3);
      expect(scheme.onSecondary, ThemeColor.color13161B);
      expect(scheme.secondaryContainer, expectedPrimaryContainer);
      expect(scheme.onSecondaryContainer, ThemeColor.color2BB5A3);
      expect(scheme.error, ThemeColor.colorF07676);
      expect(scheme.onError, ThemeColor.color13161B);
      expect(scheme.outline, ThemeColor.color2C323B);
      expect(scheme.outlineVariant, ThemeColor.color2C323B);

      expect(
        _contrastRatio(scheme.onSurface, scheme.primaryContainer),
        greaterThanOrEqualTo(_Data.wcagAaThreshold),
      );
    });

    test(
      'configures component themes and disables Material 3 surface tint',
      () {
        final theme = InspectorTheme.dark;

        expect(theme.appBarTheme.backgroundColor, ThemeColor.color13161B);
        expect(theme.appBarTheme.foregroundColor, ThemeColor.colorE6E9EE);
        expect(theme.appBarTheme.surfaceTintColor, Colors.transparent);
        expect(theme.appBarTheme.elevation, 0);
        expect(theme.appBarTheme.scrolledUnderElevation, 0);

        expect(theme.tabBarTheme.indicatorSize, TabBarIndicatorSize.tab);
        expect(theme.tabBarTheme.labelColor, ThemeColor.color13161B);
        expect(theme.tabBarTheme.unselectedLabelColor, ThemeColor.colorA0A8B4);
        expect(theme.tabBarTheme.dividerColor, ThemeColor.color2C323B);
        expect(theme.tabBarTheme.indicator, isA<BoxDecoration>());
        final indicator = theme.tabBarTheme.indicator as BoxDecoration;
        expect(indicator.color, ThemeColor.color2BB5A3);

        expect(theme.badgeTheme.backgroundColor, ThemeColor.colorF07676);
        expect(theme.badgeTheme.textColor, ThemeColor.color13161B);

        expect(theme.inputDecorationTheme.filled, isTrue);
        expect(theme.inputDecorationTheme.fillColor, ThemeColor.color1B1F25);
        expect(
          theme.inputDecorationTheme.hintStyle?.color,
          ThemeColor.color8A93A0,
        );
        expect(
          theme.inputDecorationTheme.labelStyle?.color,
          ThemeColor.colorA0A8B4,
        );
        expect(
          theme.inputDecorationTheme.prefixIconColor,
          ThemeColor.colorA0A8B4,
        );
        expect(
          theme.inputDecorationTheme.suffixIconColor,
          ThemeColor.colorA0A8B4,
        );
        expect(
          theme.inputDecorationTheme.focusedBorder?.borderSide.color,
          ThemeColor.color2BB5A3,
        );
        expect(
          theme.inputDecorationTheme.enabledBorder?.borderSide.color,
          ThemeColor.color2C323B,
        );
        expect(
          theme.inputDecorationTheme.disabledBorder?.borderSide.color,
          ThemeColor.color2C323B,
        );
        expect(
          theme.inputDecorationTheme.errorBorder?.borderSide.color,
          ThemeColor.colorF07676,
        );

        expect(theme.chipTheme.labelStyle?.fontWeight, FontWeight.w500);
        expect(theme.chipTheme.surfaceTintColor, Colors.transparent);

        expect(theme.cardTheme.color, ThemeColor.color1B1F25);
        expect(theme.cardTheme.surfaceTintColor, Colors.transparent);
        expect(theme.cardTheme.elevation, 0);

        expect(theme.dialogTheme.backgroundColor, ThemeColor.color1B1F25);
        expect(theme.dialogTheme.surfaceTintColor, Colors.transparent);

        expect(theme.bottomSheetTheme.backgroundColor, ThemeColor.color1B1F25);
        expect(
          theme.bottomSheetTheme.modalBackgroundColor,
          ThemeColor.color1B1F25,
        );
        expect(theme.bottomSheetTheme.surfaceTintColor, Colors.transparent);

        expect(theme.dividerTheme.color, ThemeColor.color2C323B);
        expect(theme.dividerTheme.thickness, 1);

        expect(theme.textTheme.bodyMedium?.color, ThemeColor.colorE6E9EE);
        expect(theme.textTheme.bodySmall?.color, ThemeColor.colorA0A8B4);
        expect(theme.textTheme.labelSmall?.color, ThemeColor.colorA0A8B4);
      },
    );

    testWidgets(
      'FilterChip and ChoiceChip resolve selected and unselected label and '
      'border colors',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: InspectorTheme.dark,
            home: Scaffold(
              body: Wrap(
                children: [
                  FilterChip(
                    label: const Text(_Data.selectedFilterLabel),
                    selected: true,
                    onSelected: (_) {},
                  ),
                  FilterChip(
                    label: const Text(_Data.unselectedFilterLabel),
                    selected: false,
                    onSelected: (_) {},
                  ),
                  ChoiceChip(
                    label: const Text(_Data.selectedChoiceLabel),
                    selected: true,
                    onSelected: (_) {},
                  ),
                  ChoiceChip(
                    label: const Text(_Data.unselectedChoiceLabel),
                    selected: false,
                    onSelected: (_) {},
                  ),
                ],
              ),
            ),
          ),
        );

        Color? labelColorOf(String text) =>
            DefaultTextStyle.of(tester.element(find.text(text))).style.color;

        expect(labelColorOf(_Data.selectedFilterLabel), ThemeColor.color2BB5A3);
        expect(
          labelColorOf(_Data.unselectedFilterLabel),
          ThemeColor.colorE6E9EE,
        );
        expect(labelColorOf(_Data.selectedChoiceLabel), ThemeColor.color2BB5A3);
        expect(
          labelColorOf(_Data.unselectedChoiceLabel),
          ThemeColor.colorE6E9EE,
        );

        final side = InspectorTheme.dark.chipTheme.side;
        expect(side, isA<WidgetStateBorderSide>());
        final selectedSide = WidgetStateProperty.resolveAs<BorderSide?>(side, {
          WidgetState.selected,
        });
        final unselectedSide = WidgetStateProperty.resolveAs<BorderSide?>(
          side,
          const <WidgetState>{},
        );
        expect(selectedSide?.color, ThemeColor.color2BB5A3);
        expect(unselectedSide?.color, ThemeColor.color2C323B);
      },
    );
  });
}
