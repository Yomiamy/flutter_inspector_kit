import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../inspectors/log_inspector.dart';
import '../inspectors/navigator_inspector.dart';
import '../inspectors/navigator_stack_resolver.dart';
import '../interceptors/http_client_capture.dart';
import '../models/database_browser_source.dart';
import '../models/database_entry.dart';
import '../models/database_operation.dart';
import '../models/diagnostic_info.dart';
import '../models/key_value_browser_source.dart';
import '../models/log_entry.dart';
import '../sources/operation_log_source.dart';
import '../models/log_level.dart';
import '../models/navigator_entry.dart';
import '../models/network_entry.dart';
import '../models/timestamped_entry.dart';
import '../notifications/network_notifier.dart';
import '../observers/navigator_observer.dart';
import '../ui/dashboard/dashboard_modal.dart';
import 'inspector_overlay_manager.dart';
import 'inspector_registry.dart';
import 'lifecycle_handler.dart';
import 'performance_handler.dart';
import 'uncaught_error_handler.dart';
import '../version.dart';

/// The core entry point for the Flutter Inspector.
class FlutterInspector {
  /// Package version.
  static const String version = packageVersion;

  /// Optional widget for a 5th tab in the dashboard.
  final Widget? customTab;

  /// The title of the custom tab.
  final String customTabTitle;

  /// How many consecutive taps trigger the dashboard via MagicalTap.
  final int magicalTapCount;

  /// Whether to surface a live system notification summarising network calls.
  /// Defaults to `false` so apps opt in explicitly (and avoid permission
  /// prompts they didn't ask for).
  final bool showNetworkNotification;

  /// Whether to surface a system notification when an uncaught error is
  /// captured. Defaults to `false` so apps opt in explicitly.
  ///
  /// **Requires [captureUncaughtErrors] (or a manual [setupErrorHandlers]
  /// call).** Without the error hooks attached there is nothing to notify
  /// about, so this flag alone has no effect — it is deliberately not made to
  /// enable capture on its own, since installing global error hooks is the
  /// host's decision.
  ///
  /// Alerts are throttled independently of [showNetworkNotification], and use
  /// their own notification id and channel, so a crash alert never replaces
  /// the network summary.
  final bool showCrashNotification;

  /// Navigator key used to route to the dashboard.
  ///
  /// This is **required**: [openDashboard] resolves its [BuildContext] from
  /// this key, so the dashboard cannot be opened without it — by a magical
  /// tap, by the floating button, or by a notification tap.
  ///
  /// The same key must also be passed to your [MaterialApp] (or [WidgetsApp]),
  /// otherwise it never gets a mounted context:
  ///
  /// ```dart
  /// final navigatorKey = GlobalKey<NavigatorState>();
  /// final inspector = FlutterInspector(navigatorKey: navigatorKey);
  ///
  /// MaterialApp(navigatorKey: navigatorKey, /* ... */);
  /// ```
  final GlobalKey<NavigatorState> navigatorKey;

  /// Whether to capture uncaught errors from the three standard Flutter hooks
  /// ([FlutterError.onError], [PlatformDispatcher.instance.onError],
  /// [ErrorWidget.builder]) and turn them into [LogLevel.error] log entries.
  ///
  /// Defaults to `false` so the package never touches host error handlers
  /// unless the host opts in. When `true`, all hooks chain/wrap the existing
  /// host handler — the error is always forwarded downstream, never swallowed.
  ///
  /// Notes:
  /// - The hooks capture whatever handler is installed at construction time.
  ///   If the host installs its own [FlutterError.onError] /
  ///   [PlatformDispatcher.instance.onError] *after* constructing the inspector,
  ///   that later handler replaces the inspector's wrapper and capture silently
  ///   stops (the host always wins — nothing breaks). Construct the inspector
  ///   after installing any custom handlers.
  /// - Enable this on a single, app-wide inspector. The dedup guard is
  ///   per-instance, so creating multiple capture-enabled inspectors layers the
  ///   hooks and records the same error once per instance (host errors still
  ///   forward correctly — just duplicated logs).
  /// - The error hooks are not torn down: once attached they remain for the
  ///   process lifetime ([detach] does not restore them). The `_old*` handlers
  ///   are kept solely to chain to, not to restore.
  final bool captureUncaughtErrors;

  /// Whether to record app lifecycle transitions (`resumed` / `inactive` /
  /// `paused` / `detached`, plus `hidden` on Flutter 3.13+) as [LogLevel.info]
  /// log entries, so a crash or a stalled request can be read against whether
  /// the app was in the foreground at that moment.
  ///
  /// Each entry names the current top-most page so repeated home/back switches
  /// stay distinguishable without cross-referencing the Navigator tab, e.g.
  /// `App lifecycle: resumed · HomePage (/home)`. The page is a best-effort
  /// replay of the navigation history; when it cannot be resolved the suffix is
  /// simply omitted.
  ///
  /// Defaults to `false` so the package registers no observer unless the host
  /// opts in.
  ///
  /// Notes:
  /// - When `true`, the inspector registers a [WidgetsBindingObserver] at
  ///   construction time, so the binding must already exist — construct the
  ///   inspector after `WidgetsFlutterBinding.ensureInitialized()` / `runApp`.
  ///   (Any real app satisfies this; it is the same precondition the host
  ///   already meets before calling `runApp`.)
  /// - Enable this on a single, app-wide inspector. Each enabled instance keeps
  ///   its own observer and its own buffer, so multiple instances each record
  ///   their own copy (correct per instance, just duplicated across them).
  /// - Unlike the error hooks, this observer *is* torn down: [detach] removes
  ///   it from [WidgetsBinding.instance]. Removing one observer from the
  ///   binding's list cannot affect the host's own observers.
  /// - This flag also covers **memory pressure**: the same observer records an
  ///   OS memory-pressure warning as a [LogLevel.warning] entry, the only
  ///   OOM/LMK precursor Dart can see. It shares this flag rather than getting
  ///   its own because both are callbacks on one observer with one attach/
  ///   detach lifecycle. Android delivers it via `onTrimMemory`, iOS via
  ///   `didReceiveMemoryWarning`; Web effectively never fires it.
  final bool captureLifecycleEvents;

  /// Whether to mask sensitive headers (e.g. `Authorization`, `Cookie`,
  /// `Set-Cookie`, `X-Api-Key`) in all share/export paths (cURL, plain text).
  ///
  /// Dio `FormData` field values and file names under sensitive-looking keys
  /// (e.g. `password`, `token`) are masked at capture time instead, because a
  /// multipart body is only ever stored as a summary string. The same goes for
  /// a `multipart/*` request body seen by [captureHttpClient]: it is recorded
  /// as `[multipart/form-data, N B]` rather than its raw bytes.
  /// Set this flag to `false` to see the raw values instead.
  ///
  /// Defaults to `true` so secrets never leak to the clipboard, a share sheet,
  /// or a screenshot unless the host explicitly opts out.
  final bool redactSensitiveData;

  /// Supplies device and app metadata for the diagnostic report header.
  ///
  /// Defaults to `null`, in which case the report reads `App version` /
  /// `Device` / `OS` itself through `package_info_plus` / `device_info_plus`
  /// (web reads nothing and prints `N/A` for all three; Windows and Linux
  /// print `N/A` for `Device`), and a read that fails prints `N/A`. A source
  /// passed here replaces that reader as a whole; see [DiagnosticInfoSource].
  final DiagnosticInfoSource? diagnosticInfoSource;

  /// The duration threshold for considering a network request as "slow".
  /// Slow requests receive visual indicators in the dashboard.
  /// Defaults to 2 seconds.
  final Duration slowRequestThreshold;

  /// Caps the same-route events carried by an agent prompt. See the
  /// constructor for why this is a fuse rather than a routine limit.
  final int maxTraceBackEntries;

  /// Whether to record discrete frozen-frame performance warnings
  /// ([LogLevel.warning]) when a frame's rendering duration exceeds
  /// [frozenFrameThreshold] (default 700ms).
  ///
  /// Aligned with Android Vitals frozen frame definitions, enabling causality
  /// correlation against preceding network, database, and navigation events on
  /// the merged timeline.
  ///
  /// Defaults to `false`.
  ///
  /// Notes:
  /// - When `true`, the inspector registers a timings callback with
  ///   [SchedulerBinding.instance] at construction time, so the binding must
  ///   already exist — construct the inspector after
  ///   `WidgetsFlutterBinding.ensureInitialized()` / `runApp`.
  /// - [detach] removes the callback from [SchedulerBinding.instance] and
  ///   flushes any pending frozen-frame streak.
  final bool capturePerformance;

  /// Duration threshold to classify a frame as frozen. Defaults to 700ms.
  ///
  /// Must be greater than [Duration.zero].
  final Duration frozenFrameThreshold;

  /// Whether to record traffic sent through `dart:io` `HttpClient` —
  /// `Image.network`, `package:http`'s `IOClient`, third-party SDKs, and Dio
  /// instances without [FlutterInspectorDioInterceptor] — as
  /// [NetworkOrigin.httpClient] entries. Image responses keep their bytes
  /// (up to 5 MB each, 50 MB in total) for a preview in the detail view.
  ///
  /// Defaults to `false`. Does nothing on web. Native clients
  /// (`cupertino_http`, `cronet_http`, `native_dio_adapter`) are not captured.
  ///
  /// Notes:
  /// - Installed at construction by chaining onto the global `HttpOverrides`
  ///   slot, so the host's own overrides (SSL pinning, proxies) keep working.
  ///   It is never uninstalled: [detach] does not touch it, and the inspector
  ///   never restores `HttpOverrides.global` or sets it to `null`.
  /// - Construct the inspector at the top of `main()`, before any client is
  ///   created or any Dio instance sends its first request. Clients created
  ///   earlier — lazy statics such as `Image.network`'s shared client, a
  ///   `http.Client()` in a DI container, a Dio adapter's cached client — are
  ///   never captured.
  /// - If the host sets `HttpOverrides.global` *after* constructing the
  ///   inspector, that override replaces this layer and capture silently
  ///   stops (the host always wins — nothing breaks). Traffic inside
  ///   `HttpOverrides.runZoned` and in other isolates is not captured.
  /// - Enable this on a single, app-wide inspector: only the first enabled
  ///   inspector in an isolate installs the layer.
  /// - A Dio request is recorded once — by [FlutterInspectorDioInterceptor],
  ///   not again here — only when the interceptor was given `sourceDio` and
  ///   that Dio is the one actually sending the request. The interceptor
  ///   then adds a marker header that this layer removes before the headers
  ///   are sent. Without `sourceDio` no marker is added and the request is
  ///   recorded twice.
  /// - Keep the interceptor *last* in `dio.interceptors`: an interceptor
  ///   after it that signs all headers would sign the marker.
  /// - The marker reaches the server when a request bypasses this layer even
  ///   though `sourceDio` says it would not: a `dio.clone(httpClientAdapter:)`
  ///   that keeps the interceptor, a wrong `sourceDio`, an
  ///   `IOHttpClientAdapter(createHttpClient:)` returning a client created
  ///   before the inspector, or an adapter subclass overriding `fetch`.
  /// - Once the `HttpClient` layer sends a request's headers, it strips the
  ///   marker from `requestOptions.headers`, so later response or error
  ///   interceptors do not see it (token-refresh resends through another Dio
  ///   are captured normally). Only a request that fails before connecting
  ///   still carries the marker into `onError`: resending that failure through
  ///   a *different* Dio can leak the marker on a non-IO adapter or be silently
  ///   skipped here.
  /// - A Dio request that fails before connecting (DNS, refused connection,
  ///   TLS handshake) is recorded twice.
  /// - Takes effect in every build mode, release included. Gate it with a
  ///   flavor flag or `bool.fromEnvironment`; `!kReleaseMode` is also true
  ///   under `flutter test`, so the layer would be installed in your tests.
  final bool captureHttpClient;

  late final UncaughtErrorHandler _uncaughtErrorHandler;
  late final LifecycleHandler _lifecycleHandler;
  late final PerformanceHandler _performanceHandler;
  late final InspectorRegistry _registry;

  /// The performance timing handler.
  @visibleForTesting
  PerformanceHandler get performanceHandler => _performanceHandler;
  late final FlutterInspectorNavigatorObserver _navigatorObserver;
  late final OperationLogSource _operationLogSource;
  final List<DatabaseBrowserSource> _customDatabaseSources = [];
  final List<KeyValueBrowserSource> _keyValueSources = [];
  late final InspectorOverlayManager _overlayManager;
  WeakReference<Route<void>>? _activeDashboardRoute;
  final Set<TimestampedEntry> _bookmarkedEntries = <TimestampedEntry>{};

  /// Unmodifiable view of currently bookmarked entries.
  Set<TimestampedEntry> get bookmarkedEntries =>
      Set.unmodifiable(_bookmarkedEntries);

  /// Checks if an entry is bookmarked.
  bool isBookmarked(TimestampedEntry entry) =>
      _bookmarkedEntries.contains(entry);

  /// Toggles bookmark state for an entry.
  void toggleBookmark(TimestampedEntry entry) {
    if (_bookmarkedEntries.contains(entry)) {
      _bookmarkedEntries.remove(entry);
    } else {
      // Preview bytes are budgeted in NetworkInspector; a bookmark must not
      // keep them alive past it. Equality ignores them, so lookups still match.
      _bookmarkedEntries.add(
        entry is NetworkEntry
            ? entry.copyWith(clearResponseImageBytes: true)
            : entry,
      );
    }
  }

  /// Clears all bookmarks.
  void clearBookmarks() => _bookmarkedEntries.clear();

  /// The observer to be added to MaterialApp's navigatorObservers.
  FlutterInspectorNavigatorObserver get navigatorObserver => _navigatorObserver;

  /// Exposed for internal testing.
  @visibleForTesting
  InspectorRegistry get registry => _registry;

  /// Retrieves the current console logs.
  List<LogEntry> get logEntries => _registry.log.entries;

  /// The log inspector, for level-filtered reads.
  ///
  /// [logEntries] covers the common case; the diagnostic report needs
  /// [LogInspector.entriesAtLevel] as well, and [registry] is test-only.
  LogInspector get logInspector => _registry.log;

  /// Retrieves the current network logs.
  List<NetworkEntry> get networkEntries => _registry.network.entries;

  /// The navigator inspector used by [navigatorObserver] to buffer events.
  NavigatorInspector get navigatorInspector => _registry.navigator;

  /// Retrieves the current navigator history.
  List<NavigatorEntry> get navigatorEntries => _registry.navigator.entries;

  /// Retrieves the current database logs.
  List<DatabaseEntry> get databaseEntries => _registry.database.entries;

  /// Retrieves the registered database browser sources.
  List<DatabaseBrowserSource> get databaseSources =>
      List.unmodifiable([_operationLogSource, ..._customDatabaseSources]);

  /// Retrieves the registered key-value browser sources.
  ///
  /// Empty unless the host app registers one — the package ships no built-in
  /// key-value source, so there is no default entry here.
  List<KeyValueBrowserSource> get keyValueSources =>
      List.unmodifiable(_keyValueSources);

  /// Creates a new FlutterInspector instance.
  ///
  /// This should typically be instantiated once at app startup and retained
  /// globally. It maintains its own internal buffers and state.
  ///
  /// [slowRequestThreshold] marks completed requests as slow when their
  /// duration is greater than or equal to this value. Defaults to 2 seconds.
  ///
  /// [maxTraceBackEntries] caps how many same-route events an agent prompt
  /// carries. It is a fuse for long-lived pages, not a routine limit: the walk
  /// normally stops at the route's entry point well before this. Defaults
  /// to 50.
  FlutterInspector({
    this.customTab,
    this.customTabTitle = 'Custom',
    this.magicalTapCount = 5,
    this.showNetworkNotification = false,
    this.showCrashNotification = false,
    required this.navigatorKey,
    this.captureUncaughtErrors = false,
    this.captureLifecycleEvents = false,
    this.capturePerformance = false,
    this.frozenFrameThreshold = const Duration(milliseconds: 700),
    this.captureHttpClient = false,
    this.redactSensitiveData = true,
    this.diagnosticInfoSource,
    this.slowRequestThreshold = const Duration(seconds: 2),
    this.maxTraceBackEntries = 50,
    int bufferSize = 500,
    NetworkNotifier? notifier,
    NetworkNotifier? crashNotifier,
    List<DatabaseBrowserSource>? databaseSources,
    List<KeyValueBrowserSource>? keyValueSources,
  }) {
    if (frozenFrameThreshold <= Duration.zero) {
      throw ArgumentError.value(
        frozenFrameThreshold,
        'frozenFrameThreshold',
        'must be greater than zero',
      );
    }
    if (slowRequestThreshold.isNegative) {
      throw ArgumentError.value(
        slowRequestThreshold,
        'slowRequestThreshold',
        'must not be negative',
      );
    }
    if (maxTraceBackEntries <= 0) {
      throw ArgumentError.value(
        maxTraceBackEntries,
        'maxTraceBackEntries',
        'must be greater than zero',
      );
    }
    _overlayManager = InspectorOverlayManager(onFabTap: (_) => openDashboard());
    _registry = InspectorRegistry(bufferSize: bufferSize);
    // Notifications hang off the error handler's own callback rather than
    // log(): only uncaught errors should alert, not a host's manual
    // log(level: error) call.
    _uncaughtErrorHandler = UncaughtErrorHandler(
      onLog: (message, {required level, stackTrace, data}) {
        log(message, level: level, stackTrace: stackTrace, data: data);
        if (showCrashNotification) _notifyCrash(message, data);
      },
    );
    if (captureUncaughtErrors) setupErrorHandlers();
    _lifecycleHandler = LifecycleHandler(
      onLog: log,
      topPageLabel: _currentTopPageLabel,
    );
    if (captureLifecycleEvents) _lifecycleHandler.attach();
    _performanceHandler = PerformanceHandler(
      onLog:
          (
            message, {
            required level,
            stackTrace,
            data,
            timestamp,
            activeRoute,
          }) {
            _registry.log.add(
              LogEntry(
                message: message,
                level: level,
                stackTrace: stackTrace,
                data: data,
                activeRoute: activeRoute,
                timestamp: timestamp,
              ),
            );
          },
      topPageLabel: _currentTopPageLabel,
      threshold: frozenFrameThreshold,
    );
    if (capturePerformance) _performanceHandler.attach();
    _navigatorObserver = FlutterInspectorNavigatorObserver(this);
    _operationLogSource = OperationLogSource(_registry.database);
    if (keyValueSources != null) {
      _keyValueSources.addAll(keyValueSources);
    }
    if (databaseSources != null) {
      _customDatabaseSources.addAll(databaseSources);
    }

    if (showNetworkNotification) {
      _initNetworkNotifier(notifier: notifier);
    }
    if (showCrashNotification) {
      _initCrashNotifier(notifier: crashNotifier);
    }
    // Last: `this` escapes to the layer, so every field must be assigned first.
    if (captureHttpClient) installHttpClientCapture(this);
  }

  /// Crash notifier. Assigned synchronously (before `init()` is awaited) so
  /// this field is never null once the constructor returns.
  ///
  /// **This does not make startup crashes notify.** The notifier stays
  /// unavailable until `init()` resolves, so [NetworkNotifier.showCrash]
  /// no-ops during that window either way — the assignment order only moves
  /// where the call stops, not whether a notification appears. Fixing the
  /// window for real needs queue-and-flush; it is a documented known
  /// limitation instead. See `docs/features/2026-09-06-crash-notification.md`
  /// §6.5.
  NetworkNotifier? _crashNotifier;

  /// The crash notifier, exposed so tests can assert it is assigned
  /// synchronously (before [NetworkNotifier.init] is awaited).
  @visibleForTesting
  NetworkNotifier? get crashNotifierForTesting => _crashNotifier;

  Future<void> _initCrashNotifier({NetworkNotifier? notifier}) async {
    final crash =
        notifier ??
        // Tapping a crash alert opens the Console tab — that is where the
        // error and its stack trace landed.
        NetworkNotifier.crash(onTap: () => openDashboard(initialIndex: 0));
    _crashNotifier = crash;
    await crash.init();
  }

  void _notifyCrash(String message, Map<String, dynamic>? data) {
    _crashNotifier?.showCrash(
      exceptionType: data?['exceptionType']?.toString() ?? 'Error',
      message: message,
    );
  }

  Future<void> _initNetworkNotifier({NetworkNotifier? notifier}) async {
    final networkNotifier =
        notifier ??
        // Tapping the network summary opens the Network tab.
        NetworkNotifier.network(onTap: () => openDashboard(initialIndex: 1));
    await networkNotifier.init();
    // Wire onAdd only after init() resolves. init() never rejects (it catches
    // and swallows platform errors internally), so this callback always runs.
    // Requests that arrive before init completes are not forwarded to the
    // notifier — which is correct, since _available isn't true until init
    // succeeds, so showOrUpdate would no-op on them anyway. This just avoids
    // holding a callback that fires into an uninitialised notifier.
    _registry.network.onAdd = (entry, total) {
      networkNotifier.showOrUpdate(entry, total);
    };
    final entries = _registry.network.entries;

    if (entries.isNotEmpty) {
      networkNotifier.showOrUpdate(entries.first, entries.length);
    }
  }

  /// Registers a database browser source.
  void registerDatabaseSource(DatabaseBrowserSource source) {
    _customDatabaseSources.add(source);
  }

  /// Registers a key-value browser source.
  void registerKeyValueSource(KeyValueBrowserSource source) {
    _keyValueSources.add(source);
  }

  /// Mounts the FAB overlay onto the screen.
  void attach({required BuildContext context, bool visible = true}) {
    _overlayManager.attach(context: context, visible: visible);
  }

  /// Removes the FAB overlay, the lifecycle observer when
  /// [captureLifecycleEvents] is enabled, and the performance callback when
  /// [capturePerformance] is enabled.
  void detach() {
    _overlayManager.detach();
    _lifecycleHandler.detach();
    _performanceHandler.detach();
  }

  /// Marks that a self-induced reassemble (e.g. toggling debug layout boundaries)
  /// was triggered by the inspector. The subsequent frame timing will be ignored
  /// to prevent self-observing jank from polluting the timeline.
  void markSelfInducedReassemble() {
    _performanceHandler.markSelfInducedReassemble();
  }

  /// Records a log message.
  void log(
    String message, {
    LogLevel level = LogLevel.info,
    String? stackTrace,
    Map<String, dynamic>? data,
    DateTime? timestamp,
  }) {
    _registry.log.add(
      LogEntry(
        message: message,
        level: level,
        stackTrace: stackTrace,
        data: data,
        activeRoute: _currentTopPageLabel(),
        timestamp: timestamp,
      ),
    );
  }

  /// Attaches the three standard Flutter error hooks, chaining/wrapping any
  /// existing host handler so errors are always forwarded downstream.
  ///
  /// Idempotent: the dedup flag ensures hooks are attached at most once, so an
  /// error never produces two log entries even when [captureUncaughtErrors] and
  /// a manual [setupErrorHandlers] call are combined.
  @visibleForTesting
  void setupErrorHandlers() {
    _uncaughtErrorHandler.attach();
  }

  /// Records a network request or response, returning the stored entry.
  ///
  /// Pass the entry returned for the pending request as [replaces] when
  /// logging its completed counterpart, so the pending entry is updated in
  /// place instead of producing a duplicate list item.
  ///
  /// The route anchor is stamped here rather than at each interceptor hook, so
  /// the three hooks (`onRequest`/`onResponse`/`onError`) cannot drift apart.
  /// A completing entry inherits the anchor its pending counterpart captured:
  /// the anchor answers "who issued this call", and the user may have
  /// navigated away while it was in flight. An [entry] that already carries an
  /// `activeRoute` keeps it, so callers outside Dio stay in control.
  NetworkEntry logNetwork(NetworkEntry entry, {NetworkEntry? replaces}) {
    if (entry.activeRoute != null) {
      return _registry.network.add(entry, replaces: replaces);
    }
    // A completing entry takes its pending counterpart's anchor verbatim —
    // null included. Falling back to the current route here would stamp a
    // request that started before the first route with whatever page happened
    // to be open when it finished, which is precisely the misattribution the
    // send-time capture exists to avoid.
    final anchored = entry.copyWith(
      activeRoute: replaces != null
          ? replaces.activeRoute
          : _currentTopPageLabel(),
    );
    return _registry.network.add(anchored, replaces: replaces);
  }

  /// Records a database operation.
  void database(
    DatabaseOperation operation,
    String tableName, {
    Map<String, dynamic>? data,
    int? affectedRows,
  }) {
    _registry.database.add(
      DatabaseEntry(
        operation: operation,
        tableName: tableName,
        data: data,
        affectedRows: affectedRows,
        activeRoute: _currentTopPageLabel(),
      ),
    );
  }

  /// Cross-layer merged timeline: reads the four buffers filtered by [sources],
  /// merged and sorted by timestamp descending (newest first). Defaults to all
  /// sources. Thin forward to [InspectorRegistry.mergedTimeline].
  List<TimestampedEntry> mergedTimeline({
    Set<TimelineSource> sources = const {
      TimelineSource.log,
      TimelineSource.network,
      TimelineSource.nav,
      TimelineSource.db,
    },
  }) => _registry.mergedTimeline(sources: sources);

  /// Best-effort label for the current top-most page, for the lifecycle log
  /// suffix. Replays [navigatorEntries] and formats the top route as
  /// `displayName (routeName)`, dropping the `(routeName)` part when the route
  /// has no name. Returns `null` when the stack cannot be resolved (empty
  /// history), so the caller omits the suffix rather than inventing one.
  String? _currentTopPageLabel() {
    final stack = NavigatorStackResolver().resolve(navigatorEntries);
    if (stack.isEmpty) return null;
    return stack.first.routeLabel;
  }

  /// Whether the dashboard modal route is currently active on a navigator.
  ///
  /// Single internal source of truth shared between re-entry guarding and
  /// future performance sampling (§P47).
  bool get _isDashboardOpen => _activeDashboardRoute?.target?.isActive == true;

  /// Opens the full-screen dashboard modal.
  ///
  /// [initialIndex] selects the starting tab: Console (0), Network (1),
  /// Navigator (2), Database (3). Optional tabs are appended after these, so
  /// the indices above never shift: Storage (when [keyValueSources] is not
  /// empty), then a custom tab (when one is provided).
  void openDashboard({int initialIndex = 0}) {
    if (_isDashboardOpen) return;
    // navigatorKey is required, but its context is only mounted once the app
    // has built its Navigator — a call before first frame is still a no-op.
    final context = navigatorKey.currentContext;
    if (context == null) return;
    final navigator = Navigator.of(context, rootNavigator: true);
    final route = DashboardModal.createRoute(this, initialIndex: initialIndex);
    _activeDashboardRoute = WeakReference(route);
    navigator.push<void>(route);
  }

  /// Clears all console logs.
  void clearLogs() {
    _performanceHandler.reset();
    _registry.log.clear();
    clearBookmarks();
  }

  /// Clears all network logs.
  void clearNetwork() {
    _registry.network.clear();
    clearBookmarks();
  }

  /// Clears all navigator history.
  void clearNavigator() {
    _registry.navigator.clear();
    clearBookmarks();
  }

  /// Clears all database logs.
  void clearDatabase() {
    _registry.database.clear();
    clearBookmarks();
  }
}
