import 'package:flutter/material.dart';
import 'package:flutter_inspector_kit/src/models/database_browser_source.dart';
import 'package:flutter_inspector_kit/src/observers/inspector_route_names.dart';
import 'package:flutter_inspector_kit/src/ui/dashboard/tabs/database/table_rows_view.dart';
import 'package:flutter_inspector_kit/src/ui/theme/theme.dart';
import 'package:flutter_test/flutter_test.dart';

class _Data {
  static const String openButtonLabel = 'Open detail';
  static const String detailMarker = 'Inspector Detail Content';
  static const String tableName = 'users';
  static const String cellValue = 'cell_payload';
  static const String cellDetailsTitle = 'Cell Details';
  static const String invalidRouteName = '/host_page';
}

class _FakeTableSource implements DatabaseBrowserSource {
  @override
  String get name => 'fake';

  @override
  Future<List<DatabaseTableInfo>> listTables() async => const [
    DatabaseTableInfo(name: _Data.tableName, rowCount: 1),
  ];

  @override
  Future<DatabaseTablePage> fetchRows(
    String tableName, {
    int limit = 200,
    int offset = 0,
  }) async {
    return const DatabaseTablePage(
      columns: ['value'],
      rows: [
        [_Data.cellValue],
      ],
      totalRows: 1,
    );
  }
}

void _expectInspectorDark(ThemeData? actual) {
  expect(actual, isNotNull);
  if (actual == null) return;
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
  group('pushInspectorRoute theme injection', () {
    for (final hostCase in <(String, ThemeData)>[
      ('light host', ThemeData.light()),
      ('dark host', ThemeData.dark()),
    ]) {
      testWidgets(
        'injects InspectorTheme.dark to both builder(ctx) and descendants '
        'under ${hostCase.$1}',
        (tester) async {
          ThemeData? builderCtxTheme;
          ThemeData? descendantTheme;

          await tester.pumpWidget(
            MaterialApp(
              theme: hostCase.$2,
              home: Scaffold(
                body: Builder(
                  builder: (context) => ElevatedButton(
                    onPressed: () {
                      pushInspectorRoute(context, kInspectorLogDetailRoute, (
                        routeCtx,
                      ) {
                        builderCtxTheme = Theme.of(routeCtx);
                        return Scaffold(
                          body: Builder(
                            builder: (childCtx) {
                              descendantTheme = Theme.of(childCtx);
                              return const Text(_Data.detailMarker);
                            },
                          ),
                        );
                      });
                    },
                    child: const Text(_Data.openButtonLabel),
                  ),
                ),
              ),
            ),
          );

          await tester.tap(find.text(_Data.openButtonLabel));
          await tester.pumpAndSettle();

          expect(find.text(_Data.detailMarker), findsOneWidget);
          final injectedThemeWidget = tester.widget<Theme>(
            find
                .ancestor(
                  of: find.text(_Data.detailMarker),
                  matching: find.byType(Theme),
                )
                .first,
          );
          expect(injectedThemeWidget.data, same(InspectorTheme.dark));
          _expectInspectorDark(builderCtxTheme);
          _expectInspectorDark(descendantTheme);
        },
      );
    }

    testWidgets('bottom sheet opened from a pushed detail page inherits '
        'InspectorTheme.dark under light host', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.light(),
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  pushInspectorRoute(
                    context,
                    kInspectorTableRowsRoute,
                    (_) => TableRowsView(
                      source: _FakeTableSource(),
                      tableName: _Data.tableName,
                    ),
                  );
                },
                child: const Text(_Data.openButtonLabel),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text(_Data.openButtonLabel));
      await tester.pumpAndSettle();

      await tester.tap(find.text(_Data.cellValue));
      await tester.pumpAndSettle();

      final sheetElement = tester.element(find.text(_Data.cellDetailsTitle));
      final sheetTheme = Theme.of(sheetElement);
      _expectInspectorDark(sheetTheme);
      expect(
        sheetTheme.bottomSheetTheme.modalBackgroundColor,
        ThemeColor.color1B1F25,
      );
    });

    testWidgets('still asserts that route name uses kInspectorRoutePrefix', (
      tester,
    ) async {
      late BuildContext capturedContext;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              capturedContext = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(
        () => pushInspectorRoute(
          capturedContext,
          _Data.invalidRouteName,
          (_) => const SizedBox.shrink(),
        ),
        throwsAssertionError,
      );
    });
  });
}
