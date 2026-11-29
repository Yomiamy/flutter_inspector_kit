import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inspector_kit/src/utils/clipboard_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  /// Routes platform-channel calls to [handler] until the test ends.
  void mockPlatform(
    WidgetTester tester,
    Future<Object?>? Function(MethodCall call) handler,
  ) {
    final messenger = tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(SystemChannels.platform, handler);
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
  }

  /// A button that copies [text] through the helper under test.
  Widget copyButton(String text) => MaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (context) => TextButton(
          onPressed: () => safeCopyToClipboard(context, text),
          child: const Text('copy'),
        ),
      ),
    ),
  );

  group('safeCopyToClipboard', () {
    testWidgets('writes the text and confirms with a SnackBar', (tester) async {
      String? copied;
      mockPlatform(tester, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      });

      await tester.pumpWidget(copyButton('hello'));
      await tester.tap(find.text('copy'));
      await tester.pumpAndSettle();

      expect(copied, 'hello');
      expect(find.text('Copied to clipboard'), findsOneWidget);
    });

    testWidgets(
      'an unavailable clipboard shows a failure SnackBar instead of throwing',
      (tester) async {
        mockPlatform(tester, (call) async {
          if (call.method == 'Clipboard.setData') {
            throw PlatformException(code: 'unavailable');
          }
          return null;
        });

        await tester.pumpWidget(copyButton('hello'));
        await tester.tap(find.text('copy'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          find.text('Copy failed — clipboard unavailable'),
          findsOneWidget,
        );
        expect(find.text('Copied to clipboard'), findsNothing);
      },
    );

    testWidgets('a messenger disposed while the copy is pending is skipped', (
      tester,
    ) async {
      final gate = Completer<void>();
      String? copied;
      mockPlatform(tester, (call) async {
        if (call.method == 'Clipboard.setData') {
          await gate.future;
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      });

      await tester.pumpWidget(copyButton('late'));
      await tester.tap(find.text('copy'));
      await tester.pump();
      // Unmounts the ScaffoldMessenger that safeCopyToClipboard captured.
      await tester.pumpWidget(const SizedBox());
      gate.complete();
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(copied, 'late');
    });

    testWidgets('without a ScaffoldMessenger it still copies, silently', (
      tester,
    ) async {
      String? copied;
      mockPlatform(tester, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      });
      late BuildContext context;
      await tester.pumpWidget(
        Builder(
          builder: (c) {
            context = c;
            return const SizedBox();
          },
        ),
      );

      await safeCopyToClipboard(context, 'quiet');

      expect(copied, 'quiet');
    });
  });
}
