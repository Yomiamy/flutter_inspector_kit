import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_inspector_kit/src/inspectors/log_inspector.dart';
import 'package:flutter_inspector_kit/src/models/diagnostic_info.dart';
import 'package:flutter_inspector_kit/src/utils/diagnostic_report.dart';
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
  static const phone = (
    physicalSize: Size(1080, 2400),
    devicePixelRatio: 2.625,
  );

  /// The four rows for [_env]'s defaults, right after the OS row.
  static const rows =
      '| OS | N/A |\n'
      '| Platform | iOS |\n'
      '| System locales | zh-Hant-TW, en-US |\n'
      '| Screen | 411.4×914.3 logical @2.625x (1080×2400 px) |\n'
      '| Flutter image cache | 12/1000 images, 5.0 MB/100.0 MB |\n';
}

PlatformEnvironment _env({
  TargetPlatform platform = TargetPlatform.iOS,
  bool isWeb = false,
  List<Locale> locales = _Data.locales,
  ({Size physicalSize, double devicePixelRatio})? screen = _Data.phone,
}) => PlatformEnvironment(
  platform: platform,
  isWeb: isWeb,
  locales: locales,
  screen: screen,
  imageCount: 12,
  imageCountMax: 1000,
  imageBytes: 5 << 20,
  imageBytesMax: 100 << 20,
);

String _report({
  PlatformEnvironment? environment,
  DiagnosticInfo? info,
  bool redact = true,
}) => buildDiagnosticReport(
  logInspector: LogInspector(),
  networkEntries: const [],
  navigatorEntries: const [],
  databaseEntries: const [],
  now: DateTime(2026, 11, 29, 12),
  info: info,
  environment: environment,
  redact: redact,
);

void main() {
  group('environment header rows (§P38)', () {
    test('four rows follow OS, in order (AC-1, AC-3)', () {
      expect(_report(environment: _env()), contains(_Data.rows));
    });

    test('no snapshot renders all four rows as N/A (AC-5, AC-6)', () {
      expect(
        _report(),
        contains(
          '| OS | N/A |\n'
          '| Platform | N/A |\n'
          '| System locales | N/A |\n'
          '| Screen | N/A |\n'
          '| Flutter image cache | N/A |\n',
        ),
      );
    });

    test('a missing view blanks only Screen (AC-4)', () {
      final report = _report(environment: _env(screen: null));

      expect(report, contains('| Screen | N/A |'));
      expect(report, contains('| Platform | iOS |'));
      expect(report, contains('| System locales | zh-Hant-TW, en-US |'));
      expect(report, contains('| Flutter image cache | 12/1000 images, '));
    });

    test('host info and environment rows coexist (AC-2)', () {
      final report = _report(
        info: const DiagnosticInfo(deviceModel: 'Pixel 8', osVersion: 'A14'),
        environment: _env(),
      );

      expect(report, contains('| Device | Pixel 8 |'));
      expect(report, contains('| OS | A14 |\n| Platform | iOS |\n'));
    });

    test('redaction does not touch the environment rows (AC-7)', () {
      expect(_report(environment: _env()), contains(_Data.rows));
      expect(_report(environment: _env(), redact: false), contains(_Data.rows));
    });

    test('locales join in preference order; empty is N/A (AC-8)', () {
      expect(
        _report(environment: _env(locales: const [Locale('en', 'US')])),
        contains('| System locales | en-US |'),
      );
      expect(
        _report(environment: _env(locales: const [])),
        contains('| System locales | N/A |'),
      );
    });

    test('Platform carries a (web) suffix only on web (AC-12)', () {
      const platform = TargetPlatform.macOS;
      expect(
        _report(environment: _env(platform: platform, isWeb: true)),
        contains('| Platform | macOS (web) |'),
      );
      expect(
        _report(environment: _env(platform: platform)),
        contains('| Platform | macOS |'),
      );
    });

    test('an integral logical size drops the trailing .0', () {
      final report = _report(
        environment: _env(
          screen: (physicalSize: const Size(2400, 1800), devicePixelRatio: 3.0),
        ),
      );

      expect(
        report,
        contains('| Screen | 800×600 logical @3.0x (2400×1800 px) |'),
      );
    });

    test('a float32 density (2.6f) prints as @2.6x', () {
      // Android reports density as a float32; 2.6f widens to this double.
      final report = _report(
        environment: _env(
          screen: (
            physicalSize: const Size(1080, 2400),
            devicePixelRatio: 2.5999999046325684,
          ),
        ),
      );

      expect(
        report,
        contains('| Screen | 415.4×923.1 logical @2.6x (1080×2400 px) |'),
      );
    });
  });
}
