import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_inspector_kit/src/ui/theme/theme_color.dart';
import 'package:flutter_test/flutter_test.dart';

class _Data {
  static const double wcagAaThreshold = 4.5;

  static const Map<String, Color> solidBackgrounds = {
    'panel (#13161B)': ThemeColor.color13161B,
    'card (#1B1F25)': ThemeColor.color1B1F25,
  };

  static const Map<String, Color> allForegrounds = {
    'primary text (#E6E9EE)': ThemeColor.colorE6E9EE,
    'secondary text (#A0A8B4)': ThemeColor.colorA0A8B4,
    'hint text (#8A93A0)': ThemeColor.color8A93A0,
    'accent teal (#2BB5A3)': ThemeColor.color2BB5A3,
    'success (#62CF8C)': ThemeColor.color62CF8C,
    'warning (#EDB13A)': ThemeColor.colorEDB13A,
    'client error 4xx (#EE8C48)': ThemeColor.colorEE8C48,
    'error 5xx (#F07676)': ThemeColor.colorF07676,
    'info 3xx (#62A8EC)': ThemeColor.color62A8EC,
  };

  /// All foregrounds permitted on their own 16% tint background
  /// (excludes hint text #8A93A0 per spec).
  static const Map<String, Color> tintableForegrounds = {
    'primary text (#E6E9EE)': ThemeColor.colorE6E9EE,
    'secondary text (#A0A8B4)': ThemeColor.colorA0A8B4,
    'accent teal (#2BB5A3)': ThemeColor.color2BB5A3,
    'success (#62CF8C)': ThemeColor.color62CF8C,
    'warning (#EDB13A)': ThemeColor.colorEDB13A,
    'client error 4xx (#EE8C48)': ThemeColor.colorEE8C48,
    'error 5xx (#F07676)': ThemeColor.colorF07676,
    'info 3xx (#62A8EC)': ThemeColor.color62A8EC,
  };
}

double _contrastRatio(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  final lighter = math.max(l1, l2);
  final darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  group('ThemeColor graphite WCAG AA contrast', () {
    test(
      'all 9 foreground tokens meet >= 4.5:1 on panel and card surfaces',
      () {
        for (final bg in _Data.solidBackgrounds.entries) {
          for (final fg in _Data.allForegrounds.entries) {
            final ratio = _contrastRatio(fg.value, bg.value);
            expect(
              ratio,
              greaterThanOrEqualTo(_Data.wcagAaThreshold),
              reason:
                  '${fg.key} on ${bg.key} was ${ratio.toStringAsFixed(2)}:1',
            );
          }
        }
      },
    );

    test('all 8 tintable foreground tokens meet >= 4.5:1 on 16% self-tint over '
        'panel and card surfaces', () {
      expect(ThemeColor.tintAlpha, 0.16);
      for (final bg in _Data.solidBackgrounds.entries) {
        for (final fg in _Data.tintableForegrounds.entries) {
          final tintedBg = Color.alphaBlend(
            fg.value.withValues(alpha: ThemeColor.tintAlpha),
            bg.value,
          );
          final ratio = _contrastRatio(fg.value, tintedBg);
          expect(
            ratio,
            greaterThanOrEqualTo(_Data.wcagAaThreshold),
            reason:
                '${fg.key} on 16% tint over ${bg.key} was '
                '${ratio.toStringAsFixed(2)}:1',
          );
        }
      }
    });

    test('inverted solid and search-highlight pairs meet >= 4.5:1', () {
      final onTeal = _contrastRatio(
        ThemeColor.color13161B,
        ThemeColor.color2BB5A3,
      );
      expect(onTeal, greaterThanOrEqualTo(_Data.wcagAaThreshold));

      final onError = _contrastRatio(
        ThemeColor.color13161B,
        ThemeColor.colorF07676,
      );
      expect(onError, greaterThanOrEqualTo(_Data.wcagAaThreshold));

      final primaryContainer = Color.alphaBlend(
        ThemeColor.color2BB5A3.withValues(alpha: ThemeColor.tintAlpha),
        ThemeColor.color1B1F25,
      );
      final onPrimaryContainer = _contrastRatio(
        ThemeColor.colorE6E9EE,
        primaryContainer,
      );
      expect(onPrimaryContainer, greaterThanOrEqualTo(_Data.wcagAaThreshold));
    });

    test('legacy 5 tokens and statusColor remain unchanged', () {
      expect(ThemeColor.color9E9E9E, const Color(0xFF9E9E9E));
      expect(ThemeColor.colorF44336, const Color(0xFFF44336));
      expect(ThemeColor.colorFF9800, const Color(0xFFFF9800));
      expect(ThemeColor.color2196F3, const Color(0xFF2196F3));
      expect(ThemeColor.color4CAF50, const Color(0xFF4CAF50));

      expect(ThemeColor.statusColor(null), ThemeColor.color9E9E9E);
      expect(
        ThemeColor.statusColor(null, hasError: true),
        ThemeColor.colorF44336,
      );
      expect(ThemeColor.statusColor(200), ThemeColor.color4CAF50);
      expect(ThemeColor.statusColor(301), ThemeColor.color2196F3);
      expect(ThemeColor.statusColor(404), ThemeColor.colorFF9800);
      expect(ThemeColor.statusColor(500), ThemeColor.colorF44336);
    });
  });
}
