/// Platform-adaptive built-in diagnostic info source.
///
/// Native platforms read `package_info_plus` / `device_info_plus`; web builds
/// get an empty `DiagnosticInfo` so that the package's web import graph stays
/// free of `dart:io` (keeps the package WASM-compatible).
library;

export 'default_diagnostic_info_source_io.dart'
    if (dart.library.js_interop) 'default_diagnostic_info_source_web.dart';
