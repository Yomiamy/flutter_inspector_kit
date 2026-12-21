import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../core/flutter_inspector.dart';
import '../models/log_level.dart';
import '../models/network_entry.dart';
import '../utils/image_bytes.dart';
import '../utils/redaction.dart';
import '../utils/routing_param_extractor.dart';
import 'http_client_capture.dart';

/// A Dio interceptor that automatically records requests and responses to the
/// [FlutterInspector].
class FlutterInspectorDioInterceptor extends Interceptor {
  /// Creates the interceptor, feeding entries to the provided [_inspector].
  FlutterInspectorDioInterceptor(this._inspector, {this.sourceDio});

  final FlutterInspector _inspector;

  /// Optional [Dio] instance that originated this request (e.g. for replay).
  final Dio? sourceDio;

  // The 5 MB cap and the 50 MB budget live in NetworkInspector.add.
  static Uint8List? _imageBytes(Object? data) =>
      data is Uint8List && imageMimeType(data) != null ? data : null;

  // ponytail: only a bytes payload is summarized with a size the text cannot
  // show; a FormData or stream summary keeps reporting its own length, record
  // FormData.length here if that ever matters.
  static int? _byteLength(Object? data) =>
      data is Uint8List ? data.length : null;

  String? _stringifyData(dynamic data) {
    if (data == null) return null;
    if (data is String) return data;
    if (data is Uint8List) {
      final mime = imageMimeType(data);
      return mime == null
          ? '[binary ${data.length} bytes]$kTruncatedMarker'
          : imageSummary(mime, data.length);
    }
    if (data is FormData) return _summarizeFormData(data);
    if (data is Map || data is List) {
      try {
        return jsonEncode(data);
      } catch (_) {
        return data.toString();
      }
    }
    // Never listen: host streams are single-subscription, a 2nd listen throws.
    if (data is ResponseBody || data is Stream) {
      return '[stream]$kTruncatedMarker';
    }
    return data.toString();
  }

  String _summarizeFormData(FormData data) {
    final redact = _inspector.redactSensitiveData;
    String masked(String key, String value) =>
        redact && isSensitiveRoutingKey(key) ? kRedactedValue : value;
    // Files first: the 10 KB body cap then trims field values, not files.
    final parts = [
      for (final MapEntry(:key, value: file) in data.files)
        '$key=${masked(key, file.filename ?? '<unnamed>')} (${file.length} B)',
      for (final MapEntry(:key, :value) in data.fields)
        '$key=${masked(key, value)}',
    ];
    // The marker disables Replay: a summary is not a resendable payload.
    return '[FormData: ${parts.isEmpty ? 'empty' : parts.join(', ')}]'
        '$kTruncatedMarker';
  }

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    try {
      options.extra['_inspector_start_time'] = DateTime.now();
      // A resent RequestOptions still carries its previous token: retire it
      // first, tagged or not, so it can neither leak nor linger.
      final stale = options.headers.remove(kDioMarkerHeader);
      if (stale != null) liveDioMarkers.remove(stale);
      final tagged = shouldTagDioRequest(sourceDio);
      if (tagged) {
        options.headers[kDioMarkerHeader] = registerDioMarker(options.headers);
      }
      final entry = NetworkEntry(
        method: options.method,
        url: options.uri.toString(),
        // The marker is ours: record a copy without it. Untagged requests keep
        // the live map, as before.
        requestHeaders: tagged
            ? (Map.of(options.headers)..remove(kDioMarkerHeader))
            : options.headers,
        requestBody: _stringifyData(options.data),
        requestBodyLength: _byteLength(options.data),
        sourceDio: sourceDio,
        isReplay: options.extra['_inspector_is_replay'] == true,
      );
      options.extra['_inspector_pending_entry'] = _inspector.logNetwork(entry);
    } on Object catch (e, st) {
      try {
        _inspector.log(
          'DioInterceptor.onRequest internal error: $e',
          level: LogLevel.warning,
          stackTrace: st.toString(),
        );
      } catch (_) {}
    }
    handler.next(options);
  }

  NetworkEntry _buildCompletedEntry({
    required NetworkEntry? pending,
    required RequestOptions requestOptions,
    required int? statusCode,
    required Duration? duration,
    required Map<String, dynamic>? responseHeaders,
    required dynamic responseData,
    required DateTime? timestamp,
    String? error,
    DioExceptionType? errorType,
    String? errorStackTrace,
  }) {
    final method = requestOptions.method;
    final url = requestOptions.uri.toString();
    final requestBody = _stringifyData(requestOptions.data);
    final requestBodyLength = _byteLength(requestOptions.data);
    final responseBody = _stringifyData(responseData);
    final responseBodyLength = _byteLength(responseData);
    final responseImageBytes = _imageBytes(responseData);
    final isReplay = requestOptions.extra['_inspector_is_replay'] == true;

    if (pending != null) {
      return pending.copyWith(
        method: method,
        url: url,
        statusCode: statusCode,
        duration: duration,
        requestHeaders: requestOptions.headers,
        requestBody: requestBody,
        requestBodyLength: requestBodyLength,
        responseHeaders: responseHeaders,
        responseBody: responseBody,
        responseBodyLength: responseBodyLength,
        responseImageBytes: responseImageBytes,
        error: error,
        errorType: errorType,
        errorStackTrace: errorStackTrace,
        isComplete: true,
        timestamp: timestamp,
        sourceDio: sourceDio,
        isReplay: isReplay,
      );
    }
    return NetworkEntry(
      method: method,
      url: url,
      statusCode: statusCode,
      duration: duration,
      requestHeaders: requestOptions.headers,
      requestBody: requestBody,
      requestBodyLength: requestBodyLength,
      responseHeaders: responseHeaders,
      responseBody: responseBody,
      responseBodyLength: responseBodyLength,
      responseImageBytes: responseImageBytes,
      error: error,
      errorType: errorType,
      errorStackTrace: errorStackTrace,
      isComplete: true,
      timestamp: timestamp,
      sourceDio: sourceDio,
      isReplay: isReplay,
    );
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    // Declared outside try so the recovery path reuses them instead of re-reading.
    NetworkEntry? pending;
    Duration? duration;
    var logNetworkCalled = false;
    try {
      final token = response.requestOptions.headers.remove(kDioMarkerHeader);
      if (token != null) {
        liveDioMarkers.remove(token);
        // Headers were sent, yet the HttpClient layer never took the marker.
        _inspector.log(
          'The inspector marker header may have reached the server: this Dio '
          'request did not pass the captureHttpClient layer. Check that '
          'sourceDio is the Dio sending it (dio.clone keeps interceptors).',
          level: LogLevel.warning,
        );
      }
      final startTime =
          response.requestOptions.extra['_inspector_start_time'] as DateTime?;
      duration = startTime != null
          ? DateTime.now().difference(startTime)
          : null;
      pending =
          response.requestOptions.extra.remove('_inspector_pending_entry')
              as NetworkEntry?;

      final entry = _buildCompletedEntry(
        pending: pending,
        requestOptions: response.requestOptions,
        statusCode: response.statusCode,
        duration: duration,
        responseHeaders: response.headers.map.map(
          (k, v) => MapEntry(k, v.join(',')),
        ),
        responseData: response.data,
        timestamp: startTime,
      );
      logNetworkCalled = true;
      _inspector.logNetwork(entry, replaces: pending);
    } on Object catch (e, st) {
      try {
        if (pending != null && !logNetworkCalled) {
          _inspector.logNetwork(
            pending.copyWith(
              statusCode: response.statusCode,
              duration: duration,
              isComplete: true,
            ),
            replaces: pending,
          );
        }
      } catch (_) {}
      try {
        _inspector.log(
          'DioInterceptor.onResponse internal error: $e',
          level: LogLevel.warning,
          stackTrace: st.toString(),
        );
      } catch (_) {}
    }
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    // Declared outside try so the recovery path reuses them instead of re-reading.
    NetworkEntry? pending;
    Duration? duration;
    var logNetworkCalled = false;
    try {
      final token = err.requestOptions.headers.remove(kDioMarkerHeader);
      if (token != null) liveDioMarkers.remove(token);
      final startTime =
          err.requestOptions.extra['_inspector_start_time'] as DateTime?;
      duration = startTime != null
          ? DateTime.now().difference(startTime)
          : null;
      pending =
          err.requestOptions.extra.remove('_inspector_pending_entry')
              as NetworkEntry?;

      final entry = _buildCompletedEntry(
        pending: pending,
        requestOptions: err.requestOptions,
        statusCode: err.response?.statusCode,
        duration: duration,
        responseHeaders: err.response?.headers.map.map(
          (k, v) => MapEntry(k, v.join(',')),
        ),
        responseData: err.response?.data,
        timestamp: startTime,
        error: err.toString(),
        errorType: err.type,
        errorStackTrace: err.stackTrace.toString(),
      );
      logNetworkCalled = true;
      _inspector.logNetwork(entry, replaces: pending);
    } on Object catch (e, st) {
      try {
        if (pending != null && !logNetworkCalled) {
          _inspector.logNetwork(
            pending.copyWith(
              statusCode: err.response?.statusCode,
              duration: duration,
              error: err.message ?? err.type.name,
              errorType: err.type,
              errorStackTrace: err.stackTrace.toString(),
              isComplete: true,
            ),
            replaces: pending,
          );
        }
      } catch (_) {}
      try {
        _inspector.log(
          'DioInterceptor.onError internal error: $e',
          level: LogLevel.warning,
          stackTrace: st.toString(),
        );
      } catch (_) {}
    }
    handler.next(err);
  }
}
