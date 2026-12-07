import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ipo_radar_monitor/main.dart';
import 'package:ipo_radar_monitor/models/models.dart';
import 'package:ipo_radar_monitor/screens/dashboard_screen.dart';
import 'package:ipo_radar_monitor/services/services.dart';
import 'package:ipo_radar_monitor/state/ipo_monitor_controller.dart';
import 'package:ipo_radar_monitor/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeApkDownloader implements ApkDownloader {
  final List<String> requestedUrls = <String>[];
  final ApkDownloadResult resultToReturn;

  _FakeApkDownloader({required this.resultToReturn});

  @override
  Future<ApkDownloadResult> downloadLatestApk(String url) async {
    requestedUrls.add(url);
    return resultToReturn;
  }
}

String _extractText(Widget widget) {
  if (widget is Text) {
    return widget.data ?? widget.textSpan?.toPlainText() ?? '';
  }
  if (widget is ConstrainedBox && widget.child != null) {
    return _extractText(widget.child!);
  }
  if (widget is Padding && widget.child != null) {
    return _extractText(widget.child!);
  }
  if (widget is Center && widget.child != null) {
    return _extractText(widget.child!);
  }
  if (widget is SizedBox && widget.child != null) {
    return _extractText(widget.child!);
  }
  return '';
}

List<String> _extractFirstColumnValues(WidgetTester tester, Key tableKey) {
  final table = tester.widget<DataTable>(find.byKey(tableKey));
  return table.rows
      .map((row) => _extractText(row.cells.first.child))
      .toList();
}

List<String> _extractColumnHeaders(WidgetTester tester, Key tableKey) {
  final table = tester.widget<DataTable>(find.byKey(tableKey));
  return table.columns.map((col) => _extractText(col.label)).toList();
}

void main() {
  Future<void> setSurface(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  Future<({IpoMonitorController controller, PreferencesService prefs})>
      createController({
    Map<String, Object> initialPrefs = const <String, Object>{},
    http.Client? httpClient,
    ApkDownloader? apkDownloader,
    DateTime Function()? clock,
    bool initialize = true,
  }) async {
    SharedPreferences.setMockInitialValues(initialPrefs);
    final prefs = await PreferencesService.create();
    final service = IpoRadarService(
      client: httpClient,
      clock: clock,
    );
    final controller = IpoMonitorController(
      service: service,
      preferences: prefs,
      apkDownloader: apkDownloader,
      clock: clock,
    );
    if (initialize) {
      await controller.initialize();
    }
    return (controller: controller, prefs: prefs);
  }

  group('DashboardScreen & IpoRadarApp E2E', () {
    testWidgets(
      '1440x900 desktop launch in Demo mode renders strict default sort order, exact 6 columns, pinned top chrome, and zero overflow',
      (tester) async {
        await setSurface(tester, const Size(1440, 900));
        final bundle = await createController(
          clock: () => DateTime.utc(2026, 12, 7, 15, 30, 0),
        );
        final controller = bundle.controller;

        try {
          await tester.pumpWidget(IpoRadarApp(controller: controller));
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);

          // Header & source badge
          expect(find.text('IPO Radar Monitor'), findsOneWidget);
          expect(find.byKey(const Key('source_mode_badge')), findsOneWidget);
          expect(find.text('Demo / Seed'), findsOneWidget);
          expect(find.byKey(const Key('header_download_apk_btn')), findsOneWidget);
          expect(find.byKey(const Key('layout_split_toggle_btn')), findsOneWidget);
          expect(find.byKey(const Key('theme_toggle_btn')), findsOneWidget);
          expect(find.byKey(const Key('settings_open_btn')), findsOneWidget);

          // Exact 6 column headers
          expect(
            _extractColumnHeaders(tester, const Key('recent_ipo_table')),
            equals(<String>[
              'Company (Ticker)',
              'IPO Date',
              'Recent Price / Return',
              'Current Best Product',
              'IPO Price',
              'Sector',
            ]),
          );

          // Strict default sort order:
          // newest IPO Date first, same-date tie broken by higher returnPercent first!
          final orderedCompanies = _extractFirstColumnValues(
            tester,
            const Key('recent_ipo_table'),
          );
          expect(
            orderedCompanies,
            equals(<String>[
              'Anthropic (ANT)', // 2026-11-18, +65.3%
              'Cerebras Systems (CBRS)', // 2026-11-18, +40.0%
              'Shield AI (SHLD)', // 2026-11-05, +42.5%
              'Windward Bio (WWB)', // 2026-10-22, +43.0%
              'Lycia Therapeutics (LYCA)', // 2026-10-22, -16.0%
              'Armis (ARMS)', // 2026-10-14, +31.0%
              'City Therapeutics (CTY)', // 2026-10-02, -13.0%
              'Amaero (AMRO)', // 2026-09-17, +46.0%
              'Iambic (IAM)', // 2026-09-03, +38.0%
              'Vanta (VNTA)', // 2026-08-20, -8.0%
            ]),
          );

          // Verify key required companies are visible
          expect(find.text('Anthropic (ANT)'), findsOneWidget);
          expect(find.text('Windward Bio (WWB)'), findsOneWidget);
          expect(find.text('Lycia Therapeutics (LYCA)'), findsOneWidget);
          expect(find.text('City Therapeutics (CTY)'), findsOneWidget);
          expect(find.text('Amaero (AMRO)'), findsOneWidget);
          expect(find.text('Iambic (IAM)'), findsOneWidget);

          // Verify pinned top chrome stays within viewport bounds before & after vertical scrolling
          final refreshRectBefore = tester.getRect(find.byType(RefreshControlBar));
          final searchRectBefore = tester.getRect(find.byType(SearchFilterBar));
          final apkBtnRectBefore =
              tester.getRect(find.byKey(const Key('header_download_apk_btn')));
          final firstRowTopBefore =
              tester.getRect(find.text('Anthropic (ANT)')).top;
          expect(apkBtnRectBefore.top, greaterThanOrEqualTo(0));
          expect(apkBtnRectBefore.bottom, lessThanOrEqualTo(900));
          expect(refreshRectBefore.top, greaterThanOrEqualTo(0));
          expect(searchRectBefore.bottom, lessThanOrEqualTo(900));

          await tester.drag(
            find.byType(RecentIpoView),
            const Offset(0, -250),
          );
          await tester.pumpAndSettle();

          final refreshRectAfter = tester.getRect(find.byType(RefreshControlBar));
          final searchRectAfter = tester.getRect(find.byType(SearchFilterBar));
          final firstRowTopAfter =
              tester.getRect(find.text('Anthropic (ANT)')).top;
          expect(firstRowTopAfter, lessThan(firstRowTopBefore));
          expect(refreshRectAfter, equals(refreshRectBefore));
          expect(searchRectAfter, equals(searchRectBefore));
        } finally {
          controller.dispose();
        }
      },
    );

    testWidgets(
      'switching to Upcoming Watchlist tab renders OpenAI, Databricks, Anduril, Canva, Lambda with Pre-IPO badges in exact 5-column order',
      (tester) async {
        await setSurface(tester, const Size(1440, 900));
        final bundle = await createController();
        final controller = bundle.controller;

        try {
          await tester.pumpWidget(IpoRadarApp(controller: controller));
          await tester.pumpAndSettle();

          expect(find.byKey(const Key('tab_recent')), findsOneWidget);
          expect(find.byKey(const Key('tab_upcoming')), findsOneWidget);
          expect(find.text('Recently Listed (10)'), findsOneWidget);
          expect(find.text('Upcoming Watchlist (8)'), findsOneWidget);

          await tester.tap(find.byKey(const Key('tab_upcoming')));
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(
            _extractColumnHeaders(tester, const Key('upcoming_ipo_table')),
            equals(<String>[
              'Company',
              'Expected Window',
              'Recent Price / Return',
              'Current Best Product',
              'Sector',
            ]),
          );

          final upcomingCompanies = _extractFirstColumnValues(
            tester,
            const Key('upcoming_ipo_table'),
          );
          expect(
            upcomingCompanies,
            containsAllInOrder(<String>[
              'OpenAI',
              'Databricks',
              'Anduril',
              'Canva',
              'Lambda',
            ]),
          );

          expect(find.byKey(const Key('pre_ipo_badge_OpenAI')), findsOneWidget);
          expect(find.byKey(const Key('pre_ipo_badge_Databricks')), findsOneWidget);
          expect(find.byKey(const Key('pre_ipo_badge_Anduril')), findsOneWidget);
          expect(find.byKey(const Key('pre_ipo_badge_Canva')), findsOneWidget);
          expect(find.byKey(const Key('pre_ipo_badge_Lambda')), findsOneWidget);
        } finally {
          controller.dispose();
        }
      },
    );

    testWidgets(
      'clicking Download APK button triggers injected ApkDownloader (startedDownload: true) and shows feedback SnackBar',
      (tester) async {
        await setSurface(tester, const Size(1440, 900));
        final fakeDownloader = _FakeApkDownloader(
          resultToReturn: const ApkDownloadResult(
            startedDownload: true,
            resolvedUrl: 'https://downloads.example.com/ipo-radar-monitor-latest.apk',
            message: 'Downloading latest Android APK...',
          ),
        );
        final bundle = await createController(
          initialPrefs: <String, Object>{
            PreferencesService.keyApkDownloadUrl:
                'https://downloads.example.com/ipo-radar-monitor-latest.apk',
          },
          apkDownloader: fakeDownloader,
        );
        final controller = bundle.controller;

        try {
          await tester.pumpWidget(IpoRadarApp(controller: controller));
          await tester.pumpAndSettle();

          await tester.tap(find.byKey(const Key('header_download_apk_btn')));
          await tester.pumpAndSettle();

          expect(
            fakeDownloader.requestedUrls,
            equals(<String>[
              'https://downloads.example.com/ipo-radar-monitor-latest.apk',
            ]),
          );
          expect(find.byType(SnackBar), findsOneWidget);
          expect(
            find.text('Downloading latest Android APK...'),
            findsOneWidget,
          );
        } finally {
          controller.dispose();
        }
      },
    );

    testWidgets(
      'clicking Download APK when startedDownload is false copies resolvedUrl to clipboard and shows SnackBar with URL',
      (tester) async {
        await setSurface(tester, const Size(1440, 900));
        String? copiedText;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            final args = call.arguments as Map<dynamic, dynamic>;
            copiedText = args['text'] as String?;
          }
          return null;
        });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        final fakeDownloader = _FakeApkDownloader(
          resultToReturn: const ApkDownloadResult(
            startedDownload: false,
            resolvedUrl: 'downloads/ipo-radar-monitor-latest.apk',
            message:
                'Open downloads/ipo-radar-monitor-latest.apk in your browser to download the latest Android APK.',
          ),
        );
        final bundle = await createController(apkDownloader: fakeDownloader);
        final controller = bundle.controller;

        try {
          await tester.pumpWidget(IpoRadarApp(controller: controller));
          await tester.pumpAndSettle();

          await tester.tap(find.byKey(const Key('header_download_apk_btn')));
          await tester.pumpAndSettle();

          expect(copiedText, equals('downloads/ipo-radar-monitor-latest.apk'));
          expect(find.byType(SnackBar), findsOneWidget);
          expect(
            find.textContaining('downloads/ipo-radar-monitor-latest.apk'),
            findsOneWidget,
          );
        } finally {
          controller.dispose();
        }
      },
    );

    testWidgets(
      'clicking Split View toggle on 1440x900 displays BOTH RecentIpoView and UpcomingIpoView simultaneously with zero overflow',
      (tester) async {
        await setSurface(tester, const Size(1440, 900));
        final bundle = await createController();
        final controller = bundle.controller;

        try {
          await tester.pumpWidget(IpoRadarApp(controller: controller));
          await tester.pumpAndSettle();

          expect(find.byKey(const Key('split_dashboard_view')), findsNothing);
          expect(find.byType(RecentIpoView), findsOneWidget);
          expect(find.byType(UpcomingIpoView), findsNothing);

          await tester.tap(find.byKey(const Key('layout_split_toggle_btn')));
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byKey(const Key('split_dashboard_view')), findsOneWidget);
          expect(find.byType(RecentIpoView), findsOneWidget);
          expect(find.byType(UpcomingIpoView), findsOneWidget);
          expect(find.byKey(const Key('recent_ipo_table')), findsOneWidget);
          expect(find.byKey(const Key('upcoming_ipo_table')), findsOneWidget);
          expect(find.text('Anthropic (ANT)'), findsOneWidget);
          expect(find.text('OpenAI'), findsOneWidget);

          // Toggle back to Tabbed View
          await tester.tap(find.byKey(const Key('layout_split_toggle_btn')));
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('split_dashboard_view')), findsNothing);
          expect(find.byKey(const Key('tab_recent')), findsOneWidget);
        } finally {
          controller.dispose();
        }
      },
    );

    testWidgets(
      'mobile 390x844 viewport renders with zero overflow and switches cleanly between table and stacked Card View',
      (tester) async {
        await setSurface(tester, const Size(390, 844));
        final bundle = await createController();
        final controller = bundle.controller;

        try {
          await tester.pumpWidget(IpoRadarApp(controller: controller));
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);

          // Split toggle hidden on narrow mobile; header controls stay inside 390px bounds
          expect(find.byKey(const Key('layout_split_toggle_btn')), findsNothing);
          final settingsRect =
              tester.getRect(find.byKey(const Key('settings_open_btn')));
          expect(settingsRect.right, lessThanOrEqualTo(390));
          expect(settingsRect.top, greaterThanOrEqualTo(0));

          // Recent tab: toggle table -> cards -> table
          expect(find.byKey(const Key('recent_ipo_table')), findsOneWidget);
          expect(find.byKey(const Key('recent_ipo_cards')), findsNothing);

          await tester.tap(find.byKey(const Key('recent_view_toggle')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byKey(const Key('recent_ipo_cards')), findsOneWidget);
          expect(find.byKey(const Key('recent_ipo_table')), findsNothing);
          expect(find.text('Anthropic (ANT)'), findsOneWidget);

          await tester.tap(find.byKey(const Key('recent_view_toggle')));
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('recent_ipo_table')), findsOneWidget);

          // Upcoming tab: toggle table -> cards
          await tester.tap(find.byKey(const Key('tab_upcoming')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byKey(const Key('upcoming_ipo_table')), findsOneWidget);

          await tester.tap(find.byKey(const Key('upcoming_view_toggle')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byKey(const Key('upcoming_ipo_cards')), findsOneWidget);
          expect(find.text('OpenAI'), findsOneWidget);
        } finally {
          controller.dispose();
        }
      },
    );

    testWidgets(
      'search input and sector chip filter rows cleanly while preserving strict sort order',
      (tester) async {
        await setSurface(tester, const Size(1440, 900));
        final bundle = await createController();
        final controller = bundle.controller;

        try {
          await tester.pumpWidget(IpoRadarApp(controller: controller));
          await tester.pumpAndSettle();

          // Search for 'Anthropic'
          await tester.enterText(
            find.byKey(const Key('search_input')),
            'Anthropic',
          );
          await tester.pumpAndSettle();

          expect(
            _extractFirstColumnValues(tester, const Key('recent_ipo_table')),
            equals(<String>['Anthropic (ANT)']),
          );
          expect(find.text('Recently Listed (1)'), findsOneWidget);

          // Clear search
          await tester.tap(find.byKey(const Key('search_clear_btn')));
          await tester.pumpAndSettle();
          expect(find.text('Recently Listed (10)'), findsOneWidget);

          // Filter by Biotech sector chip -> strict sort order preserved
          await tester.tap(find.byKey(const Key('sector_chip_Biotech')));
          await tester.pumpAndSettle();

          expect(
            _extractFirstColumnValues(tester, const Key('recent_ipo_table')),
            equals(<String>[
              'Windward Bio (WWB)', // 2026-10-22, +43.0%
              'Lycia Therapeutics (LYCA)', // 2026-10-22, -16.0%
              'City Therapeutics (CTY)', // 2026-10-02, -13.0%
              'Iambic (IAM)', // 2026-09-03, +38.0%
            ]),
          );
          expect(find.text('Recently Listed (4)'), findsOneWidget);
          expect(find.text('Upcoming Watchlist (1)'), findsOneWidget);
        } finally {
          controller.dispose();
        }
      },
    );

    testWidgets(
      'RefreshControlBar interactions (30s preset, +, -, Play/Pause, Refresh Now) update controller and persist via SharedPreferences',
      (tester) async {
        await setSurface(tester, const Size(1440, 900));
        var tick = 0;
        final bundle = await createController(
          clock: () => DateTime.utc(2026, 12, 7, 12, 0, tick++),
        );
        final controller = bundle.controller;
        final prefs = bundle.prefs;

        try {
          await tester.pumpWidget(IpoRadarApp(controller: controller));
          await tester.pumpAndSettle();

          // 30s preset
          await tester.tap(find.byKey(const Key('preset_30s')));
          await tester.pumpAndSettle();
          expect(controller.refreshConfig.intervalValue, equals(30));
          expect(controller.refreshConfig.unit, equals(RefreshUnit.seconds));
          expect(prefs.loadRefreshConfig().intervalValue, equals(30));
          expect(prefs.loadRefreshConfig().unit, equals(RefreshUnit.seconds));

          // Increment (+) -> 31s
          await tester.tap(find.byKey(const Key('refresh_increment_btn')));
          await tester.pumpAndSettle();
          expect(controller.refreshConfig.intervalValue, equals(31));
          expect(prefs.loadRefreshConfig().intervalValue, equals(31));

          // Decrement (-) -> 30s
          await tester.tap(find.byKey(const Key('refresh_decrement_btn')));
          await tester.pumpAndSettle();
          expect(controller.refreshConfig.intervalValue, equals(30));
          expect(prefs.loadRefreshConfig().intervalValue, equals(30));

          // Play / Pause toggle -> paused
          await tester.tap(find.byKey(const Key('refresh_play_pause_btn')));
          await tester.pumpAndSettle();
          expect(controller.refreshConfig.autoRefreshEnabled, isFalse);
          expect(prefs.loadRefreshConfig().autoRefreshEnabled, isFalse);
          expect(find.text('Paused'), findsOneWidget);
          expect(find.text('Auto-refresh paused'), findsOneWidget);

          // Manual Refresh Now
          final beforeRefresh = controller.lastUpdated;
          await tester.tap(find.byKey(const Key('refresh_now_btn')));
          await tester.pumpAndSettle();
          expect(controller.lastUpdated, isNot(equals(beforeRefresh)));
        } finally {
          controller.dispose();
        }
      },
    );

    testWidgets(
      'Dark <-> Light theme toggle switches MaterialApp.themeMode and persists',
      (tester) async {
        await setSurface(tester, const Size(1440, 900));
        final bundle = await createController();
        final controller = bundle.controller;
        final prefs = bundle.prefs;

        try {
          await tester.pumpWidget(IpoRadarApp(controller: controller));
          await tester.pumpAndSettle();

          var app = tester.widget<MaterialApp>(find.byType(MaterialApp));
          expect(app.themeMode, equals(ThemeMode.dark));
          expect(controller.isDarkMode, isTrue);

          await tester.tap(find.byKey(const Key('theme_toggle_btn')));
          await tester.pumpAndSettle();

          app = tester.widget<MaterialApp>(find.byType(MaterialApp));
          expect(app.themeMode, equals(ThemeMode.light));
          expect(controller.isDarkMode, isFalse);
          expect(prefs.loadIsDarkMode(), isFalse);

          await tester.tap(find.byKey(const Key('theme_toggle_btn')));
          await tester.pumpAndSettle();

          app = tester.widget<MaterialApp>(find.byType(MaterialApp));
          expect(app.themeMode, equals(ThemeMode.dark));
          expect(controller.isDarkMode, isTrue);
          expect(prefs.loadIsDarkMode(), isTrue);
        } finally {
          controller.dispose();
        }
      },
    );

    testWidgets(
      'opening Settings modal, configuring Live Endpoint + Bearer Token, testing and saving triggers live HTTP fetch and updates dashboard',
      (tester) async {
        await setSurface(tester, const Size(1440, 900));
        final capturedHeaders = <Map<String, String>>[];
        final capturedUrls = <String>[];

        final mockClient = MockClient((request) async {
          capturedUrls.add(request.url.toString());
          capturedHeaders.add(Map<String, String>.from(request.headers));
          return http.Response(
            jsonEncode(<String, dynamic>{
              'recent_ipos': <Map<String, dynamic>>[
                <String, dynamic>{
                  'company': 'Live Quantum Corp',
                  'ticker': 'LQTM',
                  'ipo_date': '2026-12-01',
                  'recent_price': 84.00,
                  'ipo_price': 60.00,
                  'current_best_product': 'Fault-Tolerant Logical Qubit Fabric',
                  'sector': 'AI Infrastructure',
                },
              ],
              'upcoming_ipos': <Map<String, dynamic>>[
                <String, dynamic>{
                  'company': 'Starlight Robotics',
                  'expected_window': 'Q2 2027',
                  'valuation_or_filing_size': r'$18B Est. Valuation',
                  'current_best_product': 'Autonomous Factory Humanoid',
                  'sector': 'Defense Tech',
                },
              ],
            }),
            200,
            headers: const <String, String>{
              'content-type': 'application/json',
            },
          );
        });

        final bundle = await createController(httpClient: mockClient);
        final controller = bundle.controller;
        final prefs = bundle.prefs;

        try {
          await tester.pumpWidget(IpoRadarApp(controller: controller));
          await tester.pumpAndSettle();
          expect(find.text('Demo / Seed'), findsOneWidget);

          // Open Settings modal
          await tester.tap(find.byKey(const Key('settings_open_btn')));
          await tester.pumpAndSettle();
          expect(find.byType(SettingsModal), findsOneWidget);

          // Switch to Live mode and fill URL + Bearer Token
          await tester.tap(find.byKey(const Key('settings_mode_live')));
          await tester.pumpAndSettle();

          await tester.enterText(
            find.byKey(const Key('settings_endpoint_input')),
            'https://api.ipo-radar.test/v1/feed',
          );
          await tester.enterText(
            find.byKey(const Key('settings_apikey_input')),
            'bearer-secret-xyz',
          );
          await tester.pump();

          // Test Connection
          await tester.tap(find.byKey(const Key('settings_test_btn')));
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('settings_test_status')), findsOneWidget);
          expect(capturedUrls, contains('https://api.ipo-radar.test/v1/feed'));
          expect(
            capturedHeaders.last['Authorization'],
            equals('Bearer bearer-secret-xyz'),
          );

          // Save Settings -> triggers live fetch and updates dashboard
          await tester.tap(find.byKey(const Key('settings_save_btn')));
          await tester.pumpAndSettle();

          expect(find.byType(SettingsModal), findsNothing);
          expect(find.text('Live API'), findsOneWidget);
          expect(find.text('Live Quantum Corp (LQTM)'), findsOneWidget);
          expect(find.text('+40.0%'), findsOneWidget);

          // Persisted in SharedPreferences
          final persisted = prefs.loadDataSourceConfig();
          expect(persisted.mode, equals(DataSourceMode.live));
          expect(
            persisted.endpointUrl,
            equals('https://api.ipo-radar.test/v1/feed'),
          );
          expect(persisted.apiKey, equals('bearer-secret-xyz'));

          // Switch to Upcoming tab to confirm live upcoming IPO loaded
          await tester.tap(find.byKey(const Key('tab_upcoming')));
          await tester.pumpAndSettle();
          expect(find.text('Starlight Robotics'), findsOneWidget);
        } finally {
          controller.dispose();
        }
      },
    );

    testWidgets(
      'non-destructive error banner preserves loaded tables and supports Retry and Dismiss',
      (tester) async {
        await setSurface(tester, const Size(1440, 900));
        var shouldFail = false;

        final mockClient = MockClient((_) async {
          if (shouldFail) {
            return http.Response('Service Unavailable', 503);
          }
          return http.Response(
            jsonEncode(<String, dynamic>{
              'recent_ipos': <Map<String, dynamic>>[
                <String, dynamic>{
                  'company': 'Resilient AI',
                  'ticker': 'RSAI',
                  'ipo_date': '2026-11-28',
                  'recent_price': 72.00,
                  'ipo_price': 50.00,
                  'current_best_product': 'Edge Inference ASIC',
                  'sector': 'AI Infrastructure',
                },
              ],
              'upcoming_ipos': <Map<String, dynamic>>[],
            }),
            200,
          );
        });

        final bundle = await createController(
          initialPrefs: <String, Object>{
            PreferencesService.keyDataSourceMode: 'live',
            PreferencesService.keyEndpointUrl: 'https://api.ipo-radar.test/live',
          },
          httpClient: mockClient,
        );
        final controller = bundle.controller;

        try {
          await tester.pumpWidget(IpoRadarApp(controller: controller));
          await tester.pumpAndSettle();
          expect(find.text('Resilient AI (RSAI)'), findsOneWidget);
          expect(find.byKey(const Key('error_banner')), findsNothing);

          // Trigger a failed refresh
          shouldFail = true;
          await tester.tap(find.byKey(const Key('refresh_now_btn')));
          await tester.pumpAndSettle();

          // Error banner appears AND already-loaded table remains visible
          expect(find.byKey(const Key('error_banner')), findsOneWidget);
          expect(find.text('Resilient AI (RSAI)'), findsOneWidget);

          // Dismiss clears the banner
          await tester.tap(find.text('Dismiss'));
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('error_banner')), findsNothing);

          // Trigger failed refresh again, then recover via Retry button
          await tester.tap(find.byKey(const Key('refresh_now_btn')));
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('error_banner')), findsOneWidget);

          shouldFail = false;
          await tester.tap(find.text('Retry'));
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('error_banner')), findsNothing);
          expect(find.text('Resilient AI (RSAI)'), findsOneWidget);
        } finally {
          controller.dispose();
        }
      },
    );

    testWidgets(
      'shows centered initial loading state before first snapshot resolves',
      (tester) async {
        await setSurface(tester, const Size(1440, 900));
        final completer = Completer<http.Response>();
        final bundle = await createController(
          initialPrefs: <String, Object>{
            PreferencesService.keyDataSourceMode: 'live',
            PreferencesService.keyEndpointUrl: 'https://api.ipo-radar.test/slow',
          },
          httpClient: MockClient((_) => completer.future),
          initialize: false,
        );
        final controller = bundle.controller;

        try {
          unawaited(controller.initialize());
          await tester.pumpWidget(
            MaterialApp(home: DashboardScreen(controller: controller)),
          );
          await tester.pump();

          expect(find.byType(CircularProgressIndicator), findsWidgets);
          expect(find.text('Loading IPO Radar feed...'), findsOneWidget);

          completer.complete(
            http.Response(
              jsonEncode(<String, dynamic>{
                'recent_ipos': <Map<String, dynamic>>[],
                'upcoming_ipos': <Map<String, dynamic>>[],
              }),
              200,
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('Loading IPO Radar feed...'), findsNothing);
        } finally {
          controller.dispose();
        }
      },
    );

    testWidgets(
      'tablet 768x1024 viewport and mobile 390x844 error banner render with zero overflow and SettingsModal APK button works',
      (tester) async {
        // Tablet 768x1024
        await setSurface(tester, const Size(768, 1024));
        final fakeDownloader = _FakeApkDownloader(
          resultToReturn: const ApkDownloadResult(
            startedDownload: true,
            resolvedUrl: 'downloads/ipo-radar-monitor-latest.apk',
            message: 'APK download triggered from settings.',
          ),
        );
        final tabletBundle = await createController(
          apkDownloader: fakeDownloader,
        );
        final tabletController = tabletBundle.controller;

        try {
          await tester.pumpWidget(IpoRadarApp(controller: tabletController));
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byKey(const Key('header_download_apk_btn')), findsOneWidget);
          expect(find.text('APK'), findsOneWidget);
          expect(find.byKey(const Key('layout_split_toggle_btn')), findsNothing);

          // Trigger Download Latest APK from inside SettingsModal
          await tester.tap(find.byKey(const Key('settings_open_btn')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('settings_download_apk_btn')));
          await tester.pumpAndSettle();

          expect(fakeDownloader.requestedUrls, hasLength(1));
          expect(
            find.text('APK download triggered from settings.'),
            findsOneWidget,
          );
        } finally {
          tabletController.dispose();
        }

        // Mobile 390x844 with non-destructive error banner
        await setSurface(tester, const Size(390, 844));
        var failCount = 0;
        final mobileBundle = await createController(
          initialPrefs: <String, Object>{
            PreferencesService.keyDataSourceMode: 'live',
            PreferencesService.keyEndpointUrl: 'https://api.ipo-radar.test/mob',
          },
          httpClient: MockClient((_) async {
            failCount += 1;
            if (failCount > 1) {
              return http.Response('Gateway Timeout', 504);
            }
            return http.Response(
              jsonEncode(<String, dynamic>{
                'recent_ipos': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'company': 'Anthropic',
                    'ticker': 'ANT',
                    'ipo_date': '2026-11-18',
                    'recent_price': 112.40,
                    'ipo_price': 68.00,
                    'current_best_product': 'Claude 4.5',
                    'sector': 'Generative AI',
                  },
                ],
                'upcoming_ipos': <Map<String, dynamic>>[],
              }),
              200,
            );
          }),
        );
        final mobileController = mobileBundle.controller;

        try {
          await tester.pumpWidget(IpoRadarApp(controller: mobileController));
          await tester.pumpAndSettle();

          await mobileController.refreshNow();
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byKey(const Key('error_banner')), findsOneWidget);
          expect(find.text('Anthropic (ANT)'), findsOneWidget);
        } finally {
          mobileController.dispose();
        }
      },
    );
  });
}
