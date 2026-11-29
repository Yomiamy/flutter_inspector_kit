import 'dart:ui' show FlutterView;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// A point-in-time read of the Flutter-side environment for the diagnostic
/// report header.
///
/// Internal (not exported from the barrel). Values stay in their platform
/// types; the report builder does all formatting.
@immutable
class PlatformEnvironment {
  final TargetPlatform platform;
  final bool isWeb;

  /// System-preferred locales, in preference order.
  final List<Locale> locales;

  /// The primary view's metrics, or `null` when there is no view (headless).
  final ({Size physicalSize, double devicePixelRatio})? screen;

  final int imageCount;
  final int imageCountMax;
  final int imageBytes;
  final int imageBytesMax;

  const PlatformEnvironment({
    required this.platform,
    required this.isWeb,
    required this.locales,
    required this.screen,
    required this.imageCount,
    required this.imageCountMax,
    required this.imageBytes,
    required this.imageBytesMax,
  });

  /// Reads the live environment, or returns `null` if any read throws — the
  /// report then renders the same `N/A` rows as when no snapshot is passed.
  ///
  /// [views] defaults to the binding's views; tests pass `const []` to
  /// simulate a headless engine.
  static PlatformEnvironment? capture({Iterable<FlutterView>? views}) {
    try {
      // Via the binding, not PlatformDispatcher.instance, so flutter_test's
      // tester.view / localesTestValue overrides are what gets read.
      final binding = PaintingBinding.instance;
      final dispatcher = binding.platformDispatcher;
      // shortcut: multi-view apps report only the first view; upgrade when a
      // multi-window host needs per-view rows.
      final view = (views ?? dispatcher.views).firstOrNull;
      final cache = binding.imageCache;
      return PlatformEnvironment(
        platform: defaultTargetPlatform,
        isWeb: kIsWeb,
        locales: dispatcher.locales,
        screen: view == null
            ? null
            : (
                physicalSize: view.physicalSize,
                devicePixelRatio: view.devicePixelRatio,
              ),
        imageCount: cache.currentSize,
        imageCountMax: cache.maximumSize,
        imageBytes: cache.currentSizeBytes,
        imageBytesMax: cache.maximumSizeBytes,
      );
    } catch (e, s) {
      // Trust boundary: the report must always be produced. The real throwers
      // are Error subtypes — defaultTargetPlatform throws
      // FlutterError('Unknown platform') on an unrecognised host, and
      // PaintingBinding.instance throws before the binding exists — so
      // `on Exception` would miss exactly the cases this guard exists for.
      // Logged so a failed read is distinguishable from an absent snapshot.
      debugPrintStack(
        stackTrace: s,
        label: 'inspector platform environment capture failed: $e',
      );
      return null;
    }
  }
}
