import 'package:flutter/foundation.dart';
import 'package:flutter_inspector_kit/src/models/diagnostic_info.dart';
import 'package:flutter_inspector_kit/src/sources/default_diagnostic_info_source.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../mock/mock_plugins.dart';

void _mockPackageInfo({String version = '2.3.1', String buildNumber = '45'}) =>
    PackageInfo.setMockInitialValues(
      appName: '',
      packageName: '',
      version: version,
      buildNumber: buildNumber,
      buildSignature: '',
    );

void main() {
  const source = DefaultDiagnosticInfoSource();

  // PackageInfo caches in a static with no reset, so every test here sets it;
  // a failing app read is covered in export_report_sheet_test instead.
  setUp(_mockPackageInfo);

  group('DefaultDiagnosticInfoSource (§10)', () {
    testWidgets('Android: manufacturer + model, release + SDK (AC-13)', (
      tester,
    ) async {
      mockPlugin(tester, channel: deviceInfoChannel, reply: androidDeviceData);

      expect(
        await source.collect(),
        const DiagnosticInfo(
          appVersion: '2.3.1+45',
          deviceModel: 'Google Pixel 7',
          osVersion: 'Android 14 (SDK 34)',
        ),
      );
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('iOS: raw machine identifier, system name + version (AC-14)', (
      tester,
    ) async {
      mockPlugin(tester, channel: deviceInfoChannel, reply: iosDeviceData);

      expect(
        await source.collect(),
        const DiagnosticInfo(
          appVersion: '2.3.1+45',
          deviceModel: 'iPad14,3',
          osVersion: 'iPadOS 17.4',
        ),
      );
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('macOS: raw model identifier, macOS + version (AC-18)', (
      tester,
    ) async {
      mockPlugin(tester, channel: deviceInfoChannel, reply: macosDeviceData);

      expect(
        await source.collect(),
        const DiagnosticInfo(
          appVersion: '2.3.1+45',
          deviceModel: 'Mac14,2',
          osVersion: 'macOS 14.4.1',
        ),
      );
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

    testWidgets('Windows: version numbers, never productName; no Device '
        '(AC-18)', (tester) async {
      mockDeviceInfoPlatform(windowsDeviceInfo);

      expect(
        await source.collect(),
        const DiagnosticInfo(
          appVersion: '2.3.1+45',
          osVersion: 'Windows 10.0.22631',
        ),
      );
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

    testWidgets('Linux: os-release pretty name; no Device (AC-18)', (
      tester,
    ) async {
      mockDeviceInfoPlatform(linuxDeviceInfo);

      expect(
        await source.collect(),
        const DiagnosticInfo(
          appVersion: '2.3.1+45',
          osVersion: 'Ubuntu 24.04.1 LTS',
        ),
      );
    }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

    testWidgets('a failed device read leaves the app version alone (AC-16)', (
      tester,
    ) async {
      mockPlugin(tester, channel: deviceInfoChannel);

      expect(
        await source.collect(),
        const DiagnosticInfo(appVersion: '2.3.1+45'),
      );
    });

    testWidgets('a partial app version never dangles a "+" (AC-16)', (
      tester,
    ) async {
      mockPlugin(tester, channel: deviceInfoChannel, reply: androidDeviceData);

      _mockPackageInfo(buildNumber: '');
      expect((await source.collect()).appVersion, '2.3.1');

      _mockPackageInfo(version: '');
      expect((await source.collect()).appVersion, isNull);
    });

    testWidgets(
      'web: all three rows stay N/A and device_info is never asked, even on '
      'an Android browser (AC-18)',
      (tester) async {
        final deviceCalls = mockPlugin(
          tester,
          channel: deviceInfoChannel,
          reply: androidDeviceData,
        );

        // setUp's PackageInfo mock would answer without a channel, so the
        // empty result itself is what proves package_info went unread.
        expect(await source.collect(), const DiagnosticInfo());
        expect(deviceCalls, isEmpty);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
      // The web source is picked at compile time: run with `--platform chrome`.
      skip: !kIsWeb,
    );
  });
}
