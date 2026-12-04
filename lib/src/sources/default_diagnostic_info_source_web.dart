import '../models/diagnostic_info.dart';

/// Web: reads nothing, so the plugins (and their `dart:io`) stay out of the
/// WASM import graph, and the browser's host OS is not the app's anyway.
class DefaultDiagnosticInfoSource implements DiagnosticInfoSource {
  const DefaultDiagnosticInfoSource();

  @override
  Future<DiagnosticInfo> collect() async => const DiagnosticInfo();
}
