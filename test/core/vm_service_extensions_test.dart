import 'dart:convert';
import 'dart:developer' show ServiceExtensionResponse, registerExtension;
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inspector_kit/src/core/flutter_inspector.dart';
import 'package:flutter_inspector_kit/src/core/vm_service_extensions.dart';
import 'package:flutter_inspector_kit/src/models/database_operation.dart';
import 'package:flutter_inspector_kit/src/models/log_level.dart';
import 'package:flutter_inspector_kit/src/models/navigator_action.dart';
import 'package:flutter_inspector_kit/src/models/navigator_entry.dart';
import 'package:flutter_inspector_kit/src/models/network_entry.dart';
import 'package:flutter_inspector_kit/src/models/network_origin.dart';
import 'package:flutter_inspector_kit/src/models/timestamped_entry.dart';
import 'package:flutter_inspector_kit/src/utils/agent_prompt.dart';
import 'package:flutter_inspector_kit/src/utils/redaction.dart';
import 'package:flutter_test/flutter_test.dart';

class _ThrowingToJson {
  Map<String, dynamic> toJson() => throw StateError('toJson boom');

  @override
  String toString() => 'fallback-from-throwing-toJson';
}

class _ThrowingToString {
  @override
  String toString() => throw StateError('toString boom');
}

class _CustomObject {
  @override
  String toString() => 'custom-obj';
}

Map<String, dynamic> _decodeResult(ServiceExtensionResponse response) {
  expect(response.isError(), isFalse, reason: response.errorDetail);
  final decoded = jsonDecode(response.result!);
  expect(decoded, isA<Map<String, dynamic>>());
  return decoded as Map<String, dynamic>;
}

Map<String, dynamic> _decodeError(
  ServiceExtensionResponse response, {
  required int expectedCode,
}) {
  expect(response.isError(), isTrue);
  expect(response.errorCode, expectedCode);
  final decoded = jsonDecode(response.errorDetail!);
  expect(decoded, isA<Map<String, dynamic>>());
  return decoded as Map<String, dynamic>;
}

void main() {
  tearDown(resetVmServiceExtensionTargetForTesting);

  FlutterInspector createInspector({
    bool redactSensitiveData = true,
    int maxTraceBackEntries = 50,
    int bufferSize = 500,
  }) {
    return FlutterInspector(
      navigatorKey: GlobalKey<NavigatorState>(),
      redactSensitiveData: redactSensitiveData,
      maxTraceBackEntries: maxTraceBackEntries,
      bufferSize: bufferSize,
    );
  }

  group('ext.flutter_inspector.query', () {
    test('defaults limit to 50 and discloses total and truncated', () async {
      final inspector = createInspector();
      final base = DateTime(2026, 12, 21, 10, 0, 0);
      for (var i = 0; i < 60; i++) {
        inspector.log('msg $i', timestamp: base.add(Duration(seconds: i)));
      }

      final resp = await dispatchVmServiceExtension(kExtQuery, const {});
      final body = _decodeResult(resp);
      expect(body['entries'], hasLength(50));
      expect(body['total'], 60);
      expect(body['truncated'], isTrue);
      expect(body['redacted'], isTrue);
    });

    test('sets truncated to false when total equals limit', () async {
      final inspector = createInspector();
      for (var i = 0; i < 50; i++) {
        inspector.log('msg $i');
      }

      final resp = await dispatchVmServiceExtension(kExtQuery, const {
        'limit': '50',
      });
      final body = _decodeResult(resp);
      expect(body['entries'], hasLength(50));
      expect(body['total'], 50);
      expect(body['truncated'], isFalse);
    });

    test('clamps limit > 200 to 200 in both RPC and pure function', () async {
      final inspector = createInspector();
      for (var i = 0; i < 210; i++) {
        inspector.log('msg $i');
      }

      final resp = await dispatchVmServiceExtension(kExtQuery, const {
        'limit': '500',
      });
      final body = _decodeResult(resp);
      expect(body['entries'], hasLength(200));
      expect(body['total'], 210);
      expect(body['truncated'], isTrue);

      final pureHigh = queryInspectorEntries(inspector, limit: 999);
      expect(pureHigh['entries'], hasLength(200));
      expect(pureHigh['truncated'], isTrue);

      final pureLow = queryInspectorEntries(inspector, limit: 0);
      expect(pureLow['entries'], hasLength(1));
      expect(pureLow['truncated'], isTrue);
    });

    test('rejects invalid limit and treats empty limit as default', () async {
      final inspector = createInspector();
      inspector.log('one');

      for (final bad in ['0', '-1', 'abc']) {
        final resp = await dispatchVmServiceExtension(kExtQuery, {
          'limit': bad,
        });
        final err = _decodeError(
          resp,
          expectedCode: ServiceExtensionResponse.invalidParams,
        );
        expect(err['code'], 'invalid_params');
      }

      final emptyResp = await dispatchVmServiceExtension(kExtQuery, const {
        'limit': '   ',
      });
      final body = _decodeResult(emptyResp);
      expect(body['entries'], hasLength(1));
    });

    test(
      'filters by timeRangeMs deterministically and validates bounds',
      () async {
        final inspector = createInspector();
        final now = DateTime(2026, 12, 21, 12, 0, 0);
        inspector.log(
          'old',
          timestamp: now.subtract(const Duration(seconds: 61)),
        );
        inspector.log(
          'boundary',
          timestamp: now.subtract(const Duration(seconds: 60)),
        );
        inspector.log('at-now', timestamp: now);

        final all = queryInspectorEntries(inspector, now: now);
        expect(all['total'], 3);

        final within60s = queryInspectorEntries(
          inspector,
          timeRange: const Duration(seconds: 60),
          now: now,
        );
        expect(within60s['total'], 2);

        final zeroWindow = queryInspectorEntries(
          inspector,
          timeRange: Duration.zero,
          now: now,
        );
        expect(zeroWindow['total'], 1);

        final rpcZero = await dispatchVmServiceExtension(kExtQuery, const {
          'timeRangeMs': '0',
        });
        _decodeResult(rpcZero);

        final rpcEmpty = await dispatchVmServiceExtension(kExtQuery, const {
          'timeRangeMs': '',
        });
        expect(_decodeResult(rpcEmpty)['total'], 3);

        for (final bad in ['-1', 'abc', '9223372036854775807']) {
          final resp = await dispatchVmServiceExtension(kExtQuery, {
            'timeRangeMs': bad,
          });
          final err = _decodeError(
            resp,
            expectedCode: ServiceExtensionResponse.invalidParams,
          );
          expect(err['code'], 'invalid_params');
        }
      },
    );

    test(
      'filters by sources supporting comma-separated and JSON array',
      () async {
        final inspector = createInspector();
        inspector.log('l1');
        inspector.logNetwork(
          NetworkEntry(method: 'GET', url: 'https://example.com/a'),
        );
        inspector.navigatorInspector.add(
          NavigatorEntry(action: NavigatorAction.push, routeName: '/home'),
        );
        inspector.database(DatabaseOperation.query, 'users');

        final single = _decodeResult(
          await dispatchVmServiceExtension(kExtQuery, const {'sources': 'log'}),
        );
        expect(single['total'], 1);
        expect((single['entries'] as List).single['source'], 'log');

        final trailingComma = _decodeResult(
          await dispatchVmServiceExtension(kExtQuery, const {
            'sources': 'log, ',
          }),
        );
        expect(trailingComma['total'], 1);

        final multi = _decodeResult(
          await dispatchVmServiceExtension(kExtQuery, const {
            'sources': 'log, network',
          }),
        );
        expect(multi['total'], 2);

        final jsonArray = _decodeResult(
          await dispatchVmServiceExtension(kExtQuery, const {
            'sources': '["log","db"]',
          }),
        );
        expect(jsonArray['total'], 2);
        final sourcesReturned = (jsonArray['entries'] as List)
            .map((e) => (e as Map)['source'])
            .toSet();
        expect(sourcesReturned, {'log', 'db'});

        final empty = _decodeResult(
          await dispatchVmServiceExtension(kExtQuery, const {'sources': '  '}),
        );
        expect(empty['total'], 4);

        for (final bad in [
          ',,,',
          'unknown',
          '[]',
          '["log", 123]',
          '["unknown"]',
          '[not-json',
          '{"log":true}',
        ]) {
          final resp = await dispatchVmServiceExtension(kExtQuery, {
            'sources': bad,
          });
          _decodeError(
            resp,
            expectedCode: ServiceExtensionResponse.invalidParams,
          );
        }
      },
    );

    test(
      'filters by errorsOnly matching diagnostic_report semantics',
      () async {
        final inspector = createInspector();
        inspector.log('info', level: LogLevel.info);
        inspector.log('debug', level: LogLevel.debug);
        inspector.log('warn', level: LogLevel.warning);
        inspector.log('err', level: LogLevel.error);
        inspector.logNetwork(
          NetworkEntry(
            method: 'GET',
            url: 'https://example.com/ok',
            statusCode: 200,
            isComplete: true,
          ),
        );
        inspector.logNetwork(
          NetworkEntry(
            method: 'GET',
            url: 'https://example.com/500',
            statusCode: 500,
            isComplete: true,
          ),
        );
        inspector.navigatorInspector.add(
          NavigatorEntry(action: NavigatorAction.push, routeName: '/home'),
        );
        inspector.database(DatabaseOperation.insert, 'orders');

        final body = _decodeResult(
          await dispatchVmServiceExtension(kExtQuery, const {
            'errorsOnly': 'true',
          }),
        );
        expect(body['total'], 3);
        final summaries = [
          for (final item in body['entries'] as List)
            (item as Map)['summary'] as String,
        ];
        // Independent of isErrorEntry: exactly the warning log, the error log
        // and the 500 response, none of the benign entries.
        expect(summaries.where((s) => s.contains('warn')), hasLength(1));
        expect(summaries.where((s) => s.contains('err')), hasLength(1));
        expect(summaries.where((s) => s.contains('/500')), hasLength(1));

        final emptyErrorsOnly = _decodeResult(
          await dispatchVmServiceExtension(kExtQuery, const {'errorsOnly': ''}),
        );
        expect(emptyErrorsOnly['total'], 8);

        final invalid = await dispatchVmServiceExtension(kExtQuery, const {
          'errorsOnly': 'yes',
        });
        _decodeError(
          invalid,
          expectedCode: ServiceExtensionResponse.invalidParams,
        );
      },
    );

    test(
      'filters by exact route label and remains strictly read-only',
      () async {
        final inspector = createInspector();
        inspector.navigatorInspector.add(
          NavigatorEntry(action: NavigatorAction.push, routeName: '/cart'),
        );
        inspector.log('on cart');
        inspector.navigatorInspector.add(
          NavigatorEntry(action: NavigatorAction.push, routeName: '/profile'),
        );
        inspector.log('on profile');

        final revisionBefore = inspector.registry.revision.value;

        final body = _decodeResult(
          await dispatchVmServiceExtension(kExtQuery, const {'route': '/cart'}),
        );
        expect(body['total'], 2);
        for (final item in body['entries'] as List) {
          expect((item as Map)['route'], '/cart');
        }

        final emptyRoute = _decodeResult(
          await dispatchVmServiceExtension(kExtQuery, const {'route': ' '}),
        );
        expect(emptyRoute['total'], 4);

        expect(inspector.registry.revision.value, revisionBefore);
      },
    );
  });

  group('ext.flutter_inspector.getDetail', () {
    test('returns full redacted detail for all 4 entry types', () async {
      final inspector = createInspector(redactSensitiveData: true);
      final fixed = DateTime(2026, 12, 21, 14, 30, 1, 123);

      inspector.navigatorInspector.add(
        NavigatorEntry(
          action: NavigatorAction.push,
          routeName: '/checkout',
          widgetType: Scaffold,
          arguments: {'secret': 'top-secret', 'item': 42},
          queryParams: {'token': 'abc', 'tab': 'pay'},
          argParams: {'api_key': 'xyz', 'step': '2'},
          timestamp: fixed,
        ),
      );
      final navEntry = inspector.navigatorEntries.single;

      inspector.log(
        'log msg',
        level: LogLevel.warning,
        stackTrace: 'trace line',
        data: {'Authorization': 'Bearer secret', 'count': 3},
        timestamp: fixed.add(const Duration(seconds: 1)),
      );
      final logEntry = inspector.logEntries.single;

      final netEntry = inspector.logNetwork(
        NetworkEntry(
          method: 'POST',
          url: 'https://api.example.com/pay',
          statusCode: 500,
          duration: const Duration(milliseconds: 250),
          requestHeaders: {'Authorization': 'Bearer tok', 'Accept': 'json'},
          requestBody: '{"amount":10}',
          requestBodyLength: 13,
          responseHeaders: {'Set-Cookie': 'sid=1', 'X-Trace': 't1'},
          responseBody: '{"err":true}',
          responseBodyLength: 12,
          error: 'server fail',
          errorType: DioExceptionType.badResponse,
          errorStackTrace: 'net trace',
          isComplete: true,
          isReplay: true,
          origin: NetworkOrigin.webview,
          pageUrl: 'https://m.example.com/pay',
          responseImageBytes: Uint8List.fromList([137, 80, 78, 71]),
          sourceDio: Dio(),
          timestamp: fixed.add(const Duration(seconds: 2)),
        ),
      );

      inspector.database(
        DatabaseOperation.update,
        'orders',
        data: {'X-Api-Key': 'k123', 'status': 'paid'},
        affectedRows: 1,
      );
      final dbEntry = inspector.databaseEntries.single;

      // LogEntry detail
      final logDetail = _decodeResult(
        await dispatchVmServiceExtension(kExtGetDetail, {'id': logEntry.id}),
      );
      expect(logDetail['id'], logEntry.id);
      expect(logDetail['source'], 'log');
      expect(logDetail['timestamp'], logEntry.timestamp.toIso8601String());
      expect(logDetail['displayTime'], logEntry.displayTime);
      expect(logDetail['route'], 'Scaffold (/checkout)');
      expect(logDetail['isError'], isTrue);
      expect(logDetail['redacted'], isTrue);
      expect(logDetail['level'], 'warning');
      expect(logDetail['message'], 'log msg');
      expect(logDetail['stackTrace'], 'trace line');
      expect(logDetail['data'], {'Authorization': kRedactedValue, 'count': 3});

      // NetworkEntry detail
      final netDetail = _decodeResult(
        await dispatchVmServiceExtension(kExtGetDetail, {'id': netEntry.id}),
      );
      expect(netDetail['id'], netEntry.id);
      expect(netDetail['source'], 'network');
      expect(netDetail['method'], 'POST');
      expect(netDetail['url'], 'https://api.example.com/pay');
      expect(netDetail['statusCode'], 500);
      expect(netDetail['durationMs'], 250);
      expect(netDetail['requestHeaders'], {
        'Authorization': kRedactedValue,
        'Accept': 'json',
      });
      expect(netDetail['requestBody'], '{"amount":10}');
      expect(netDetail['requestBodyLength'], 13);
      expect(netDetail['responseHeaders'], {
        'Set-Cookie': kRedactedValue,
        'X-Trace': 't1',
      });
      expect(netDetail['responseBody'], '{"err":true}');
      expect(netDetail['responseBodyLength'], 12);
      expect(netDetail['error'], 'server fail');
      expect(netDetail['errorType'], 'badResponse');
      expect(netDetail['errorStackTrace'], 'net trace');
      expect(netDetail['isComplete'], isTrue);
      expect(netDetail['isReplay'], isTrue);
      expect(netDetail['origin'], 'webview');
      expect(netDetail['pageUrl'], 'https://m.example.com/pay');
      expect(netDetail['hasResponseImage'], isTrue);
      expect(netDetail['responseImageBytesLength'], 4);
      expect(netDetail.containsKey('responseImageBytes'), isFalse);
      expect(netDetail.containsKey('sourceDio'), isFalse);

      // NavigatorEntry detail (arguments omitted when redact == true)
      final navDetail = _decodeResult(
        await dispatchVmServiceExtension(kExtGetDetail, {'id': navEntry.id}),
      );
      expect(navDetail['id'], navEntry.id);
      expect(navDetail['source'], 'nav');
      expect(navDetail['action'], 'push');
      expect(navDetail['routeName'], '/checkout');
      expect(navDetail['widgetType'], 'Scaffold');
      expect(navDetail['queryParams'], {'token': kRedactedValue, 'tab': 'pay'});
      expect(navDetail['argParams'], {'api_key': kRedactedValue, 'step': '2'});
      expect(navDetail.containsKey('arguments'), isFalse);

      // DatabaseEntry detail
      final dbDetail = _decodeResult(
        await dispatchVmServiceExtension(kExtGetDetail, {'id': dbEntry.id}),
      );
      expect(dbDetail['id'], dbEntry.id);
      expect(dbDetail['source'], 'db');
      expect(dbDetail['operation'], 'update');
      expect(dbDetail['tableName'], 'orders');
      expect(dbDetail['affectedRows'], 1);
      expect(dbDetail['data'], {'X-Api-Key': kRedactedValue, 'status': 'paid'});
    });

    test(
      'preserves raw values and includes arguments when redactSensitiveData is false',
      () async {
        final inspector = createInspector(redactSensitiveData: false);

        inspector.navigatorInspector.add(
          NavigatorEntry(
            action: NavigatorAction.push,
            routeName: '/raw',
            arguments: {'token': 'raw-secret', 'obj': _CustomObject()},
            queryParams: {'token': 'q-secret'},
            argParams: {'api_key': 'a-secret'},
          ),
        );
        final nav = inspector.navigatorEntries.single;

        final net = inspector.logNetwork(
          NetworkEntry(
            method: 'GET',
            url: 'https://example.com/no-img',
            requestHeaders: {'Authorization': 'Bearer raw'},
          ),
        );

        final navDetail = _decodeResult(
          await dispatchVmServiceExtension(kExtGetDetail, {'id': nav.id}),
        );
        expect(navDetail['redacted'], isFalse);
        expect(navDetail['queryParams'], {'token': 'q-secret'});
        expect(navDetail['argParams'], {'api_key': 'a-secret'});
        expect(navDetail['arguments'], {
          'token': 'raw-secret',
          'obj': 'custom-obj',
        });

        final netDetail = _decodeResult(
          await dispatchVmServiceExtension(kExtGetDetail, {'id': net.id}),
        );
        expect(netDetail['requestHeaders'], {'Authorization': 'Bearer raw'});
        expect(netDetail['hasResponseImage'], isFalse);
        expect(netDetail['responseImageBytesLength'], isNull);
      },
    );

    test(
      'safely degrades non-JSON, cyclic, NaN, and throwing values across all 5 dynamic fields',
      () async {
        final inspector = createInspector(redactSensitiveData: false);

        final cyclic = <String, dynamic>{};
        cyclic['self'] = cyclic;

        inspector.log('cyclic log', data: cyclic);
        final cyclicLog = inspector.logEntries.first;

        inspector.log('nan log', data: {'n': double.nan});
        final nanLog = inspector.logEntries.first;

        inspector.log('throwing toJson log', data: {'x': _ThrowingToJson()});
        final throwingToJsonLog = inspector.logEntries.first;

        inspector.log(
          'throwing toString log',
          data: {'x': _ThrowingToString()},
        );
        final throwingToStringLog = inspector.logEntries.first;

        final netWithBadHeaders = inspector.logNetwork(
          NetworkEntry(
            method: 'GET',
            url: 'https://example.com/bad-headers',
            requestHeaders: {'cycle': cyclic, 'uri': Uri.parse('https://a.b')},
            responseHeaders: {'bad': _ThrowingToString()},
          ),
        );

        inspector.navigatorInspector.add(
          NavigatorEntry(
            action: NavigatorAction.push,
            routeName: '/bad-args',
            arguments: cyclic,
          ),
        );
        final navWithBadArgs = inspector.navigatorEntries.first;

        inspector.database(
          DatabaseOperation.insert,
          'items',
          data: {'inf': double.infinity},
        );
        final dbWithInfData = inspector.databaseEntries.first;

        inspector.database(
          DatabaseOperation.insert,
          'items_cyclic',
          data: cyclic,
        );
        final dbWithCyclicData = inspector.databaseEntries.first;

        final cyclicLogDetail = _decodeResult(
          await dispatchVmServiceExtension(kExtGetDetail, {'id': cyclicLog.id}),
        );
        expect(cyclicLogDetail['message'], 'cyclic log');
        expect(cyclicLogDetail['data'], '(unserializable data)');

        final nanLogDetail = _decodeResult(
          await dispatchVmServiceExtension(kExtGetDetail, {'id': nanLog.id}),
        );
        expect(nanLogDetail['data'], {'n': 'NaN'});

        final toJsonLogDetail = _decodeResult(
          await dispatchVmServiceExtension(kExtGetDetail, {
            'id': throwingToJsonLog.id,
          }),
        );
        expect(toJsonLogDetail['data'], {'x': 'fallback-from-throwing-toJson'});

        final toStringLogDetail = _decodeResult(
          await dispatchVmServiceExtension(kExtGetDetail, {
            'id': throwingToStringLog.id,
          }),
        );
        expect(toStringLogDetail['data'], '(unserializable data)');

        final netDetail = _decodeResult(
          await dispatchVmServiceExtension(kExtGetDetail, {
            'id': netWithBadHeaders.id,
          }),
        );
        expect(netDetail['url'], 'https://example.com/bad-headers');
        expect(netDetail['requestHeaders'], '(unserializable data)');
        expect(netDetail['responseHeaders'], '(unserializable data)');

        final navDetail = _decodeResult(
          await dispatchVmServiceExtension(kExtGetDetail, {
            'id': navWithBadArgs.id,
          }),
        );
        expect(navDetail['routeName'], '/bad-args');
        expect(navDetail['arguments'], '(unserializable data)');

        final dbInfDetail = _decodeResult(
          await dispatchVmServiceExtension(kExtGetDetail, {
            'id': dbWithInfData.id,
          }),
        );
        expect(dbInfDetail['tableName'], 'items');
        expect(dbInfDetail['data'], {'inf': 'Infinity'});

        final dbCyclicDetail = _decodeResult(
          await dispatchVmServiceExtension(kExtGetDetail, {
            'id': dbWithCyclicData.id,
          }),
        );
        expect(dbCyclicDetail['tableName'], 'items_cyclic');
        expect(dbCyclicDetail['data'], '(unserializable data)');
      },
    );

    test(
      'maps an Error thrown by a handler to -32002 internal_error',
      () async {
        final inspector = createInspector(redactSensitiveData: false);
        // Deep enough that jsonEncode overflows the stack (StackOverflowError).
        Object deep = 0;
        for (var i = 0; i < 200000; i++) {
          deep = [deep];
        }
        inspector.log('deep log', data: {'deep': deep});

        final err = _decodeError(
          await dispatchVmServiceExtension(kExtGetDetail, {
            'id': inspector.logEntries.first.id,
          }),
          expectedCode: ServiceExtensionResponse.extensionError - 2,
        );
        expect(err['code'], 'internal_error');
        expect(err['message'], contains('Stack Overflow'));
        // The handler reports the stack trace too, not just the error text.
        expect(err['message'], contains('\n#0'));
      },
    );

    test(
      'returns invalidParams for missing/blank id and -32001 for missing/evicted id',
      () async {
        final inspector = createInspector(bufferSize: 1);
        inspector.log('evicted');
        final evictedId = inspector.logEntries.single.id;
        inspector.log('kept');

        for (final params in [
          const <String, String>{},
          const {'id': ''},
          const {'id': '   '},
        ]) {
          final resp = await dispatchVmServiceExtension(kExtGetDetail, params);
          final err = _decodeError(
            resp,
            expectedCode: ServiceExtensionResponse.invalidParams,
          );
          expect(err['code'], 'invalid_params');
        }

        for (final missingId in [evictedId, 'unknown_999', 'log_"quoted"\n']) {
          final resp = await dispatchVmServiceExtension(kExtGetDetail, {
            'id': missingId,
          });
          final err = _decodeError(
            resp,
            expectedCode: ServiceExtensionResponse.extensionError - 1,
          );
          expect(err['code'], 'not_found');
        }
      },
    );
  });

  group('ext.flutter_inspector.traceFrom', () {
    test(
      'matches traceBack exactly and stops at push/replace with null disclosure',
      () async {
        final inspector = createInspector();
        final t0 = DateTime(2026, 12, 21, 10, 0, 0);

        inspector.navigatorInspector.add(
          NavigatorEntry(
            action: NavigatorAction.push,
            routeName: '/pay',
            timestamp: t0,
          ),
        );
        inspector.log(
          'before entry',
          timestamp: t0.subtract(const Duration(seconds: 1)),
        );
        inspector.log('step 1', timestamp: t0.add(const Duration(seconds: 1)));
        inspector.log('step 2', timestamp: t0.add(const Duration(seconds: 2)));
        final anchor = inspector.logEntries.first;

        final expected = traceBack(
          anchor,
          timeline: inspector.mergedTimeline(),
          route: '/pay',
          maxEntries: inspector.maxTraceBackEntries,
        );

        final body = _decodeResult(
          await dispatchVmServiceExtension(kExtTraceFrom, {'id': anchor.id}),
        );
        expect(body['route'], '/pay');
        expect(body['disclosure'], isNull);
        expect(expected.disclosure, isNull);
        expect((body['anchor'] as Map)['id'], anchor.id);

        final entries = body['entries'] as List;
        // Fixture-derived: step 1 and the push, stopping before 'before entry'.
        expect(entries, hasLength(2));
        expect(entries, hasLength(expected.entries.length));
        expect((entries[0] as Map)['summary'], contains('step 1'));
        expect((entries[1] as Map)['summary'], contains('push'));
        for (var i = 0; i < entries.length; i++) {
          expect(
            (entries[i] as Map)['summary'],
            entryOneLiner(expected.entries[i]),
          );
        }
      },
    );

    test(
      'uses custom inspector maxTraceBackEntries when maxEntries is omitted or empty',
      () async {
        final inspector = createInspector(maxTraceBackEntries: 2);
        final t0 = DateTime(2026, 12, 21, 11, 0, 0);

        inspector.navigatorInspector.add(
          NavigatorEntry(
            action: NavigatorAction.push,
            routeName: '/long',
            timestamp: t0,
          ),
        );
        for (var i = 1; i <= 5; i++) {
          inspector.log('e$i', timestamp: t0.add(Duration(seconds: i)));
        }
        final anchor = inspector.logEntries.first;

        final expected = traceBack(
          anchor,
          timeline: inspector.mergedTimeline(),
          route: '/long',
          maxEntries: 2,
        );

        final body = _decodeResult(
          await dispatchVmServiceExtension(kExtTraceFrom, {
            'id': anchor.id,
            'maxEntries': '  ',
          }),
        );
        expect(body['entries'], hasLength(2));
        expect(body['disclosure'], expected.disclosure);
        expect(body['disclosure'], isNotNull);
      },
    );

    test('discloses when no route entry point exists in buffer', () async {
      final inspector = createInspector();
      final t0 = DateTime(2026, 12, 21, 12, 0, 0);

      inspector.navigatorInspector.add(
        NavigatorEntry(
          action: NavigatorAction.push,
          routeName: '/orphan',
          timestamp: t0,
        ),
      );
      inspector.log('a', timestamp: t0.add(const Duration(seconds: 1)));
      inspector.log('b', timestamp: t0.add(const Duration(seconds: 2)));
      // Clear navigator history so entry point is missing.
      inspector.clearNavigator();
      final anchor = inspector.logEntries.first;

      final expected = traceBack(
        anchor,
        timeline: inspector.mergedTimeline(),
        route: '/orphan',
        maxEntries: 50,
      );

      final body = _decodeResult(
        await dispatchVmServiceExtension(kExtTraceFrom, {'id': anchor.id}),
      );
      expect(body['entries'], hasLength(1));
      expect(body['disclosure'], expected.disclosure);
      expect(body['disclosure'], contains('no route entry point in buffer'));
    });

    test(
      'returns empty entries and null disclosure when anchor has no route',
      () async {
        final inspector = createInspector();
        inspector.log('boot log');
        final anchor = inspector.logEntries.single;

        final body = _decodeResult(
          await dispatchVmServiceExtension(kExtTraceFrom, {'id': anchor.id}),
        );
        expect(body['route'], isNull);
        expect(body['entries'], isEmpty);
        expect(body['disclosure'], isNull);
      },
    );

    test('clamps maxEntries > 200 to 200, matching query limit', () async {
      final inspector = createInspector();
      final t0 = DateTime(2026, 12, 21, 10, 0, 0);

      inspector.navigatorInspector.add(
        NavigatorEntry(
          action: NavigatorAction.push,
          routeName: '/pay',
          timestamp: t0,
        ),
      );
      for (var i = 1; i <= 300; i++) {
        inspector.log('step $i', timestamp: t0.add(Duration(seconds: i)));
      }
      final anchor = inspector.logEntries.first;

      final body = _decodeResult(
        await dispatchVmServiceExtension(kExtTraceFrom, {
          'id': anchor.id,
          'maxEntries': '1000',
        }),
      );
      expect(body['entries'] as List, hasLength(kMaxQueryLimit));
      expect(body['disclosure'], isNotNull);
    });

    test('validates id and maxEntries and handles not_found', () async {
      final inspector = createInspector();
      inspector.log('x');
      final id = inspector.logEntries.single.id;

      _decodeError(
        await dispatchVmServiceExtension(kExtTraceFrom, const {}),
        expectedCode: ServiceExtensionResponse.invalidParams,
      );

      for (final badMax in ['0', '-5', 'abc']) {
        _decodeError(
          await dispatchVmServiceExtension(kExtTraceFrom, {
            'id': id,
            'maxEntries': badMax,
          }),
          expectedCode: ServiceExtensionResponse.invalidParams,
        );
      }

      final notFound = _decodeError(
        await dispatchVmServiceExtension(kExtTraceFrom, const {
          'id': 'log_999999',
        }),
        expectedCode: ServiceExtensionResponse.extensionError - 1,
      );
      expect(notFound['code'], 'not_found');
    });
  });

  group('lifecycle & re-entrancy guard', () {
    test(
      'multiple instances do not throw and old detach does not clear newer target',
      () async {
        final first = createInspector();
        first.log('from first');

        final second = createInspector();
        second.log('from second');

        // Detaching the older inspector must not clear `second`.
        first.detach();
        final body = _decodeResult(
          await dispatchVmServiceExtension(kExtQuery, const {}),
        );
        expect(body['total'], 1);
        expect(
          (body['entries'] as List).single['summary'],
          contains('from second'),
        );

        // Detaching the active inspector clears target; even invalid params get -32000 first.
        second.detach();
        final noTarget = _decodeError(
          await dispatchVmServiceExtension(kExtQuery, const {'limit': 'bad'}),
          expectedCode: ServiceExtensionResponse.extensionError,
        );
        expect(noTarget['code'], 'no_active_target');
      },
    );

    test('registers all three methods with the VM', () {
      createInspector();
      createInspector();
      // dart:developer has no lookup API, but it rejects a second registration
      // of a name, which proves bindVmServiceExtensions registered it.
      for (final method in [kExtQuery, kExtGetDetail, kExtTraceFrom]) {
        expect(
          () => registerExtension(method, dispatchVmServiceExtension),
          throwsArgumentError,
          reason: method,
        );
      }
    });

    test(
      'unknown method returns invalidParams when target is active',
      () async {
        createInspector();
        final err = _decodeError(
          await dispatchVmServiceExtension(
            'ext.flutter_inspector.unknown',
            const {},
          ),
          expectedCode: ServiceExtensionResponse.invalidParams,
        );
        expect(err['code'], 'invalid_params');
      },
    );

    testWidgets('attach -> detach -> attach re-binds active target', (
      tester,
    ) async {
      final navKey = GlobalKey<NavigatorState>();
      final inspector = FlutterInspector(navigatorKey: navKey);
      inspector.log('alive');

      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navKey,
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () => inspector.attach(context: context),
                child: const Text('Attach'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Attach'));
      await tester.pump();

      inspector.detach();
      _decodeError(
        await dispatchVmServiceExtension(kExtQuery, const {}),
        expectedCode: ServiceExtensionResponse.extensionError,
      );

      await tester.tap(find.text('Attach'));
      await tester.pump();

      final body = _decodeResult(
        await dispatchVmServiceExtension(kExtQuery, const {}),
      );
      expect(body['total'], 1);

      inspector.detach();
    });
  });
}
