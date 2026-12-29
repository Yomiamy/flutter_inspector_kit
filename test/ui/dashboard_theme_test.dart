import 'package:flutter/material.dart';
import 'package:flutter_inspector_kit/src/core/flutter_inspector.dart';
import 'package:flutter_inspector_kit/src/models/key_value_browser_source.dart';
import 'package:flutter_inspector_kit/src/ui/dashboard/dashboard_modal.dart';
import 'package:flutter_inspector_kit/src/ui/dashboard/export_report_sheet.dart';
import 'package:flutter_inspector_kit/src/ui/dashboard/tabs/console_tab.dart';
import 'package:flutter_inspector_kit/src/ui/theme/theme.dart';
import 'package:flutter_test/flutter_test.dart';

class _Data {
  static const String openButtonLabel = 'Open dashboard';
  static const String customTabTitle = 'HostTab';
  static const String customBodyText = 'Host Custom Tab Body';
  static const String kvKey = 'api_token';
  static const String kvValue = 'secret_123';

  static final ThemeData customLightHostTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    scaffoldBackgroundColor: const Color(0xFFFDF8F0),
    colorScheme: const ColorScheme.light(primary: Color(0xFF6A1B9A)),
  );

  static final ThemeData customDarkHostTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: const Color(0xFF0A192F),
    colorScheme: const ColorScheme.dark(primary: Color(0xFFFF6D00)),
  );

  static final ThemeData localOverrideHostTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    scaffoldBackgroundColor: const Color(0xFFEEF7F2),
    colorScheme: const ColorScheme.light(primary: Color(0xFF00695C)),
  );
}

class _FakeKvSource implements KeyValueBrowserSource {
  @override
  String get name => 'Prefs';

  @override
  Future<List<KeyValueEntry>> listAll() async => const [
    KeyValueEntry(
      key: _Data.kvKey,
      value: _Data.kvValue,
      type: KeyValueType.string,
    ),
  ];

  @override
  Future<void> setValue(String key, Object? value) async {}

  @override
  Future<void> remove(String key) async {}

  @override
  Future<void> clear() async {}
}

void _expectInspectorDark(ThemeData actual) {
  expect(actual.brightness, Brightness.dark);
  expect(actual.scaffoldBackgroundColor, ThemeColor.color13161B);
  expect(actual.cardColor, ThemeColor.color1B1F25);
  expect(actual.dividerColor, ThemeColor.color2C323B);
  expect(actual.colorScheme, InspectorTheme.dark.colorScheme);
  expect(actual.dialogTheme, InspectorTheme.dark.dialogTheme);
  expect(actual.bottomSheetTheme, InspectorTheme.dark.bottomSheetTheme);
  expect(actual.tabBarTheme, InspectorTheme.dark.tabBarTheme);
}

void main() {
  group('DashboardModal dark theme consistency (AC-1)', () {
    for (final hostCase in <(String, ThemeData)>[
      ('light host', ThemeData.light()),
      ('dark host', ThemeData.dark()),
    ]) {
      testWidgets(
        'direct mount uses InspectorTheme.dark under ${hostCase.$1}',
        (tester) async {
          final inspector = FlutterInspector(
            navigatorKey: GlobalKey<NavigatorState>(),
          );

          await tester.pumpWidget(
            MaterialApp(
              theme: hostCase.$2,
              home: DashboardModal(inspector: inspector),
            ),
          );

          final dashboardScaffold = find.descendant(
            of: find.byType(DashboardModal),
            matching: find.byType(Scaffold),
          );
          final injectedTheme = tester.widget<Theme>(
            find
                .ancestor(of: dashboardScaffold, matching: find.byType(Theme))
                .first,
          );
          expect(injectedTheme.data, same(InspectorTheme.dark));

          final scaffoldTheme = Theme.of(tester.element(dashboardScaffold));
          final consoleTheme = Theme.of(
            tester.element(find.byType(ConsoleTab)),
          );
          _expectInspectorDark(scaffoldTheme);
          _expectInspectorDark(consoleTheme);

          final tabBar = tester.widget<TabBar>(find.byType(TabBar));
          expect(
            tabBar.indicatorPadding,
            const EdgeInsets.symmetric(vertical: ThemeSize.space4),
          );
        },
      );

      testWidgets(
        'DashboardModal.show uses InspectorTheme.dark under ${hostCase.$1}',
        (tester) async {
          final inspector = FlutterInspector(
            navigatorKey: GlobalKey<NavigatorState>(),
          );

          await tester.pumpWidget(
            MaterialApp(
              theme: hostCase.$2,
              home: Scaffold(
                body: Builder(
                  builder: (context) => ElevatedButton(
                    onPressed: () => DashboardModal.show(context, inspector),
                    child: const Text(_Data.openButtonLabel),
                  ),
                ),
              ),
            ),
          );

          await tester.tap(find.text(_Data.openButtonLabel));
          await tester.pumpAndSettle();

          final dashboardScaffold = find.descendant(
            of: find.byType(DashboardModal),
            matching: find.byType(Scaffold),
          );
          final injectedTheme = tester.widget<Theme>(
            find
                .ancestor(of: dashboardScaffold, matching: find.byType(Theme))
                .first,
          );
          expect(injectedTheme.data, same(InspectorTheme.dark));

          final consoleTheme = Theme.of(
            tester.element(find.byType(ConsoleTab)),
          );
          _expectInspectorDark(consoleTheme);
        },
      );
    }
  });

  group('DashboardModal dialog and bottom sheet inheritance (AC-2)', () {
    testWidgets(
      'ExportReportSheet inherits InspectorTheme.dark under light host',
      (tester) async {
        final inspector = FlutterInspector(
          navigatorKey: GlobalKey<NavigatorState>(),
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.light(),
            home: DashboardModal(inspector: inspector),
          ),
        );

        await tester.tap(find.byIcon(Icons.ios_share));
        await tester.pumpAndSettle();

        final sheetTheme = Theme.of(
          tester.element(find.byType(ExportReportSheet)),
        );
        _expectInspectorDark(sheetTheme);
        expect(
          sheetTheme.bottomSheetTheme.modalBackgroundColor,
          ThemeColor.color1B1F25,
        );
      },
    );

    testWidgets('showKeyValueEditDialog and showInspectorConfirm inherit '
        'InspectorTheme.dark under light host', (tester) async {
      final inspector = FlutterInspector(
        navigatorKey: GlobalKey<NavigatorState>(),
        keyValueSources: [_FakeKvSource()],
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.light(),
          home: DashboardModal(inspector: inspector),
        ),
      );

      await tester.tap(find.text('Storage'));
      await tester.pumpAndSettle();

      // Trigger showKeyValueEditDialog.
      await tester.tap(find.byIcon(Icons.edit));
      await tester.pumpAndSettle();
      final editDialogTheme = Theme.of(
        tester.element(find.byType(AlertDialog)),
      );
      _expectInspectorDark(editDialogTheme);
      expect(
        editDialogTheme.dialogTheme.backgroundColor,
        ThemeColor.color1B1F25,
      );

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      // Trigger showInspectorConfirm.
      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pumpAndSettle();
      final confirmDialogTheme = Theme.of(
        tester.element(find.byType(AlertDialog)),
      );
      _expectInspectorDark(confirmDialogTheme);
      expect(
        confirmDialogTheme.dialogTheme.backgroundColor,
        ThemeColor.color1B1F25,
      );
    });
  });

  group('DashboardModal customTab host theme isolation (AC-4)', () {
    for (final hostCase in <(String, ThemeData)>[
      ('custom light host', _Data.customLightHostTheme),
      ('custom dark host', _Data.customDarkHostTheme),
    ]) {
      testWidgets(
        'direct mount restores ${hostCase.$1} theme and Material surface '
        'for customTab',
        (tester) async {
          final inspector = FlutterInspector(
            navigatorKey: GlobalKey<NavigatorState>(),
            customTab: const Text(_Data.customBodyText),
            customTabTitle: _Data.customTabTitle,
          );

          await tester.pumpWidget(
            MaterialApp(
              theme: hostCase.$2,
              home: DashboardModal(inspector: inspector),
            ),
          );

          await tester.tap(find.text(_Data.customTabTitle));
          await tester.pumpAndSettle();

          final customElement = tester.element(find.text(_Data.customBodyText));
          final customTheme = Theme.of(customElement);
          expect(customTheme.brightness, hostCase.$2.brightness);
          expect(
            customTheme.scaffoldBackgroundColor,
            hostCase.$2.scaffoldBackgroundColor,
          );
          expect(
            customTheme.colorScheme.primary,
            hostCase.$2.colorScheme.primary,
          );

          final wrappingMaterial = tester.widget<Material>(
            find
                .ancestor(
                  of: find.text(_Data.customBodyText),
                  matching: find.byType(Material),
                )
                .first,
          );
          expect(wrappingMaterial.color, hostCase.$2.scaffoldBackgroundColor);
        },
      );
    }

    testWidgets(
      'DashboardModal.show preserves live MaterialApp theme updates for '
      'customTab when no local Theme override exists',
      (tester) async {
        final hostThemeNotifier = ValueNotifier<ThemeData>(
          _Data.customLightHostTheme,
        );
        addTearDown(hostThemeNotifier.dispose);

        final inspector = FlutterInspector(
          navigatorKey: GlobalKey<NavigatorState>(),
          customTab: const Text(_Data.customBodyText),
          customTabTitle: _Data.customTabTitle,
        );

        await tester.pumpWidget(
          ValueListenableBuilder<ThemeData>(
            valueListenable: hostThemeNotifier,
            builder: (context, theme, _) => MaterialApp(
              theme: theme,
              home: Scaffold(
                body: Builder(
                  builder: (homeContext) => ElevatedButton(
                    onPressed: () =>
                        DashboardModal.show(homeContext, inspector),
                    child: const Text(_Data.openButtonLabel),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text(_Data.openButtonLabel));
        await tester.pumpAndSettle();
        await tester.tap(find.text(_Data.customTabTitle));
        await tester.pumpAndSettle();

        expect(
          Theme.of(
            tester.element(find.text(_Data.customBodyText)),
          ).scaffoldBackgroundColor,
          _Data.customLightHostTheme.scaffoldBackgroundColor,
        );
        expect(
          tester
              .widget<Material>(
                find
                    .ancestor(
                      of: find.text(_Data.customBodyText),
                      matching: find.byType(Material),
                    )
                    .first,
              )
              .color,
          _Data.customLightHostTheme.scaffoldBackgroundColor,
        );

        // Switch host MaterialApp theme while dashboard is open.
        hostThemeNotifier.value = _Data.customDarkHostTheme;
        await tester.pumpAndSettle();

        final updatedCustomTheme = Theme.of(
          tester.element(find.text(_Data.customBodyText)),
        );
        expect(
          updatedCustomTheme.scaffoldBackgroundColor,
          _Data.customDarkHostTheme.scaffoldBackgroundColor,
        );
        expect(
          updatedCustomTheme.colorScheme.primary,
          _Data.customDarkHostTheme.colorScheme.primary,
        );
        expect(
          tester
              .widget<Material>(
                find
                    .ancestor(
                      of: find.text(_Data.customBodyText),
                      matching: find.byType(Material),
                    )
                    .first,
              )
              .color,
          _Data.customDarkHostTheme.scaffoldBackgroundColor,
        );
      },
    );

    testWidgets(
      'FlutterInspector.openDashboard preserves live MaterialApp theme updates '
      'for customTab while keeping built-in tabs dark',
      (tester) async {
        final hostThemeNotifier = ValueNotifier<ThemeData>(
          _Data.customLightHostTheme,
        );
        addTearDown(hostThemeNotifier.dispose);

        final navigatorKey = GlobalKey<NavigatorState>();
        final inspector = FlutterInspector(
          navigatorKey: navigatorKey,
          customTab: const Text(_Data.customBodyText),
          customTabTitle: _Data.customTabTitle,
        );

        await tester.pumpWidget(
          ValueListenableBuilder<ThemeData>(
            valueListenable: hostThemeNotifier,
            builder: (context, theme, _) => MaterialApp(
              navigatorKey: navigatorKey,
              theme: theme,
              home: const Scaffold(body: SizedBox.shrink()),
            ),
          ),
        );

        void expectCustomTabTheme(ThemeData expected) {
          final customTheme = Theme.of(
            tester.element(find.text(_Data.customBodyText)),
          );
          expect(customTheme.brightness, expected.brightness);
          expect(
            customTheme.scaffoldBackgroundColor,
            expected.scaffoldBackgroundColor,
          );
          expect(customTheme.colorScheme.primary, expected.colorScheme.primary);
          final wrappingMaterial = tester.widget<Material>(
            find
                .ancestor(
                  of: find.text(_Data.customBodyText),
                  matching: find.byType(Material),
                )
                .first,
          );
          expect(wrappingMaterial.color, expected.scaffoldBackgroundColor);
        }

        inspector.openDashboard();
        await tester.pumpAndSettle();

        // Built-in tab must use InspectorTheme.dark under light host.
        _expectInspectorDark(Theme.of(tester.element(find.byType(ConsoleTab))));

        await tester.tap(find.text(_Data.customTabTitle));
        await tester.pumpAndSettle();
        expectCustomTabTheme(_Data.customLightHostTheme);

        // Switch host MaterialApp theme while dashboard is open.
        hostThemeNotifier.value = _Data.customDarkHostTheme;
        await tester.pumpAndSettle();
        expectCustomTabTheme(_Data.customDarkHostTheme);

        // Built-in tab must remain InspectorTheme.dark after host theme switch.
        await tester.tap(find.text('Console'));
        await tester.pumpAndSettle();
        _expectInspectorDark(Theme.of(tester.element(find.byType(ConsoleTab))));
      },
    );

    testWidgets(
      'DashboardModal.show forwards a nested local Theme to customTab while '
      'keeping built-in tabs dark',
      (tester) async {
        final inspector = FlutterInspector(
          navigatorKey: GlobalKey<NavigatorState>(),
          customTab: const Text(_Data.customBodyText),
          customTabTitle: _Data.customTabTitle,
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: _Data.customLightHostTheme,
            home: Theme(
              data: _Data.localOverrideHostTheme,
              child: Scaffold(
                body: Builder(
                  builder: (localContext) => ElevatedButton(
                    onPressed: () =>
                        DashboardModal.show(localContext, inspector),
                    child: const Text(_Data.openButtonLabel),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text(_Data.openButtonLabel));
        await tester.pumpAndSettle();

        // Built-in tab must remain InspectorTheme.dark.
        _expectInspectorDark(Theme.of(tester.element(find.byType(ConsoleTab))));

        // Custom tab must receive the local override theme, not root or dark.
        await tester.tap(find.text(_Data.customTabTitle));
        await tester.pumpAndSettle();

        final customTheme = Theme.of(
          tester.element(find.text(_Data.customBodyText)),
        );
        expect(
          customTheme.scaffoldBackgroundColor,
          _Data.localOverrideHostTheme.scaffoldBackgroundColor,
        );
        expect(
          customTheme.colorScheme.primary,
          _Data.localOverrideHostTheme.colorScheme.primary,
        );

        final wrappingMaterial = tester.widget<Material>(
          find
              .ancestor(
                of: find.text(_Data.customBodyText),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(
          wrappingMaterial.color,
          _Data.localOverrideHostTheme.scaffoldBackgroundColor,
        );
      },
    );
  });
}
