import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_inspector_kit/src/core/ring_buffer.dart';
import 'package:flutter_inspector_kit/src/models/database_entry.dart';
import 'package:flutter_inspector_kit/src/models/database_operation.dart';
import 'package:flutter_inspector_kit/src/models/log_entry.dart';
import 'package:flutter_inspector_kit/src/models/navigator_action.dart';
import 'package:flutter_inspector_kit/src/models/navigator_entry.dart';
import 'package:flutter_inspector_kit/src/models/network_entry.dart';
import 'package:flutter_inspector_kit/src/models/network_origin.dart';
import 'package:flutter_inspector_kit/src/models/timestamped_entry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('NetworkEntry', () {
    final fixedTime = DateTime(2026, 6, 9, 12, 0, 0);

    test('constructs incomplete by default', () {
      final entry = NetworkEntry(
        method: 'GET',
        url: 'https://x',
        timestamp: fixedTime,
      );
      expect(entry.method, 'GET');
      expect(entry.url, 'https://x');
      expect(entry.isComplete, isFalse);
      expect(entry.statusCode, isNull);
    });

    group('isFailed', () {
      NetworkEntry entryWith({
        int? statusCode,
        String? error,
        DioExceptionType? errorType,
      }) => NetworkEntry(
        method: 'GET',
        url: 'https://x',
        statusCode: statusCode,
        error: error,
        errorType: errorType,
        timestamp: fixedTime,
      );

      test('is false for success and pending requests', () {
        expect(entryWith(statusCode: 200).isFailed, isFalse);
        expect(entryWith(statusCode: 304).isFailed, isFalse);
        expect(entryWith().isFailed, isFalse);
      });

      test('is true for 4xx and 5xx responses', () {
        expect(entryWith(statusCode: 400).isFailed, isTrue);
        expect(entryWith(statusCode: 404).isFailed, isTrue);
        expect(entryWith(statusCode: 500).isFailed, isTrue);
      });

      test('is true for transport failures without a status code', () {
        expect(entryWith(error: 'Connection refused').isFailed, isTrue);
        expect(
          entryWith(errorType: DioExceptionType.connectionTimeout).isFailed,
          isTrue,
        );
      });
    });

    group('elapsedAt', () {
      test('returns duration when duration is present', () {
        final entry = NetworkEntry(
          method: 'GET',
          url: 'https://x',
          timestamp: fixedTime,
          duration: const Duration(milliseconds: 350),
        );
        expect(
          entry.elapsedAt(fixedTime.add(const Duration(seconds: 10))),
          const Duration(milliseconds: 350),
        );
      });

      test(
        'returns difference from timestamp to now when duration is null',
        () {
          final entry = NetworkEntry(
            method: 'GET',
            url: 'https://x',
            timestamp: fixedTime,
          );
          expect(
            entry.elapsedAt(fixedTime.add(const Duration(seconds: 5))),
            const Duration(seconds: 5),
          );
        },
      );

      test(
        'returns Duration.zero when isComplete is true and duration is null',
        () {
          final entry = NetworkEntry(
            method: 'GET',
            url: 'https://x',
            timestamp: fixedTime,
            isComplete: true,
          );
          expect(
            entry.elapsedAt(fixedTime.add(const Duration(seconds: 5))),
            Duration.zero,
          );
        },
      );
    });

    test('copyWith completes the entry', () {
      final pending = NetworkEntry(
        method: 'GET',
        url: 'https://x',
        timestamp: fixedTime,
      );
      final done = pending.copyWith(
        statusCode: 200,
        duration: const Duration(milliseconds: 120),
        isComplete: true,
      );
      expect(done.statusCode, 200);
      expect(done.duration, const Duration(milliseconds: 120));
      expect(done.isComplete, isTrue);
      expect(done.url, 'https://x');
    });

    test('equality and hashCode', () {
      final a = NetworkEntry(
        method: 'POST',
        url: 'https://api',
        statusCode: 201,
        timestamp: fixedTime,
        isComplete: true,
      );
      final b = NetworkEntry(
        method: 'POST',
        url: 'https://api',
        statusCode: 201,
        timestamp: fixedTime,
        isComplete: true,
      );
      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);
    });

    group('isReplay', () {
      test('defaults to false', () {
        final entry = NetworkEntry(
          method: 'GET',
          url: 'https://x',
          timestamp: fixedTime,
        );
        expect(entry.isReplay, isFalse);
      });

      test(
        'copyWith(isReplay: true) sets isReplay, other fields unchanged',
        () {
          final original = NetworkEntry(
            method: 'GET',
            url: 'https://x',
            statusCode: 200,
            timestamp: fixedTime,
            isComplete: true,
          );
          final replayed = original.copyWith(isReplay: true);
          expect(replayed.isReplay, isTrue);
          expect(replayed.method, original.method);
          expect(replayed.url, original.url);
          expect(replayed.statusCode, original.statusCode);
          expect(replayed.timestamp, original.timestamp);
          expect(replayed.isComplete, original.isComplete);
        },
      );

      test('entries differing only in isReplay are not equal', () {
        final base = NetworkEntry(
          method: 'GET',
          url: 'https://x',
          timestamp: fixedTime,
          isComplete: true,
        );
        final replay = base.copyWith(isReplay: true);
        expect(base, isNot(equals(replay)));
        expect(base.hashCode, isNot(replay.hashCode));
      });
    });

    group('sourceDio (transient)', () {
      test('transient sourceDio does not affect equality or hashCode', () {
        final dio = Dio();
        final a = NetworkEntry(
          method: 'GET',
          url: 'https://x',
          timestamp: fixedTime,
          isComplete: true,
          sourceDio: dio,
        );
        final b = NetworkEntry(
          method: 'GET',
          url: 'https://x',
          timestamp: fixedTime,
          isComplete: true,
          sourceDio: null,
        );
        expect(a, equals(b));
        expect(a.hashCode, b.hashCode);
      });

      test('copyWith carries sourceDio while preserving other fields', () {
        final dio = Dio();
        final entry = NetworkEntry(
          method: 'POST',
          url: 'https://api',
          statusCode: 200,
          timestamp: fixedTime,
          isComplete: true,
        );
        final withDio = entry.copyWith(sourceDio: dio);
        // sourceDio is stored as a WeakReference<Dio>; unwrap .target to
        // compare against the original instance.
        expect(withDio.sourceDio?.target, same(dio));
        expect(withDio.method, entry.method);
        expect(withDio.url, entry.url);
        expect(withDio.statusCode, entry.statusCode);
        expect(withDio.timestamp, entry.timestamp);
        expect(withDio.isComplete, entry.isComplete);
      });

      test('copyWith without sourceDio preserves original value', () {
        final dio = Dio();
        final entry = NetworkEntry(
          method: 'GET',
          url: 'https://x',
          timestamp: fixedTime,
          sourceDio: dio,
        );
        final copied = entry.copyWith(isReplay: true);
        // sourceDio is stored as a WeakReference<Dio>; unwrap .target to
        // compare against the original instance.
        expect(copied.sourceDio?.target, same(dio));
        expect(copied.isReplay, isTrue);
      });
    });

    group('responseImageBytes (transient)', () {
      NetworkEntry entryWith(Uint8List? bytes) => NetworkEntry(
        method: 'GET',
        url: 'https://x/img',
        statusCode: 200,
        timestamp: fixedTime,
        isComplete: true,
        responseImageBytes: bytes,
      );

      test('defaults to null', () {
        final entry = NetworkEntry(method: 'GET', url: 'https://x');
        expect(entry.responseImageBytes, isNull);
      });

      test('does not affect equality, hashCode or toString', () {
        final withBytes = entryWith(Uint8List.fromList([137, 80, 78, 71]));
        final without = entryWith(null);
        expect(withBytes, equals(without));
        expect(withBytes.hashCode, without.hashCode);
        expect(withBytes.toString(), without.toString());
      });

      test('copyWith keeps the same bytes object', () {
        final bytes = Uint8List.fromList([1, 2, 3]);
        final copied = entryWith(bytes).copyWith(statusCode: 404);
        expect(copied.responseImageBytes, same(bytes));
      });

      test('copyWith(clearResponseImageBytes: true) drops the bytes', () {
        final original = entryWith(Uint8List.fromList([1, 2, 3]));
        final cleared = original.copyWith(clearResponseImageBytes: true);
        expect(cleared.responseImageBytes, isNull);
        expect(cleared, equals(original));
      });
    });

    group('requestBodyLength / responseBodyLength', () {
      test(
        'default to null; the size getters fall back to the stored text',
        () {
          final entry = NetworkEntry(
            method: 'POST',
            url: 'https://x',
            requestBody: 'abc',
            responseBody: '日本',
            timestamp: fixedTime,
          );
          expect(entry.requestBodyLength, isNull);
          expect(entry.responseBodyLength, isNull);
          expect(entry.requestSizeBytes, 3);
          expect(entry.responseSizeBytes, 6);
        },
      );

      test(
        'the size getters report a recorded length over the text, even 0',
        () {
          final entry = NetworkEntry(
            method: 'POST',
            url: 'https://x',
            requestBody: '[binary 0 bytes]$kTruncatedMarker',
            responseBody: '[image/png, 7.9 KB]$kTruncatedMarker',
            requestBodyLength: 0,
            responseBodyLength: 8100,
            timestamp: fixedTime,
          );
          expect(entry.requestSizeBytes, 0);
          expect(entry.responseSizeBytes, 8100);
        },
      );

      test('copyWith sets them and keeps them when not given', () {
        final base = NetworkEntry(method: 'GET', url: 'https://x');
        final sized = base.copyWith(
          requestBodyLength: 5,
          responseBodyLength: 7,
        );
        expect(sized.requestBodyLength, 5);
        expect(sized.responseBodyLength, 7);

        final kept = sized.copyWith(statusCode: 200);
        expect(kept.requestBodyLength, 5);
        expect(kept.responseBodyLength, 7);
      });

      test('equality and hashCode see each of them', () {
        final base = NetworkEntry(
          method: 'GET',
          url: 'https://x',
          timestamp: fixedTime,
        );
        final request = base.copyWith(requestBodyLength: 1);
        final response = base.copyWith(responseBodyLength: 1);

        expect(request, isNot(equals(base)));
        expect(response, isNot(equals(base)));
        expect(request, isNot(equals(response)));
        expect(request.hashCode, isNot(base.hashCode));
        expect(response.hashCode, isNot(base.hashCode));
        expect(request, equals(base.copyWith(requestBodyLength: 1)));
        expect(request.hashCode, base.copyWith(requestBodyLength: 1).hashCode);
      });

      test('a copy without preview bytes still equals the original', () {
        // Bookmarking and preview eviction find their slot through this.
        final original = NetworkEntry(
          method: 'GET',
          url: 'https://x/img',
          responseImageBytes: Uint8List(8),
          responseBodyLength: 8,
          timestamp: fixedTime,
        );
        final cleared = original.copyWith(clearResponseImageBytes: true);
        expect(cleared, equals(original));
        expect(cleared.hashCode, original.hashCode);
        expect(cleared.responseBodyLength, 8);
      });
    });

    group('truncateBody', () {
      test('returns null for null input', () {
        expect(NetworkEntry.truncateBody(null), isNull);
      });

      test('returns body unchanged when within limit', () {
        final body = 'a' * 100;
        expect(NetworkEntry.truncateBody(body), body);
      });

      test('returns body unchanged at exactly the limit', () {
        final body = 'a' * kNetworkBodyMaxLength;
        expect(NetworkEntry.truncateBody(body), body);
      });

      test('truncates body exceeding the limit and appends marker', () {
        final body = 'a' * (kNetworkBodyMaxLength + 50);
        final result = NetworkEntry.truncateBody(body)!;
        expect(result.length, kNetworkBodyMaxLength + kTruncatedMarker.length);
        expect(result.endsWith(kTruncatedMarker), isTrue);
        expect(
          result.substring(0, kNetworkBodyMaxLength),
          'a' * kNetworkBodyMaxLength,
        );
      });

      test(
        'backs up by one code unit when boundary splits a UTF-16 surrogate pair',
        () {
          // '😀' is composed of high surrogate 0xD83D and low surrogate 0xDE00.
          // Place it right at the boundary so the high surrogate sits at index
          // kNetworkBodyMaxLength - 1 (10239), which would otherwise be severed.
          const emoji = '😀';
          final prefix = 'a' * (kNetworkBodyMaxLength - 1);
          final body = '$prefix$emoji${'b' * 50}';

          final result = NetworkEntry.truncateBody(body)!;

          // Truncation should back up 1 code unit to avoid splitting the surrogate pair.
          expect(
            result.length,
            kNetworkBodyMaxLength - 1 + kTruncatedMarker.length,
          );
          expect(result.endsWith(kTruncatedMarker), isTrue);
          final content = result.substring(0, kNetworkBodyMaxLength - 1);
          expect(content, prefix);
          expect(content.contains(emoji), isFalse);

          // Result must be safely UTF-8 encodable and JSON encodable.
          expect(() => utf8.encode(result), returnsNormally);
          expect(() => jsonEncode(result), returnsNormally);
        },
      );

      test(
        'preserves entire surrogate pair when low surrogate falls on boundary',
        () {
          // Place emoji so its low surrogate sits exactly at index kNetworkBodyMaxLength - 1 (10239).
          const emoji = '😀';
          final prefix = 'a' * (kNetworkBodyMaxLength - 2);
          final body = '$prefix$emoji${'b' * 50}';

          final result = NetworkEntry.truncateBody(body)!;

          // Entire pair is within the limit, so full limit is retained.
          expect(
            result.length,
            kNetworkBodyMaxLength + kTruncatedMarker.length,
          );
          expect(result.endsWith(kTruncatedMarker), isTrue);
          final content = result.substring(0, kNetworkBodyMaxLength);
          expect(content, '$prefix$emoji');

          expect(() => utf8.encode(result), returnsNormally);
          expect(() => jsonEncode(result), returnsNormally);
        },
      );
    });

    group('TimestampedEntry contract', () {
      test('NetworkEntry is a TimestampedEntry', () {
        final entry = NetworkEntry(
          method: 'GET',
          url: 'https://x',
          timestamp: fixedTime,
        );
        expect(entry, isA<TimestampedEntry>());
      });

      test('displayTime formats as HH:mm:ss.mmm', () {
        final entry = NetworkEntry(
          method: 'GET',
          url: 'https://x',
          timestamp: DateTime(2026, 6, 9, 14, 30, 1, 123),
        );
        expect(entry.displayTime, '14:30:01.123');
      });

      test('displayTime zero-pads all components', () {
        final entry = NetworkEntry(
          method: 'GET',
          url: 'https://x',
          timestamp: DateTime(2026, 1, 1, 1, 2, 3, 4),
        );
        expect(entry.displayTime, '01:02:03.004');
      });
    });

    group('structured error fields', () {
      test('defaults to null when not provided', () {
        final entry = NetworkEntry(
          method: 'GET',
          url: 'https://x',
          timestamp: fixedTime,
        );
        expect(entry.errorType, isNull);
        expect(entry.errorStackTrace, isNull);
      });

      test('copyWith sets errorType and errorStackTrace', () {
        final base = NetworkEntry(
          method: 'POST',
          url: 'https://api',
          timestamp: fixedTime,
        );
        final updated = base.copyWith(
          errorType: DioExceptionType.connectionError,
          errorStackTrace: '#0 foo\n#1 bar',
        );
        expect(updated.errorType, DioExceptionType.connectionError);
        expect(updated.errorStackTrace, '#0 foo\n#1 bar');
        expect(updated.method, base.method);
        expect(updated.url, base.url);
      });

      test('copyWith preserves errorType when not specified', () {
        final base = NetworkEntry(
          method: 'GET',
          url: 'https://x',
          timestamp: fixedTime,
          errorType: DioExceptionType.badResponse,
        );
        final updated = base.copyWith(isReplay: true);
        expect(updated.errorType, DioExceptionType.badResponse);
        expect(updated.isReplay, isTrue);
      });

      test('equality differs when errorType differs', () {
        final a = NetworkEntry(
          method: 'GET',
          url: 'https://x',
          timestamp: fixedTime,
          errorType: DioExceptionType.connectionError,
        );
        final b = NetworkEntry(
          method: 'GET',
          url: 'https://x',
          timestamp: fixedTime,
          errorType: DioExceptionType.badResponse,
        );
        expect(a, isNot(equals(b)));
        expect(a.hashCode, isNot(b.hashCode));
      });

      test('equality differs when errorStackTrace differs', () {
        final a = NetworkEntry(
          method: 'GET',
          url: 'https://x',
          timestamp: fixedTime,
          errorStackTrace: '#0 foo',
        );
        final b = NetworkEntry(
          method: 'GET',
          url: 'https://x',
          timestamp: fixedTime,
          errorStackTrace: '#0 bar',
        );
        expect(a, isNot(equals(b)));
        expect(a.hashCode, isNot(b.hashCode));
      });

      test(
        'equality and hashCode same when errorType and errorStackTrace match',
        () {
          final a = NetworkEntry(
            method: 'POST',
            url: 'https://api',
            timestamp: fixedTime,
            errorType: DioExceptionType.badResponse,
            errorStackTrace: '#0 trace',
          );
          final b = NetworkEntry(
            method: 'POST',
            url: 'https://api',
            timestamp: fixedTime,
            errorType: DioExceptionType.badResponse,
            errorStackTrace: '#0 trace',
          );
          expect(a, equals(b));
          expect(a.hashCode, b.hashCode);
        },
      );
    });

    group('derived getters', () {
      test('size getters count UTF-8 bytes, 0 for null', () {
        final entry = NetworkEntry(
          method: 'POST',
          url: 'https://x',
          requestBody: 'abc',
          responseBody: '日本', // 2 chars, 6 UTF-8 bytes
          timestamp: fixedTime,
        );
        expect(entry.requestSizeBytes, 3);
        expect(entry.responseSizeBytes, 6);

        final empty = NetworkEntry(
          method: 'GET',
          url: 'https://x',
          timestamp: fixedTime,
        );
        expect(empty.requestSizeBytes, 0);
        expect(empty.responseSizeBytes, 0);
      });

      test('queryParameters parsed from url', () {
        final entry = NetworkEntry(
          method: 'GET',
          url: 'https://api.test/path?page=2&q=hello',
          timestamp: fixedTime,
        );
        expect(entry.queryParameters, {'page': '2', 'q': 'hello'});

        final none = NetworkEntry(
          method: 'GET',
          url: 'https://api.test/path',
          timestamp: fixedTime,
        );
        expect(none.queryParameters, isEmpty);
      });

      test('contentType read case-insensitively from headers', () {
        final entry = NetworkEntry(
          method: 'GET',
          url: 'https://x',
          requestHeaders: {'Content-Type': 'application/json'},
          responseHeaders: {'content-type': 'text/html'},
          timestamp: fixedTime,
        );
        expect(entry.requestContentType, 'application/json');
        expect(entry.responseContentType, 'text/html');
      });

      test('isRequestJson / isResponseJson detection', () {
        final json = NetworkEntry(
          method: 'POST',
          url: 'https://x',
          requestBody: '{"a":1}',
          responseBody: '[1,2,3]',
          timestamp: fixedTime,
        );
        expect(json.isRequestJson, isTrue);
        expect(json.isResponseJson, isTrue);

        final plain = NetworkEntry(
          method: 'GET',
          url: 'https://x',
          responseBody: 'hello world',
          timestamp: fixedTime,
        );
        expect(plain.isResponseJson, isFalse);
      });

      test('isTruncated true when a body carries the marker', () {
        final truncated = NetworkEntry(
          method: 'GET',
          url: 'https://x',
          responseBody: 'data$kTruncatedMarker',
          timestamp: fixedTime,
        );
        expect(truncated.isTruncated, isTrue);

        final normal = NetworkEntry(
          method: 'GET',
          url: 'https://x',
          responseBody: 'data',
          timestamp: fixedTime,
        );
        expect(normal.isTruncated, isFalse);
      });
    });

    group('origin / pageUrl provenance', () {
      test('defaults to dio origin with null pageUrl', () {
        final entry = NetworkEntry(method: 'GET', url: 'https://x');
        expect(entry.origin, NetworkOrigin.dio);
        expect(entry.pageUrl, isNull);
      });

      test('webview origin and pageUrl survive copyWith', () {
        final entry = NetworkEntry(
          method: 'GET',
          url: 'https://x',
          origin: NetworkOrigin.webview,
          pageUrl: 'https://m.example.com/pay',
        );
        final copy = entry.copyWith(statusCode: 200);
        expect(copy.origin, NetworkOrigin.webview);
        expect(copy.pageUrl, 'https://m.example.com/pay');
      });

      test('copyWith 可單獨指定 origin 與 pageUrl', () {
        final base = NetworkEntry(method: 'GET', url: 'https://x');
        final copied = base.copyWith(
          origin: NetworkOrigin.webview,
          pageUrl: 'https://m.example.com',
        );
        expect(copied.origin, NetworkOrigin.webview);
        expect(copied.pageUrl, 'https://m.example.com');
      });

      test('equality 對 origin 與 pageUrl 逐欄敏感', () {
        final base = NetworkEntry(
          method: 'GET',
          url: 'https://x',
          timestamp: fixedTime,
        );
        final originOnly = NetworkEntry(
          method: 'GET',
          url: 'https://x',
          origin: NetworkOrigin.webview,
          timestamp: fixedTime,
        );
        final pageUrlOnly = NetworkEntry(
          method: 'GET',
          url: 'https://x',
          pageUrl: 'https://m.example.com',
          timestamp: fixedTime,
        );
        expect(base, isNot(equals(originOnly)));
        expect(base, isNot(equals(pageUrlOnly)));
      });

      test('equality distinguishes origin and pageUrl', () {
        final base = NetworkEntry(
          method: 'GET',
          url: 'https://x',
          timestamp: fixedTime,
        );
        final webview = NetworkEntry(
          method: 'GET',
          url: 'https://x',
          origin: NetworkOrigin.webview,
          pageUrl: 'https://m.example.com',
          timestamp: fixedTime,
        );
        expect(base, isNot(equals(webview)));
        expect(base, equals(base.copyWith()));
      });
    });

    group('id', () {
      test('generates globally monotonically increasing ids across models', () {
        final log = LogEntry(message: 'm', timestamp: fixedTime);
        final net = NetworkEntry(
          method: 'GET',
          url: 'https://x',
          timestamp: fixedTime,
        );
        final nav = NavigatorEntry(
          action: NavigatorAction.push,
          routeName: '/x',
          timestamp: fixedTime,
        );
        final db = DatabaseEntry(
          operation: DatabaseOperation.query,
          tableName: 't',
          timestamp: fixedTime,
        );

        expect(log.id, matches(RegExp(r'^log_\d+$')));
        expect(net.id, matches(RegExp(r'^network_\d+$')));
        expect(nav.id, matches(RegExp(r'^nav_\d+$')));
        expect(db.id, matches(RegExp(r'^db_\d+$')));

        int seq(String id) => int.parse(id.split('_').last);
        expect(seq(net.id), greaterThan(seq(log.id)));
        expect(seq(nav.id), greaterThan(seq(net.id)));
        expect(seq(db.id), greaterThan(seq(nav.id)));
      });

      test('copyWith inherits id and preserves sourceDio WeakReference', () {
        final dio = Dio();
        final pending = NetworkEntry(
          method: 'GET',
          url: 'https://x',
          sourceDio: dio,
          responseImageBytes: Uint8List.fromList([1, 2, 3]),
          timestamp: fixedTime,
        );
        final completed = pending.copyWith(
          statusCode: 200,
          isComplete: true,
          clearResponseImageBytes: true,
        );
        expect(completed.id, pending.id);
        expect(completed.sourceDio?.target, same(dio));
        expect(completed.responseImageBytes, isNull);
      });

      test(
        'excluded from == / hashCode and preserved across RingBuffer.replace',
        () {
          final pending = NetworkEntry(
            method: 'GET',
            url: 'https://x',
            timestamp: fixedTime,
          );
          final identicalCopy = NetworkEntry(
            method: 'GET',
            url: 'https://x',
            timestamp: fixedTime,
          );
          expect(pending.id, isNot(identicalCopy.id));
          expect(pending, equals(identicalCopy));
          expect(pending.hashCode, identicalCopy.hashCode);

          final buffer = RingBuffer<NetworkEntry>(10)..add(pending);
          final completed = pending.copyWith(statusCode: 200, isComplete: true);
          expect(buffer.replace(pending, completed), isTrue);
          expect(buffer.items.single.isComplete, isTrue);
          expect(buffer.items.single.id, pending.id);
        },
      );

      test('replace targets the exact instance among == entries', () {
        final a = NetworkEntry(
          method: 'GET',
          url: 'https://x',
          timestamp: fixedTime,
        );
        final b = NetworkEntry(
          method: 'GET',
          url: 'https://x',
          timestamp: fixedTime,
        );
        expect(a, equals(b));

        final buffer = RingBuffer<NetworkEntry>(10)
          ..add(a)
          ..add(b);
        final completedB = b.copyWith(statusCode: 200, isComplete: true);
        expect(buffer.replace(b, completedB), isTrue);

        // Oldest-first: a untouched, b completed — ids stay unique.
        final byId = {for (final e in buffer.items) e.id: e};
        expect(byId.keys, unorderedEquals([a.id, b.id]));
        expect(byId[a.id]!.isComplete, isFalse);
        expect(byId[b.id]!.isComplete, isTrue);
      });
    });
  });
}
