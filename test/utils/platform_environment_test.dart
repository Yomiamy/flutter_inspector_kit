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
  static const imageCountMax = 123;
  static const imageBytesMax = 4567890;
}

final _platforms = TargetPlatformVariant({
  TargetPlatform.android,
  TargetPlatform.iOS,
});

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
        // Non-default limits and one cached image, so defaults can't pass.
        final (maxSize, maxBytes) = (
          imageCache.maximumSize,
          imageCache.maximumSizeBytes,
        );
        imageCache
          ..maximumSize = _Data.imageCountMax
          ..maximumSizeBytes = _Data.imageBytesMax;
        addTearDown(() {
          imageCache
            ..clear()
            ..maximumSize = maxSize
            ..maximumSizeBytes = maxBytes;
        });
        final image = (await tester.runAsync(
          () => createTestImage(width: 2, height: 3),
        ))!;
        imageCache.putIfAbsent(
          'k',
          () => OneFrameImageStreamCompleter(
            Future.value(ImageInfo(image: image)),
          ),
        );
        await tester.pump();

        final env = PlatformEnvironment.capture();

        expect(env, isNotNull);
        expect(env?.platform, defaultTargetPlatform);
        expect(env?.isWeb, kIsWeb);
        expect(env?.locales, _Data.locales);
        expect(env?.screen?.physicalSize, _Data.physicalSize);
        expect(env?.screen?.devicePixelRatio, _Data.devicePixelRatio);
        expect(env?.imageCount, 1);
        expect(env?.imageCountMax, _Data.imageCountMax);
        expect(env?.imageBytes, 2 * 3 * 4);
        expect(env?.imageBytesMax, _Data.imageBytesMax);
      },
      variant: _platforms,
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

    testWidgets('a failed read is logged, not silent', (tester) async {
      final logs = <String?>[];
      final original = debugPrint;
      debugPrint = (message, {wrapWidth}) => logs.add(message);

      try {
        PlatformEnvironment.capture(
          views: Iterable<FlutterView>.generate(
            1,
            (_) => throw FlutterError('Unknown platform'),
          ),
        );
      } finally {
        // Not addTearDown: the binding's invariant check runs before it.
        debugPrint = original;
      }

      expect(logs.join('\n'), contains('Unknown platform'));
    });
  });
}
