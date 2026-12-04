import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../models/diagnostic_info.dart';

/// The [DiagnosticInfoSource] a report uses when the host passes none
/// (omitted or `null`).
///
/// Internal (not exported from the barrel). Reads `package_info_plus` for the
/// app version and `device_info_plus` for the device and OS. The two reads
/// fail independently, each into `null` (`N/A`), so `collect()` never throws.
class DefaultDiagnosticInfoSource implements DiagnosticInfoSource {
  const DefaultDiagnosticInfoSource();

  @override
  Future<DiagnosticInfo> collect() async {
    // _read never throws, so .wait never surfaces a ParallelWaitError.
    final (app, device) = await (
      _read('app', _appVersion),
      _read('device', _device),
    ).wait;
    return DiagnosticInfo(
      appVersion: app,
      deviceModel: device?.model,
      osVersion: device?.os,
    );
  }
}

Future<T?> _read<T>(String what, Future<T?> Function() read) async {
  try {
    return await read();
  } catch (e) {
    // Trust boundary, as in PlatformEnvironment.capture: a
    // MissingPluginException (a hot restart that skipped the native rebuild)
    // or a TypeError from the plugin's fromMap costs one row group, never the
    // report. One line, not a stack: the message already names the channel.
    debugPrint('inspector default diagnostic info: $what read failed: $e');
    return null;
  }
}

/// `2.3.1+45`; the bare version when there is no build number; `null`
/// rather than a misleading `+45` when there is no version.
Future<String?> _appVersion() async {
  final info = await PackageInfo.fromPlatform();
  if (info.version.isEmpty) return null;
  return info.buildNumber.isEmpty
      ? info.version
      : '${info.version}+${info.buildNumber}';
}

/// OS wherever the plugin reads it; Device only where the platform names the
/// hardware without naming a person (Android, iOS, macOS). Web never gets
/// here: defaultTargetPlatform there is the browser's host OS, so a phone's
/// browser would print a fake `Android 14 (SDK 34)`.
Future<({String? model, String os})?> _device() async {
  if (kIsWeb) return null;
  final plugin = DeviceInfoPlugin();
  switch (defaultTargetPlatform) {
    case TargetPlatform.android:
      final android = await plugin.androidInfo;
      return (
        model: '${android.manufacturer} ${android.model}',
        os:
            'Android ${android.version.release} '
            '(SDK ${android.version.sdkInt})',
      );
    case TargetPlatform.iOS:
      final ios = await plugin.iosInfo;
      // systemName, not a literal 'iOS': iPads report 'iPadOS'.
      return (
        model: ios.utsname.machine,
        os: '${ios.systemName} ${ios.systemVersion}',
      );
    case TargetPlatform.macOS:
      final mac = await plugin.macOsInfo;
      // The raw identifier (Mac14,2), like iOS's utsname.machine.
      return (
        model: mac.model,
        os:
            'macOS ${mac.majorVersion}.${mac.minorVersion}.'
            '${mac.patchVersion}',
      );
    case TargetPlatform.windows:
      final windows = await plugin.windowsInfo;
      // No hardware model, only computerName / userName, which name a person.
      // productName still says "Windows 10" on Windows 11, so print what
      // `ver` prints instead.
      return (
        model: null,
        os:
            'Windows ${windows.majorVersion}.${windows.minorVersion}.'
            '${windows.buildNumber}',
      );
    case TargetPlatform.linux:
      // /etc/os-release names the distro, not the machine.
      return (model: null, os: (await plugin.linuxInfo).prettyName);
    default:
      // Fuchsia: device_info_plus has no implementation.
      return null;
  }
}
