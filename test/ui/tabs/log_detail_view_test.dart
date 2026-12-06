import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inspector_kit/src/core/flutter_inspector.dart';
import 'package:flutter_inspector_kit/src/models/log_entry.dart';
import 'package:flutter_inspector_kit/src/models/log_level.dart';
import 'package:flutter_inspector_kit/src/ui/dashboard/tabs/console/log_detail_view.dart';
import 'package:flutter_inspector_kit/src/utils/log_formatters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final t = DateTime(2026, 6, 20, 10, 30, 0);

  LogEntry fullEntry() => LogEntry(
    message: 'Something went wrong',
    level: LogLevel.error,
    stackTrace: '#0  main (file:///lib/main.dart:10:5)\n#1  runApp',
    data: {'exceptionType': 'StateError', 'source': 'zone'},
    timestamp: t,
  );

  LogEntry minimalEntry() =>
      LogEntry(message: 'Just a message', level: LogLevel.info, timestamp: t);

  /// Records every `Clipboard.setData` text; call the result for the latest.
  String? Function() captureClipboard(WidgetTester tester) {
    String? copied;
    final messenger = tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    return () => copied;
  }

  group('LogDetailView', () {
    testWidgets('renders message, level, timestamp, stackTrace and data', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 4000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(home: LogDetailView(entry: fullEntry())),
      );

      // AppBar title contains level and timestamp
      expect(find.textContaining('[error]'), findsOneWidget);

      // General section
      expect(find.text('General'), findsOneWidget);
      expect(find.text('Something went wrong'), findsWidgets);

      // Stack Trace section with SelectableText
      expect(find.text('Stack Trace'), findsOneWidget);
      expect(find.byType(SelectableText), findsWidgets);

      // Data section — KeyValueTable renders the entries
      expect(find.text('Data'), findsOneWidget);
      expect(find.textContaining('exceptionType'), findsOneWidget);
    });

    testWidgets('non-String errorCausingWidget/errorLocation do not crash', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: LogDetailView(
            entry: LogEntry(
              message: 'm',
              level: LogLevel.info,
              data: {'errorCausingWidget': 42, 'errorLocation': 3.14},
              timestamp: t,
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Error Widget:'), findsNothing);
      expect(find.text('Error Location:'), findsNothing);
    });

    testWidgets('null stackTrace and null data do not crash', (tester) async {
      await tester.pumpWidget(
        MaterialApp(home: LogDetailView(entry: minimalEntry())),
      );

      // Should render without throwing
      expect(find.text('General'), findsOneWidget);

      // Stack Trace section must NOT appear when stackTrace is null
      expect(find.text('Stack Trace'), findsNothing);

      // Data section shows emptyLabel when data is null
      expect(find.text('Data'), findsOneWidget);
      // KeyValueTable emptyLabel — '(no data)'
      expect(find.text('(no data)'), findsOneWidget);
    });

    testWidgets('Copy concise writes buildLogPlainText to clipboard', (
      tester,
    ) async {
      String? clipboardText;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            clipboardText = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );

      await tester.pumpWidget(
        MaterialApp(home: LogDetailView(entry: fullEntry())),
      );

      await tester.tap(find.byIcon(Icons.share));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Copy concise'));
      await tester.pumpAndSettle();

      expect(clipboardText, isNotNull);
      expect(clipboardText, contains('=== General ==='));
      expect(clipboardText, contains('Something went wrong'));
      expect(clipboardText, contains('=== Stack Trace ==='));
      expect(clipboardText, contains('=== Data ==='));
    });

    testWidgets('share menu contains Copy concise and Share items', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(home: LogDetailView(entry: fullEntry())),
      );

      await tester.tap(find.byIcon(Icons.share));
      await tester.pumpAndSettle();

      expect(find.text('Copy concise'), findsOneWidget);
      expect(find.text('Share concise…'), findsOneWidget);
      // No cURL option
      expect(find.text('Copy as cURL'), findsNothing);
    });
  });

  group('LogDetailView — agent prompt', () {
    testWidgets('hides the agent prompt item without an inspector', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(home: LogDetailView(entry: fullEntry())),
      );
      await tester.tap(find.byIcon(Icons.share));
      await tester.pumpAndSettle();

      expect(find.text('Copy prompt for AI agent'), findsNothing);
      expect(find.text('Copy concise'), findsOneWidget);
    });

    testWidgets('offers and copies the agent prompt with an inspector', (
      tester,
    ) async {
      final inspector = FlutterInspector(
        navigatorKey: GlobalKey<NavigatorState>(),
      );

      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: LogDetailView(entry: fullEntry(), inspector: inspector),
        ),
      );
      await tester.tap(find.byIcon(Icons.share));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Copy prompt for AI agent'));
      await tester.pumpAndSettle();

      expect(copied, isNotNull);
      expect(copied, contains('not a static-analysis conclusion'));
      expect(copied, contains('Something went wrong'));
      expect(
        copied,
        contains('Investigate the cause in this codebase and propose a fix.'),
      );
    });
  });

  group('LogDetailView — data tree', () {
    testWidgets('nested data expands to reveal the inner value', (
      tester,
    ) async {
      final entry = LogEntry(
        message: 'nested',
        level: LogLevel.info,
        data: {
          'a': {
            'b': {'c': 1},
          },
        },
        timestamp: t,
      );

      await tester.pumpWidget(MaterialApp(home: LogDetailView(entry: entry)));

      // Depth 0/1 start expanded: 'a' is visible, its grandchild is not.
      expect(find.text('a: {1}'), findsOneWidget);
      expect(find.text('c: 1'), findsNothing);

      await tester.tap(find.text('b: {1}'));
      await tester.pumpAndSettle();

      expect(find.text('c: 1'), findsOneWidget);
    });

    testWidgets('null data renders the empty label', (tester) async {
      await tester.pumpWidget(
        MaterialApp(home: LogDetailView(entry: minimalEntry())),
      );

      expect(find.text('(no data)'), findsOneWidget);
    });
  });

  group('LogDetailView — section copy (§P35)', () {
    const stack =
        '#0  main (file:///lib/main.dart:10:5)\n'
        '<asynchronous suspension>\n'
        '#1  runApp';

    LogEntry stackEntry() => LogEntry(
      message: 'boom',
      level: LogLevel.error,
      stackTrace: stack,
      timestamp: t,
    );

    testWidgets('stack trace copy follows the concise/raw toggle', (
      tester,
    ) async {
      final clipboard = captureClipboard(tester);
      await tester.pumpWidget(
        MaterialApp(home: LogDetailView(entry: stackEntry())),
      );
      final copy = find.byTooltip('Copy Stack Trace');
      expect(copy, findsOneWidget);
      expect(find.text('Show raw'), findsOneWidget);
      // Guards the fixture: identical modes would make this test vacuous.
      expect(normalizeStackTrace(stack), isNot(stack));

      await tester.tap(copy);
      await tester.pumpAndSettle();
      expect(clipboard(), normalizeStackTrace(stack));

      await tester.tap(find.text('Show raw'));
      await tester.pumpAndSettle();
      await tester.tap(copy);
      await tester.pumpAndSettle();
      expect(clipboard(), stack);
    });

    testWidgets('stack trace title row integrates at 320 dp in raw mode', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(home: LogDetailView(entry: stackEntry())),
      );
      await tester.tap(find.text('Show raw'));
      await tester.pumpAndSettle();

      // The width budget is asserted in detail_section_test; this only
      // checks the real view wires the same widest toggle next to copy.
      expect(find.text('Show concise'), findsOneWidget);
      expect(find.byTooltip('Copy Stack Trace'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('data copy is the raw JSON view, non-JSON values included', (
      tester,
    ) async {
      final clipboard = captureClipboard(tester);
      await tester.pumpWidget(
        MaterialApp(
          home: LogDetailView(
            entry: LogEntry(
              message: 'm',
              level: LogLevel.info,
              data: {
                'user': {'id': 1},
                'at': DateTime(2026, 6, 20, 10, 30),
              },
              timestamp: t,
            ),
          ),
        ),
      );

      await tester.tap(find.byTooltip('Copy Data'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        clipboard(),
        '{\n'
        '  "user": {\n'
        '    "id": 1\n'
        '  },\n'
        '  "at": "2026-06-20 10:30:00.000"\n'
        '}',
      );
      // Same text the JsonTreeViewer raw view shows.
      await tester.tap(find.text('Show raw'));
      await tester.pumpAndSettle();
      expect(
        find.byWidgetPredicate(
          (w) => w is SelectableText && w.data == clipboard(),
        ),
        findsOneWidget,
      );
    });

    testWidgets('null or empty data offers no copy button', (tester) async {
      for (final data in [null, <String, dynamic>{}]) {
        await tester.pumpWidget(
          MaterialApp(
            home: LogDetailView(
              entry: LogEntry(
                message: 'm',
                level: LogLevel.info,
                data: data,
                timestamp: t,
              ),
            ),
          ),
        );

        expect(find.text('(no data)'), findsOneWidget);
        expect(find.byTooltip('Copy Data'), findsNothing);
      }
    });
  });
}
