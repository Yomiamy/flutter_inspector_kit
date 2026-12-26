import 'dart:convert';
import 'dart:developer' show ServiceExtensionResponse, registerExtension;

import 'package:flutter/foundation.dart';

import '../models/database_entry.dart';
import '../models/log_entry.dart';
import '../models/navigator_entry.dart';
import '../models/network_entry.dart';
import '../models/timestamped_entry.dart';
import '../utils/agent_prompt.dart';
import '../utils/diagnostic_report.dart';
import '../utils/redaction.dart';
import '../utils/routing_param_extractor.dart';
import 'flutter_inspector.dart';

/// Dart VM Service extension method names exposed in debug and profile modes.
const String kExtQuery = 'ext.flutter_inspector.query';
const String kExtGetDetail = 'ext.flutter_inspector.getDetail';
const String kExtTraceFrom = 'ext.flutter_inspector.traceFrom';

/// Default and maximum entry counts returned by [kExtQuery].
const int kDefaultQueryLimit = 50;
const int kMaxQueryLimit = 200;

/// Upper bound (100 years in ms) for `timeRangeMs`, staying safely below both
/// Dart VM 64-bit microsecond `Duration` limits and JS `MAX_SAFE_INTEGER`.
const int kMaxTimeRangeMs = 3153600000000;

const int _kErrorNoActiveTarget = ServiceExtensionResponse.extensionError;
const int _kErrorNotFound = ServiceExtensionResponse.extensionError - 1;
const int _kErrorInternal = ServiceExtensionResponse.extensionError - 2;

const Set<TimelineSource> _kAllSources = {
  TimelineSource.log,
  TimelineSource.network,
  TimelineSource.nav,
  TimelineSource.db,
};

bool _extensionsRegistered = false;
FlutterInspector? _activeExtensionTarget;

/// Registers the read-only `ext.flutter_inspector.*` VM Service extensions
/// once per isolate (in debug and profile modes) and points them at [inspector].
void bindVmServiceExtensions(FlutterInspector inspector) {
  if (kReleaseMode) return;
  _activeExtensionTarget = inspector;
  if (_extensionsRegistered) return;
  _extensionsRegistered = true;
  registerExtension(kExtQuery, dispatchVmServiceExtension);
  registerExtension(kExtGetDetail, dispatchVmServiceExtension);
  registerExtension(kExtTraceFrom, dispatchVmServiceExtension);
}

/// Clears the active VM Service extension target if it is [inspector].
void unbindVmServiceExtensions(FlutterInspector inspector) {
  if (identical(_activeExtensionTarget, inspector)) {
    _activeExtensionTarget = null;
  }
}

/// Clears the active extension target between unit tests.
///
/// Dart's `registerExtension` cannot unregister handlers once installed in an
/// isolate, so tests isolate themselves by clearing the target reference.
@visibleForTesting
void resetVmServiceExtensionTargetForTesting() {
  _activeExtensionTarget = null;
}

/// Read-only timeline query returning a JSON-safe map with `entries`, `total`,
/// `truncated`, and `redacted`.
///
/// `redacted` mirrors [FlutterInspector.redactSensitiveData]. When true, it
/// covers sensitive headers, sensitive routing-param keys, `data` maps, and
/// navigator `arguments` only — network URLs and request/response bodies are
/// returned as captured, so a `true` flag does not mean the payload is free of
/// secrets.
Map<String, Object?> queryInspectorEntries(
  FlutterInspector inspector, {
  Duration? timeRange,
  Set<TimelineSource>? sources,
  bool errorsOnly = false,
  String? route,
  int limit = kDefaultQueryLimit,
  DateTime? now,
}) {
  final effectiveLimit = limit.clamp(1, kMaxQueryLimit);
  final timeline = inspector.mergedTimeline(sources: sources ?? _kAllSources);
  final cutoff = timeRange == null
      ? null
      : (now ?? DateTime.now()).subtract(timeRange);

  final filtered = timeline
      .where((e) => cutoff == null || !e.timestamp.isBefore(cutoff))
      .where((e) => !errorsOnly || isErrorEntry(e))
      .where((e) => route == null || routeOfEntry(e) == route)
      .toList(growable: false);

  final kept = filtered
      .take(effectiveLimit)
      .map(_summaryMap)
      .toList(growable: false);

  return {
    'entries': kept,
    'total': filtered.length,
    'truncated': filtered.length > kept.length,
    'redacted': inspector.redactSensitiveData,
  };
}

/// Read-only detail lookup by entry [id], returning `null` if not found or
/// evicted.
Map<String, Object?>? getInspectorEntryDetail(
  FlutterInspector inspector,
  String id,
) {
  final entry = _findById(inspector, id);
  if (entry == null) return null;
  return _detailMap(entry, redact: inspector.redactSensitiveData);
}

/// Read-only same-route trace-back anchored at [id], reusing [traceBack].
/// [maxEntries] is clamped to [kMaxQueryLimit], matching `query`'s cap.
/// Returns `null` if [id] is not found or evicted.
Map<String, Object?>? traceInspectorFrom(
  FlutterInspector inspector,
  String id, {
  int? maxEntries,
}) {
  final anchor = _findById(inspector, id);
  if (anchor == null) return null;

  final route = routeOfEntry(anchor);
  if (route == null) {
    return {
      'anchor': _summaryMap(anchor),
      'route': null,
      'entries': const <Map<String, Object?>>[],
      'disclosure': null,
      'redacted': inspector.redactSensitiveData,
    };
  }

  final trace = traceBack(
    anchor,
    timeline: inspector.mergedTimeline(),
    route: route,
    // Same response-size cap as query's limit.
    maxEntries: (maxEntries ?? inspector.maxTraceBackEntries).clamp(
      1,
      kMaxQueryLimit,
    ),
  );
  return {
    'anchor': _summaryMap(anchor),
    'route': route,
    'entries': trace.entries.map(_summaryMap).toList(growable: false),
    'disclosure': trace.disclosure,
    'redacted': inspector.redactSensitiveData,
  };
}

/// Service extension RPC dispatcher shared by the three registered methods.
@visibleForTesting
Future<ServiceExtensionResponse> dispatchVmServiceExtension(
  String method,
  Map<String, String> parameters,
) async {
  final target = _activeExtensionTarget;
  if (target == null) {
    return _errorResponse(
      _kErrorNoActiveTarget,
      'no_active_target',
      'No active FlutterInspector target',
    );
  }

  try {
    final Map<String, Object?> payload = switch (method) {
      kExtQuery => _handleQuery(target, parameters),
      kExtGetDetail => _handleGetDetail(target, parameters),
      kExtTraceFrom => _handleTraceFrom(target, parameters),
      _ => throw _ExtensionFailure(
        ServiceExtensionResponse.invalidParams,
        'invalid_params',
        'Unknown method: $method',
      ),
    };
    return ServiceExtensionResponse.result(jsonEncode(payload));
  } on _ExtensionFailure catch (e) {
    return _errorResponse(e.code, e.key, e.message);
  } on Object catch (e, st) {
    // RPC boundary: Errors are reported to the caller with their stack trace,
    // not swallowed; the VM's fallback would reuse -32000 (no_active_target).
    return _errorResponse(_kErrorInternal, 'internal_error', '$e\n$st');
  }
}

Map<String, Object?> _handleQuery(
  FlutterInspector target,
  Map<String, String> params,
) {
  final timeRangeMs = _parseOptionalTimeRangeMs(params['timeRangeMs']);
  final sources = _parseOptionalSources(params['sources']);
  final errorsOnly = _parseOptionalBool(params['errorsOnly'], 'errorsOnly');
  final route = _optionalTrimmed(params['route']);
  final limit =
      _parseOptionalPositiveInt(params['limit'], 'limit') ?? kDefaultQueryLimit;

  return queryInspectorEntries(
    target,
    timeRange: timeRangeMs == null ? null : Duration(milliseconds: timeRangeMs),
    sources: sources,
    errorsOnly: errorsOnly,
    route: route,
    limit: limit,
  );
}

Map<String, Object?> _handleGetDetail(
  FlutterInspector target,
  Map<String, String> params,
) {
  final id = _requireId(params);
  final detail = getInspectorEntryDetail(target, id);
  if (detail == null) {
    throw _ExtensionFailure(
      _kErrorNotFound,
      'not_found',
      'Entry not found: $id',
    );
  }
  return detail;
}

Map<String, Object?> _handleTraceFrom(
  FlutterInspector target,
  Map<String, String> params,
) {
  final id = _requireId(params);
  final maxEntries = _parseOptionalPositiveInt(
    params['maxEntries'],
    'maxEntries',
  );
  final trace = traceInspectorFrom(target, id, maxEntries: maxEntries);
  if (trace == null) {
    throw _ExtensionFailure(
      _kErrorNotFound,
      'not_found',
      'Entry not found: $id',
    );
  }
  return trace;
}

String? _optionalTrimmed(String? raw) {
  if (raw == null) return null;
  final trimmed = raw.trim();
  return trimmed.isEmpty ? null : trimmed;
}

String _requireId(Map<String, String> params) {
  final id = _optionalTrimmed(params['id']);
  if (id == null) {
    throw const _ExtensionFailure(
      ServiceExtensionResponse.invalidParams,
      'invalid_params',
      'Missing required parameter: id',
    );
  }
  return id;
}

int? _parseOptionalTimeRangeMs(String? raw) {
  final trimmed = _optionalTrimmed(raw);
  if (trimmed == null) return null;
  final value = int.tryParse(trimmed);
  if (value == null || value < 0 || value > kMaxTimeRangeMs) {
    throw _ExtensionFailure(
      ServiceExtensionResponse.invalidParams,
      'invalid_params',
      'Invalid timeRangeMs: $raw',
    );
  }
  return value;
}

int? _parseOptionalPositiveInt(String? raw, String name) {
  final trimmed = _optionalTrimmed(raw);
  if (trimmed == null) return null;
  final value = int.tryParse(trimmed);
  if (value == null || value <= 0) {
    throw _ExtensionFailure(
      ServiceExtensionResponse.invalidParams,
      'invalid_params',
      'Invalid $name: $raw',
    );
  }
  return value;
}

bool _parseOptionalBool(String? raw, String name) {
  final trimmed = _optionalTrimmed(raw);
  if (trimmed == null) return false;
  if (trimmed == 'true') return true;
  if (trimmed == 'false') return false;
  throw _ExtensionFailure(
    ServiceExtensionResponse.invalidParams,
    'invalid_params',
    'Invalid $name: $raw',
  );
}

Set<TimelineSource>? _parseOptionalSources(String? raw) {
  final trimmed = _optionalTrimmed(raw);
  if (trimmed == null) return null;

  final List<String> names;
  if (trimmed.startsWith('[')) {
    final Object? decoded;
    try {
      decoded = jsonDecode(trimmed);
    } on FormatException {
      throw _ExtensionFailure(
        ServiceExtensionResponse.invalidParams,
        'invalid_params',
        'Invalid sources JSON array: $raw',
      );
    }
    if (decoded is! List || decoded.isEmpty) {
      throw _ExtensionFailure(
        ServiceExtensionResponse.invalidParams,
        'invalid_params',
        'Invalid sources JSON array: $raw',
      );
    }
    names = <String>[];
    for (final item in decoded) {
      if (item is! String || item.trim().isEmpty) {
        throw _ExtensionFailure(
          ServiceExtensionResponse.invalidParams,
          'invalid_params',
          'Invalid source element in sources: $raw',
        );
      }
      names.add(item.trim());
    }
  } else {
    names = trimmed
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList(growable: false);
    if (names.isEmpty) {
      throw _ExtensionFailure(
        ServiceExtensionResponse.invalidParams,
        'invalid_params',
        'Invalid sources: $raw',
      );
    }
  }

  final byName = TimelineSource.values.asNameMap();
  final parsed = <TimelineSource>{};
  for (final name in names) {
    final source = byName[name];
    if (source == null) {
      throw _ExtensionFailure(
        ServiceExtensionResponse.invalidParams,
        'invalid_params',
        'Unknown source: $name',
      );
    }
    parsed.add(source);
  }
  return parsed;
}

/// The single entry-type → (id, source) mapping; every lookup derives from it.
(String, TimelineSource)? _identify(TimestampedEntry entry) => switch (entry) {
  final LogEntry e => (e.id, TimelineSource.log),
  final NetworkEntry e => (e.id, TimelineSource.network),
  final NavigatorEntry e => (e.id, TimelineSource.nav),
  final DatabaseEntry e => (e.id, TimelineSource.db),
  _ => null,
};

TimestampedEntry? _findById(FlutterInspector inspector, String id) {
  // The prefix only narrows which buffer to scan; the match is on the full id.
  final source = TimelineSource.values.asNameMap()[id.split('_').first];
  if (source == null) return null;
  return inspector
      .mergedTimeline(sources: {source})
      .where((e) => _identify(e)?.$1 == id)
      .firstOrNull;
}

Map<String, Object?> _baseMap(TimestampedEntry entry) {
  final identity = _identify(entry);
  return {
    'id': identity?.$1,
    'source': identity?.$2.name,
    'timestamp': entry.timestamp.toIso8601String(),
    'displayTime': entry.displayTime,
    'route': routeOfEntry(entry),
    'isError': isErrorEntry(entry),
  };
}

Map<String, Object?> _summaryMap(TimestampedEntry entry) => {
  ..._baseMap(entry),
  'summary': entryOneLiner(entry),
};

Map<String, Object?> _detailMap(
  TimestampedEntry entry, {
  required bool redact,
}) {
  final base = {..._baseMap(entry), 'redacted': redact};

  return switch (entry) {
    final LogEntry e => {
      ...base,
      'level': e.level.name,
      'message': e.message,
      'stackTrace': e.stackTrace,
      'data': _safeJsonValue(
        redact && e.data != null ? redactHeaders(e.data!) : e.data,
      ),
    },
    final NetworkEntry e => {
      ...base,
      'method': e.method,
      'url': e.url,
      'statusCode': e.statusCode,
      'durationMs': e.duration?.inMilliseconds,
      'requestHeaders': _safeJsonValue(
        redact && e.requestHeaders != null
            ? redactHeaders(e.requestHeaders!)
            : e.requestHeaders,
      ),
      'requestBody': e.requestBody,
      'requestBodyLength': e.requestBodyLength,
      'responseHeaders': _safeJsonValue(
        redact && e.responseHeaders != null
            ? redactHeaders(e.responseHeaders!)
            : e.responseHeaders,
      ),
      'responseBody': e.responseBody,
      'responseBodyLength': e.responseBodyLength,
      'error': e.error,
      'errorType': e.errorType?.name,
      'errorStackTrace': e.errorStackTrace,
      'isComplete': e.isComplete,
      'isReplay': e.isReplay,
      'origin': e.origin.name,
      'pageUrl': e.pageUrl,
      'hasResponseImage': e.responseImageBytes != null,
      'responseImageBytesLength': e.responseImageBytes?.length,
    },
    final NavigatorEntry e => {
      ...base,
      'action': e.action.name,
      'routeName': e.routeName,
      'widgetType': e.widgetType?.toString(),
      'queryParams': redact ? _maskRouting(e.queryParams) : e.queryParams,
      'argParams': redact ? _maskRouting(e.argParams) : e.argParams,
      if (!redact) 'arguments': _safeJsonValue(e.arguments),
    },
    final DatabaseEntry e => {
      ...base,
      'operation': e.operation.name,
      'tableName': e.tableName,
      'affectedRows': e.affectedRows,
      'data': _safeJsonValue(
        redact && e.data != null ? redactHeaders(e.data!) : e.data,
      ),
    },
    _ => base,
  };
}

Map<String, String>? _maskRouting(Map<String, String>? params) {
  if (params == null) return null;
  return params.map(
    (k, v) => MapEntry(k, isSensitiveRoutingKey(k) ? kRedactedValue : v),
  );
}

Object? _safeJsonValue(Object? value) {
  if (value == null) return null;
  try {
    return jsonDecode(jsonEncode(value, toEncodable: jsonToEncodable));
  } on JsonUnsupportedObjectError {
    // Cycles and throwing toJson()/toString() all surface as this one type.
    return '(unserializable data)';
  }
}

ServiceExtensionResponse _errorResponse(int code, String key, String message) {
  return ServiceExtensionResponse.error(
    code,
    jsonEncode({'code': key, 'message': message}),
  );
}

class _ExtensionFailure implements Exception {
  const _ExtensionFailure(this.code, this.key, this.message);

  final int code;
  final String key;
  final String message;
}
