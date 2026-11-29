import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inspector_kit/src/ui/theme/theme.dart';
import 'package:flutter_inspector_kit/src/ui/widgets/detail_section.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget host(Widget section) => MaterialApp(home: Scaffold(body: section));

  group('DetailSection copy button', () {
    testWidgets('no copyText means no copy button', (tester) async {
      await tester.pumpWidget(
        host(const DetailSection(title: 'Body', child: Text('x'))),
      );

      expect(find.text('Body'), findsOneWidget);
      expect(find.byIcon(Icons.copy), findsNothing);
    });

    testWidgets(
      'copyText adds a Copy <title> button after trailing, read only on tap',
      (tester) async {
        String? copied;
        final messenger = tester.binding.defaultBinaryMessenger
          ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'Clipboard.setData') {
              copied = (call.arguments as Map)['text'] as String?;
            }
            return null;
          });
        addTearDown(
          () =>
              messenger.setMockMethodCallHandler(SystemChannels.platform, null),
        );
        var reads = 0;

        await tester.pumpWidget(
          host(
            DetailSection(
              title: 'Body',
              trailing: const Text('toggle'),
              copyText: () {
                reads++;
                return 'payload';
              },
              child: const Text('x'),
            ),
          ),
        );

        final copy = find.byTooltip('Copy Body');
        expect(copy, findsOneWidget);
        // Copy sits right of trailing, the same spot in every section.
        expect(
          tester.getCenter(copy).dx,
          greaterThan(tester.getCenter(find.text('toggle')).dx),
        );
        // Building must not pay for the text.
        expect(reads, 0);

        await tester.tap(copy);
        await tester.pumpAndSettle();

        expect(reads, 1);
        expect(copied, 'payload');
      },
    );

    testWidgets('title row with the widest Log toggle fits 320 dp', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      // Mirrors LogDetailView: same list padding, same raw-mode toggle.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(
              padding: ThemePadding.paddingAll12,
              children: [
                DetailSection(
                  title: 'Stack Trace',
                  trailing: TextButton.icon(
                    onPressed: () {},
                    icon: const Icon(Icons.unfold_less),
                    label: const Text('Show concise'),
                  ),
                  copyText: () => 'trace',
                  child: const Text('x'),
                ),
              ],
            ),
          ),
        ),
      );

      // Measured margin under the test font is 0.8 dp (plan §1.4).
      expect(tester.takeException(), isNull);
      // 48 dp is the a11y tap-target floor: overflow is never fixed by
      // shrinking it.
      expect(tester.getSize(find.byType(IconButton)).width, 48);
    });

    testWidgets('title row wraps instead of overflowing at 1.5x text scale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.5)),
            child: child!,
          ),
          home: Scaffold(
            body: ListView(
              padding: ThemePadding.paddingAll12,
              children: [
                DetailSection(
                  title: 'Stack Trace',
                  trailing: TextButton.icon(
                    onPressed: () {},
                    icon: const Icon(Icons.unfold_less),
                    label: const Text('Show concise'),
                  ),
                  copyText: () => 'trace',
                  child: const Text('x'),
                ),
              ],
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.byIcon(Icons.copy), findsOneWidget);
    });

    testWidgets('copy button stays at the far right of a wide card', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        host(
          ListView(
            children: [
              DetailSection(
                title: 'Body',
                copyText: () => 'x',
                child: const Text('x'),
              ),
            ],
          ),
        ),
      );

      final card = tester.getRect(find.byType(Card));
      final button = tester.getRect(find.byType(IconButton));
      // Card inner padding is 12 dp (ThemePadding.paddingAll12).
      expect(button.right, closeTo(card.right - 12, 0.5));
    });
  });
}
