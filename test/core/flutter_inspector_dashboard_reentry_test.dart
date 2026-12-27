import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_inspector_kit/flutter_inspector_kit.dart';
import 'package:flutter_inspector_kit/src/observers/inspector_route_names.dart';
import 'package:flutter_inspector_kit/src/ui/dashboard/dashboard_modal.dart';
import 'package:flutter_inspector_kit/src/ui/dashboard/export_report_sheet.dart';
import 'package:flutter_inspector_kit/src/ui/widgets/inspector_fab.dart';
import 'package:flutter_test/flutter_test.dart';

class _EmptyDiagnosticInfoSource implements DiagnosticInfoSource {
  const _EmptyDiagnosticInfoSource();

  @override
  Future<DiagnosticInfo> collect() async => const DiagnosticInfo();
}

int _currentTabIndex(WidgetTester tester) {
  return DefaultTabController.of(tester.element(find.byType(TabBarView))).index;
}

Widget _buildHostApp(
  GlobalKey<NavigatorState> navigatorKey, {
  String label = 'Host Home',
  TransitionBuilder? builder,
}) {
  return MaterialApp(
    navigatorKey: navigatorKey,
    builder: builder,
    home: Scaffold(body: Center(child: Text(label))),
  );
}

void main() {
  group('FlutterInspector dashboard reentry guard', () {
    testWidgets('re-opening while dashboard is open is a no-op across FAB, API, '
        'crash notification, and MagicalTap', (tester) async {
      final originalDebugPrint = debugPrint;
      debugPrint = (String? message, {int? wrapWidth}) {};

      try {
        final navKey = GlobalKey<NavigatorState>();
        final inspector = FlutterInspector(
          navigatorKey: navKey,
          showCrashNotification: true,
        );
        addTearDown(inspector.detach);

        var magicalTapFired = 0;

        await tester.pumpWidget(
          _buildHostApp(
            navKey,
            builder: (context, child) {
              return FlutterInspectorMagicalTap(
                tapCount: 3,
                timeout: const Duration(seconds: 5),
                onTap: () {
                  magicalTapFired++;
                  inspector.openDashboard();
                },
                child: child ?? const SizedBox.shrink(),
              );
            },
          ),
        );

        inspector.attach(context: tester.element(find.text('Host Home')));
        await tester.pump();
        expect(find.byType(InspectorFab), findsOneWidget);

        // Open dashboard via FAB and switch to Network tab (index 1).
        await tester.tap(find.byType(InspectorFab));
        await tester.pumpAndSettle();
        expect(find.byType(DashboardModal), findsOneWidget);

        await tester.tap(find.text('Network'));
        await tester.pumpAndSettle();
        expect(_currentTabIndex(tester), 1);

        // (1) Re-tapping FAB while open must be a no-op.
        await tester.tap(find.byType(InspectorFab));
        await tester.pumpAndSettle();
        expect(find.byType(DashboardModal), findsOneWidget);
        expect(_currentTabIndex(tester), 1);

        // (2) Direct API calls (including initialIndex: 1 and 2).
        // `_initNetworkNotifier` (lib/src/core/flutter_inspector.dart:479) is a
        // single-line delegate `() => openDashboard(initialIndex: 1)` and is
        // not exposed as a field. Following this package's mock-free convention
        // (test/notifications/network_notifier_test.dart:33-39), we neither
        // pollute the global plugin singleton nor fabricate an orphan notifier;
        // calling `openDashboard(initialIndex: 1)` exercises that exact target.
        inspector.openDashboard(initialIndex: 1);
        await tester.pumpAndSettle();
        expect(find.byType(DashboardModal), findsOneWidget);
        expect(_currentTabIndex(tester), 1);

        inspector.openDashboard(initialIndex: 2);
        await tester.pumpAndSettle();
        expect(find.byType(DashboardModal), findsOneWidget);
        expect(_currentTabIndex(tester), 1);

        // (3) Real wired crash notification tap callback.
        final crashOnTap = inspector.crashNotifierForTesting?.onTap;
        expect(crashOnTap, isNotNull);
        crashOnTap?.call();
        await tester.pumpAndSettle();
        expect(find.byType(DashboardModal), findsOneWidget);
        expect(_currentTabIndex(tester), 1);

        // (4) MagicalTap gesture while dashboard is open.
        for (var i = 0; i < 3; i++) {
          await tester.tap(find.text('Flutter Inspector'));
          await tester.pump();
        }
        await tester.pumpAndSettle();
        expect(magicalTapFired, 1);
        expect(find.byType(DashboardModal), findsOneWidget);
        expect(_currentTabIndex(tester), 1);

        // A single close returns directly to the host screen.
        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();
        expect(find.byType(DashboardModal), findsNothing);
        expect(find.text('Host Home'), findsOneWidget);

        inspector.detach();
        await tester.pump();
      } finally {
        // Not addTearDown: the binding's invariant check runs before it.
        debugPrint = originalDebugPrint;
      }
    });

    testWidgets(
      'consecutive synchronous openDashboard calls in the same frame open '
      'only one modal',
      (tester) async {
        final navKey = GlobalKey<NavigatorState>();
        final inspector = FlutterInspector(navigatorKey: navKey);

        await tester.pumpWidget(_buildHostApp(navKey));

        inspector.openDashboard();
        inspector.openDashboard(initialIndex: 2);
        await tester.pumpAndSettle();

        expect(find.byType(DashboardModal), findsOneWidget);
        expect(_currentTabIndex(tester), 0);
      },
    );

    testWidgets(
      'reopens cleanly after closing via AppBar close button, Navigator.pop, '
      'and Layout Inspect action',
      (tester) async {
        final navKey = GlobalKey<NavigatorState>();
        final inspector = FlutterInspector(navigatorKey: navKey);

        await tester.pumpWidget(_buildHostApp(navKey));

        inspector.openDashboard();
        await tester.pumpAndSettle();
        expect(find.byType(DashboardModal), findsOneWidget);

        // (1) Close via AppBar close button, then reopen on Network tab.
        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();
        expect(find.byType(DashboardModal), findsNothing);

        inspector.openDashboard(initialIndex: 1);
        await tester.pumpAndSettle();
        expect(find.byType(DashboardModal), findsOneWidget);
        expect(_currentTabIndex(tester), 1);

        // (2) Close via Navigator.pop, then reopen.
        expect(navKey.currentState, isNotNull);
        navKey.currentState?.pop();
        await tester.pumpAndSettle();
        expect(find.byType(DashboardModal), findsNothing);

        inspector.openDashboard();
        await tester.pumpAndSettle();
        expect(find.byType(DashboardModal), findsOneWidget);

        // (3) Close via Layout Inspect action, dismiss overlay, then reopen.
        await tester.tap(find.byTooltip('Inspect layout'));
        await tester.pumpAndSettle();
        expect(find.byType(DashboardModal), findsNothing);
        expect(find.text('Tap a widget to inspect'), findsOneWidget);

        await tester.tap(find.byTooltip('Close layout inspector'));
        await tester.pumpAndSettle();
        expect(find.byTooltip('Close layout inspector'), findsNothing);

        inspector.openDashboard();
        await tester.pumpAndSettle();
        expect(find.byType(DashboardModal), findsOneWidget);
      },
    );

    testWidgets(
      'reopens immediately on synchronous pop before any pump without '
      'clobbering the new modal',
      (tester) async {
        final navKey = GlobalKey<NavigatorState>();
        final inspector = FlutterInspector(navigatorKey: navKey);

        await tester.pumpWidget(_buildHostApp(navKey));

        inspector.openDashboard();
        await tester.pumpAndSettle();
        expect(find.byType(DashboardModal), findsOneWidget);
        expect(_currentTabIndex(tester), 0);

        // Pop and immediately reopen in the same synchronous turn (zero pump).
        expect(navKey.currentState, isNotNull);
        navKey.currentState?.pop();
        inspector.openDashboard(initialIndex: 2);
        await tester.pumpAndSettle();

        expect(find.byType(DashboardModal), findsOneWidget);
        expect(_currentTabIndex(tester), 2);

        // The new modal must remain guarded against re-entry.
        inspector.openDashboard(initialIndex: 0);
        await tester.pumpAndSettle();

        expect(find.byType(DashboardModal), findsOneWidget);
        expect(_currentTabIndex(tester), 2);
      },
    );

    testWidgets(
      'reentry guard stays active while a child route or ExportReportSheet is '
      'pushed above dashboard',
      (tester) async {
        final navKey = GlobalKey<NavigatorState>();
        final inspector = FlutterInspector(
          navigatorKey: navKey,
          diagnosticInfoSource: const _EmptyDiagnosticInfoSource(),
        );

        await tester.pumpWidget(_buildHostApp(navKey));

        inspector.openDashboard();
        await tester.pumpAndSettle();
        expect(find.byType(DashboardModal), findsOneWidget);

        // Open ExportReportSheet above the dashboard.
        await tester.tap(find.byTooltip('Export diagnostic report'));
        await tester.pumpAndSettle();
        expect(find.byType(ExportReportSheet), findsOneWidget);

        inspector.openDashboard();
        await tester.pumpAndSettle();
        expect(
          find.byType(DashboardModal, skipOffstage: false),
          findsOneWidget,
        );

        // Dismiss ExportReportSheet, then push an opaque child route above.
        expect(navKey.currentState, isNotNull);
        navKey.currentState?.pop();
        await tester.pumpAndSettle();
        expect(find.byType(ExportReportSheet), findsNothing);

        unawaited(
          navKey.currentState?.push<void>(
            MaterialPageRoute<void>(
              builder: (_) => const Scaffold(body: Text('Child Page')),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Child Page'), findsOneWidget);

        inspector.openDashboard();
        await tester.pumpAndSettle();

        expect(
          find.byType(DashboardModal, skipOffstage: false),
          findsOneWidget,
        );
        expect(find.byType(DashboardModal), findsNothing);
        expect(
          ModalRoute.of(tester.element(find.text('Child Page')))?.isCurrent,
          isTrue,
        );
      },
    );

    testWidgets(
      'reopens cleanly after dashboard route is removed via pushAndRemoveUntil',
      (tester) async {
        final navKey = GlobalKey<NavigatorState>();
        final inspector = FlutterInspector(navigatorKey: navKey);

        await tester.pumpWidget(_buildHostApp(navKey));

        inspector.openDashboard();
        await tester.pumpAndSettle();
        expect(find.byType(DashboardModal), findsOneWidget);

        expect(navKey.currentState, isNotNull);
        unawaited(
          navKey.currentState?.pushAndRemoveUntil<void>(
            MaterialPageRoute<void>(
              builder: (_) => const Scaffold(body: Text('New Root')),
            ),
            (_) => false,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(DashboardModal), findsNothing);
        expect(find.text('New Root'), findsOneWidget);

        inspector.openDashboard();
        await tester.pumpAndSettle();
        expect(find.byType(DashboardModal), findsOneWidget);
      },
    );

    testWidgets(
      'recovers cleanly when host MaterialApp is unmounted directly while '
      'dashboard is open',
      (tester) async {
        final navKey = GlobalKey<NavigatorState>();
        final inspector = FlutterInspector(navigatorKey: navKey);

        await tester.pumpWidget(_buildHostApp(navKey));

        inspector.openDashboard();
        await tester.pumpAndSettle();
        expect(find.byType(DashboardModal), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        expect(find.byType(DashboardModal), findsNothing);

        await tester.pumpWidget(_buildHostApp(navKey, label: 'Remounted Host'));
        inspector.openDashboard();
        await tester.pumpAndSettle();
        expect(find.byType(DashboardModal), findsOneWidget);
      },
    );

    testWidgets(
      'recovers cleanly when host MaterialApp is unmounted in the same frame '
      'before dashboard builds',
      (tester) async {
        final navKey = GlobalKey<NavigatorState>();
        final inspector = FlutterInspector(navigatorKey: navKey);

        await tester.pumpWidget(_buildHostApp(navKey));

        inspector.openDashboard();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        expect(find.byType(DashboardModal), findsNothing);

        await tester.pumpWidget(_buildHostApp(navKey, label: 'Remounted Host'));
        inspector.openDashboard();
        await tester.pumpAndSettle();
        expect(find.byType(DashboardModal), findsOneWidget);
      },
    );

    testWidgets(
      'no-ops silently when navigatorKey has no mounted context and does not '
      'lock after synchronous Navigator.of failure',
      (tester) async {
        final navKey = GlobalKey<NavigatorState>();
        final inspector = FlutterInspector(navigatorKey: navKey);

        // (a) Before mount: currentContext is null -> silent no-op.
        expect(navKey.currentContext, isNull);
        expect(inspector.openDashboard, returnsNormally);

        // (b) Mounted without a Navigator ancestor -> throws synchronously.
        await tester.pumpWidget(SizedBox(key: navKey));
        expect(inspector.openDashboard, throwsFlutterError);

        // (c) Unmount, mount a real MaterialApp, and verify recovery.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();

        await tester.pumpWidget(_buildHostApp(navKey));
        inspector.openDashboard();
        await tester.pumpAndSettle();
        expect(find.byType(DashboardModal), findsOneWidget);
      },
    );

    testWidgets(
      'preserves non-dismissible modal barrier and kInspectorDashboardRoute '
      'settings',
      (tester) async {
        final navKey = GlobalKey<NavigatorState>();
        final inspector = FlutterInspector(navigatorKey: navKey);

        await tester.pumpWidget(_buildHostApp(navKey));

        inspector.openDashboard();
        await tester.pumpAndSettle();

        final route = ModalRoute.of(
          tester.element(find.byType(DashboardModal)),
        );
        expect(route, isNotNull);
        expect(route?.barrierDismissible, isFalse);
        expect(route?.settings.name, kInspectorDashboardRoute);
        expect(route?.barrierColor, const Color(0x80000000));
      },
    );

    testWidgets(
      'multiple FlutterInspector instances maintain isolated dashboard state',
      (tester) async {
        final navKeyA = GlobalKey<NavigatorState>();
        final navKeyB = GlobalKey<NavigatorState>();
        final inspectorA = FlutterInspector(navigatorKey: navKeyA);
        final inspectorB = FlutterInspector(navigatorKey: navKeyB);

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Row(
              children: [
                Expanded(child: _buildHostApp(navKeyA, label: 'App A')),
                Expanded(child: _buildHostApp(navKeyB, label: 'App B')),
              ],
            ),
          ),
        );

        inspectorA.openDashboard();
        await tester.pumpAndSettle();
        expect(find.byType(DashboardModal), findsOneWidget);

        // Opening B while A is open succeeds (2 modals total).
        inspectorB.openDashboard();
        await tester.pumpAndSettle();
        expect(find.byType(DashboardModal), findsNWidgets(2));

        // Each instance blocks its own re-entry.
        inspectorA.openDashboard();
        await tester.pumpAndSettle();
        expect(find.byType(DashboardModal), findsNWidgets(2));

        inspectorB.openDashboard();
        await tester.pumpAndSettle();
        expect(find.byType(DashboardModal), findsNWidgets(2));

        // Closing A leaves B open and guarded.
        expect(navKeyA.currentState, isNotNull);
        navKeyA.currentState?.pop();
        await tester.pumpAndSettle();
        expect(find.byType(DashboardModal), findsOneWidget);

        inspectorB.openDashboard();
        await tester.pumpAndSettle();
        expect(find.byType(DashboardModal), findsOneWidget);

        // A can reopen after closing.
        inspectorA.openDashboard();
        await tester.pumpAndSettle();
        expect(find.byType(DashboardModal), findsNWidgets(2));
      },
    );

    testWidgets(
      'detach() does not close an open dashboard or clear the reentry guard',
      (tester) async {
        final navKey = GlobalKey<NavigatorState>();
        final inspector = FlutterInspector(navigatorKey: navKey);
        addTearDown(inspector.detach);

        await tester.pumpWidget(_buildHostApp(navKey));

        inspector.attach(context: tester.element(find.text('Host Home')));
        await tester.pump();
        expect(find.byType(InspectorFab), findsOneWidget);

        await tester.tap(find.byType(InspectorFab));
        await tester.pumpAndSettle();
        expect(find.byType(DashboardModal), findsOneWidget);

        inspector.detach();
        await tester.pump();
        expect(find.byType(InspectorFab), findsNothing);
        expect(find.byType(DashboardModal), findsOneWidget);

        // Guard remains active after detach().
        inspector.openDashboard();
        await tester.pumpAndSettle();
        expect(find.byType(DashboardModal), findsOneWidget);

        // Closing the dashboard allows reopening cleanly.
        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();
        expect(find.byType(DashboardModal), findsNothing);

        inspector.openDashboard();
        await tester.pumpAndSettle();
        expect(find.byType(DashboardModal), findsOneWidget);
      },
    );
  });
}
