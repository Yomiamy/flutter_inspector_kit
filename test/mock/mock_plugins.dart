import 'package:device_info_plus/device_info_plus.dart';
import 'package:device_info_plus_platform_interface/device_info_plus_platform_interface.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// device_info_plus 13.x's channel (`MethodChannelDeviceInfo` in
/// device_info_plus_platform_interface).
const deviceInfoChannel = MethodChannel(
  'dev.fluttercommunity.plus/device_info',
);

/// package_info_plus 10.x's channel (`MethodChannelPackageInfo`).
const packageInfoChannel = MethodChannel(
  'dev.fluttercommunity.plus/package_info',
);

/// Answers [channel] with [reply] for the current test only, or fails it with
/// MissingPluginException when [reply] is `null`. Returns the calls it got.
///
/// Inside testWidgets an unmocked channel never answers at all (the engine's
/// reply cannot reach the fake-async zone), so a test that awaits a plugin
/// read must mock it, even to make it fail.
List<MethodCall> mockPlugin(
  WidgetTester tester, {
  required MethodChannel channel,
  Map<String, Object?>? reply,
}) {
  final calls = <MethodCall>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(channel, (call) async {
    calls.add(call);
    return reply ?? (throw MissingPluginException());
  });
  addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  return calls;
}

/// Makes device_info_plus answer with [info] for the current test only.
///
/// For Windows / Linux, whose Dart implementations a channel mock cannot
/// reach: `windowsInfo` / `linuxInfo` cast whatever the platform instance
/// returns, and on any other test host that is the channel's BaseDeviceInfo.
void mockDeviceInfoPlatform(BaseDeviceInfo info) {
  final original = DeviceInfoPlatform.instance;
  DeviceInfoPlatform.instance = _FakeDeviceInfoPlatform(info);
  addTearDown(() => DeviceInfoPlatform.instance = original);
}

// `extends` (not `implements`) carries the token verifyToken checks.
class _FakeDeviceInfoPlatform extends DeviceInfoPlatform {
  _FakeDeviceInfoPlatform(this.info);

  final BaseDeviceInfo info;

  @override
  Future<BaseDeviceInfo> deviceInfo() async => info;
}

/// Every key `AndroidDeviceInfo.fromMap` reads as non-null across 13.0–13.3
/// (13.3.0 added `time`); older 13.x ignore the extra key.
const androidDeviceData = <String, Object?>{
  'manufacturer': 'Google',
  'model': 'Pixel 7',
  'version': {
    'release': '14',
    'sdkInt': 34,
    'codename': 'REL',
    'incremental': '',
    'previewSdkInt': 0,
  },
  'board': '',
  'bootloader': '',
  'brand': '',
  'device': '',
  'display': '',
  'fingerprint': '',
  'hardware': '',
  'host': '',
  'id': '',
  'product': '',
  'tags': '',
  'type': '',
  'time': 0,
  'isPhysicalDevice': true,
  'freeDiskSize': 0,
  'totalDiskSize': 0,
  'isLowRamDevice': false,
  'physicalRamSize': 0,
  'availableRamSize': 0,
};

/// Every key `IosDeviceInfo.fromMap` reads as non-null in 13.x. An iPad, so
/// a hard-coded 'iOS' prefix would fail the test.
const iosDeviceData = <String, Object?>{
  'systemName': 'iPadOS',
  'systemVersion': '17.4',
  'utsname': {
    'machine': 'iPad14,3',
    'sysname': '',
    'nodename': '',
    'release': '',
    'version': '',
  },
  'name': '',
  'model': '',
  'modelName': '',
  'localizedModel': '',
  'isPhysicalDevice': true,
  'isiOSAppOnMac': false,
  'isiOSAppOnVision': false,
  'freeDiskSize': 0,
  'totalDiskSize': 0,
  'physicalRamSize': 0,
  'availableRamSize': 0,
};

/// Every key `MacOsDeviceInfo.fromMap` reads as non-null in 13.x; it assigns
/// straight from the map, so a missing int key is a TypeError.
const macosDeviceData = <String, Object?>{
  'model': 'Mac14,2',
  'majorVersion': 14,
  'minorVersion': 4,
  'patchVersion': 1,
  'computerName': '',
  'hostName': '',
  'arch': '',
  'modelName': '',
  'kernelVersion': '',
  'osRelease': '',
  'activeCPUs': 0,
  'memorySize': 0,
  'cpuFrequency': 0,
};

final linuxDeviceInfo = LinuxDeviceInfo(
  name: 'Ubuntu',
  id: 'ubuntu',
  prettyName: 'Ubuntu 24.04.1 LTS',
  machineId: null,
);

final windowsDeviceInfo = WindowsDeviceInfo(
  majorVersion: 10,
  minorVersion: 0,
  buildNumber: 22631,
  // What Windows 11 really reports, which is why the OS row ignores it.
  productName: 'Windows 10 Pro',
  // Personal data: non-empty so any use of it shows up in the Device row.
  computerName: 'ALICE-PC',
  numberOfCores: 0,
  systemMemoryInMegabytes: 0,
  userName: 'alice',
  platformId: 0,
  csdVersion: '',
  servicePackMajor: 0,
  servicePackMinor: 0,
  suitMask: 0,
  productType: 0,
  reserved: 0,
  buildLab: '',
  buildLabEx: '',
  digitalProductId: Uint8List(0),
  displayVersion: '',
  editionId: '',
  installDate: DateTime(2024),
  productId: '',
  registeredOwner: '',
  releaseId: '',
  deviceId: '',
);
