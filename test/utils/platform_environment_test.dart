import 'dart:ui' show FlutterView;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_inspector_kit/src/utils/platform_environment.dart';
import 'package:flutter_test/flutter_test.dart';

class _Data {
  static const locales = [
    Locale.fromSubtags(
      languageCode: 'zh',
      scriptCode: 'Hant',
      countryCode: 'TW',
    ),
    Locale('en', 'US'),
  ];
  static const physicalSize = Size(1080, 2400);
  static const devicePixelRatio = 2.625;
}

void main() {
  group('PlatformEnvironment.capture (§P38)', () {
    testWidgets(
      'reads through the binding, so tester overrides are what it sees',
      (tester) async {
        tester.view
          ..physicalSize = _Data.physicalSize
          ..devicePixelRatio = _Data.devicePixelRatio;
        addTearDown(tester.view.reset);
        tester.platformDispatcher.localesTestValue = _Data.locales;
        addTearDown(tester.platformDispatcher.clearLocalesTestValue);

        final env = PlatformEnvironment.capture();

        expect(env, isNotNull);
        expect(env?.platform, TargetPlatform.iOS);
        expect(env?.isWeb, isFalse);
        expect(env?.locales, _Data.locales);
        expect(env?.screen?.physicalSize, _Data.physicalSize);
        expect(env?.screen?.devicePixelRatio, _Data.devicePixelRatio);
        expect(env?.imageCount, imageCache.currentSize);
        expect(env?.imageCountMax, imageCache.maximumSize);
        expect(env?.imageBytes, imageCache.currentSizeBytes);
        expect(env?.imageBytesMax, imageCache.maximumSizeBytes);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets('no view (headless) leaves only the screen empty (AC-4)', (
      tester,
    ) async {
      final env = PlatformEnvironment.capture(views: const <FlutterView>[]);

      expect(env, isNotNull);
      expect(env?.screen, isNull);
      expect(env?.imageCountMax, imageCache.maximumSize);
    });

    testWidgets('a throwing read returns null instead of escaping (AC-5)', (
      tester,
    ) async {
      // Stand-in for any read throwing, e.g. defaultTargetPlatform's
      // FlutterError('Unknown platform') on an unrecognised host.
      final env = PlatformEnvironment.capture(
        views: Iterable<FlutterView>.generate(
          1,
          (_) => throw FlutterError('Unknown platform'),
        ),
      );

      expect(env, isNull);
    });
  });
}
