import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ipo_radar_monitor/models/models.dart';
import 'package:ipo_radar_monitor/services/services.dart';
import 'package:ipo_radar_monitor/state/ipo_monitor_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeApkDownloader implements ApkDownloader {
  final List<String> requestedUrls = <String>[];

  static const ApkDownloadResult _defaultResult = ApkDownloadResult(
    startedDownload: true,
    resolvedUrl: 'https://cdn.example.com/ipo-radar-monitor-latest.apk',
    message: 'Download started: ipo-radar-monitor-latest.apk',
  );

  @override
  Future<ApkDownloadResult> downloadLatestApk(String url) async {
    requestedUrls.add(url);
    return _defaultResult;
  }
}

void main() {
  group('IpoMonitorController', () {
    test('initialize loads preferences, fetches demo snapshot, and populates state',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        PreferencesService.keyRefreshIntervalValue: 30,
        PreferencesService.keyRefreshUnit: 'seconds',
        PreferencesService.keyAutoRefreshEnabled: true,
        PreferencesService.keyIsDarkMode: false,
      });
      final prefs = await PreferencesService.create();
      final clockTime = DateTime.utc(2026, 12, 7, 16, 0);
      final controller = IpoMonitorController(
        service: IpoRadarService(clock: () => clockTime),
        preferences: prefs,
        clock: () => clockTime,
      );
      addTearDown(controller.dispose);

      await controller.initialize();

      expect(controller.isInitialLoading, isFalse);
      expect(controller.isRefreshing, isFalse);
      expect(controller.errorMessage, isNull);
      expect(controller.isDarkMode, isFalse);
      expect(controller.refreshConfig.intervalValue, equals(30));
      expect(controller.refreshConfig.unit, equals(RefreshUnit.seconds));
      expect(controller.secondsUntilNextRefresh, equals(30));
      expect(controller.lastUpdated, equals(clockTime));
      expect(controller.snapshot, isNotNull);
      expect(controller.snapshot!.isDemoData, isTrue);
      expect(controller.filteredRecentIpos, equals(controller.snapshot!.recentIpos));
      expect(
        controller.filteredUpcomingIpos,
        equals(controller.snapshot!.upcomingIpos),
      );
      expect(
        controller.availableSectors.take(6).toList(),
        equals(<String>[
          'All',
          'Generative AI',
          'Biotech',
          'Defense Tech',
          'AI Infrastructure',
          'Cybersecurity',
        ]),
      );
    });

    test('filtering by searchQuery and selectedSector preserves RecentIpo.sortDefault and exposes custom live sectors',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await PreferencesService.create();
      final controller = IpoMonitorController(
        service: IpoRadarService(),
        preferences: prefs,
      );
      addTearDown(controller.dispose);

      await controller.initialize();

      // Filter by Biotech -> should keep Windward Bio & Lycia Therapeutics
      // in strict sortDefault order (including same-date return DESC)
      controller.setSelectedSector('Biotech');
      expect(controller.selectedSector, equals('Biotech'));
      expect(controller.filteredRecentIpos, isNotEmpty);
      expect(
        controller.filteredRecentIpos.every((e) => e.sector == 'Biotech'),
        isTrue,
      );
      expect(
        controller.filteredRecentIpos,
        equals(RecentIpo.sortDefault(controller.filteredRecentIpos)),
      );
      expect(
        controller.filteredUpcomingIpos.every((e) => e.sector == 'Biotech'),
        isTrue,
      );

      // Search by ticker / company / product case-insensitively
      controller.setSelectedSector('All');
      controller.setSearchQuery('claude');
      expect(
        controller.filteredRecentIpos.map((e) => e.ticker).toList(),
        equals(<String>['ANT']),
      );

      controller.setSearchQuery('openai');
      expect(
        controller.filteredUpcomingIpos.map((e) => e.company).toList(),
        equals(<String>['OpenAI']),
      );

      // Live snapshot adds an extra custom sector to availableSectors
      final customLiveService = IpoRadarService(
        client: MockClient((_) async {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'recent_ipos': <Map<String, dynamic>>[
                <String, dynamic>{
                  'company': 'IonForge',
                  'ticker': 'IONF',
                  'ipo_date': '2026-11-10',
                  'recent_price': 55.0,
                  'ipo_price': 40.0,
                  'current_best_product': 'Trapped-Ion QPU',
                  'sector': 'Quantum Computing',
                },
              ],
              'upcoming_ipos': <Map<String, dynamic>>[],
            }),
            200,
          );
        }),
      );
      final liveController = IpoMonitorController(
        service: customLiveService,
        preferences: prefs,
      );
      addTearDown(liveController.dispose);
      await liveController.initialize();
      await liveController.updateDataSourceConfig(
        const DataSourceConfig(
          mode: DataSourceMode.live,
          endpointUrl: 'https://api.example.com/ipos',
        ),
      );

      expect(
        liveController.availableSectors,
        containsAll(<String>[
          'All',
          'Generative AI',
          'Biotech',
          'Defense Tech',
          'AI Infrastructure',
          'Cybersecurity',
          'Quantum Computing',
        ]),
      );
    });

    test('refresh controls clamp >= 10s, persist across controller reloads, and reset countdown',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await PreferencesService.create();
      final controller = IpoMonitorController(
        service: IpoRadarService(),
        preferences: prefs,
      );
      addTearDown(controller.dispose);

      await controller.initialize();
      expect(controller.refreshConfig, equals(RefreshConfig.defaultConfig));

      // Apply preset 30s
      await controller.applyPreset(RefreshPreset.defaults.first);
      expect(controller.refreshConfig.intervalValue, equals(30));
      expect(controller.refreshConfig.unit, equals(RefreshUnit.seconds));
      expect(controller.secondsUntilNextRefresh, equals(30));

      // Set below 10s -> clamps to 10s
      await controller.setIntervalValue(4);
      expect(controller.refreshConfig.intervalValue, equals(10));
      expect(controller.refreshConfig.totalSeconds, equals(10));
      expect(controller.secondsUntilNextRefresh, equals(10));

      // Step decrease at 10s stays at 10s
      await controller.stepDecrease();
      expect(controller.refreshConfig.totalSeconds, equals(10));

      // Step increase moves to 11s
      await controller.stepIncrease();
      expect(controller.refreshConfig.intervalValue, equals(11));
      expect(controller.secondsUntilNextRefresh, equals(11));

      // Change unit to minutes -> 11m (660s)
      await controller.setRefreshUnit(RefreshUnit.minutes);
      expect(controller.refreshConfig.unit, equals(RefreshUnit.minutes));
      expect(controller.refreshConfig.intervalValue, equals(11));
      expect(controller.secondsUntilNextRefresh, equals(660));

      // Set to 2m then switch back to seconds -> clamps 2 -> 10s
      await controller.setIntervalValue(2);
      await controller.setRefreshUnit(RefreshUnit.seconds);
      expect(controller.refreshConfig.intervalValue, equals(10));
      expect(controller.refreshConfig.totalSeconds, equals(10));

      // Pause auto refresh & toggle dark mode
      await controller.toggleAutoRefresh();
      expect(controller.refreshConfig.autoRefreshEnabled, isFalse);
      await controller.toggleThemeMode();
      expect(controller.isDarkMode, isFalse);

      // Persistence reload with brand new controller instance
      final reloadedController = IpoMonitorController(
        service: IpoRadarService(),
        preferences: prefs,
      );
      addTearDown(reloadedController.dispose);

      await reloadedController.initialize();
      expect(reloadedController.refreshConfig.intervalValue, equals(10));
      expect(reloadedController.refreshConfig.unit, equals(RefreshUnit.seconds));
      expect(reloadedController.refreshConfig.autoRefreshEnabled, isFalse);
      expect(reloadedController.isDarkMode, isFalse);
    });

    test('refreshNow prevents overlapping calls, keeps snapshot visible during refresh, and preserves snapshot on error',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await PreferencesService.create();

      var requestCount = 0;
      var shouldFailNext = false;
      Completer<http.Response>? pendingCompleter;
      Completer<void>? inFlightReachedClient;

      final mockClient = MockClient((_) {
        requestCount += 1;
        if (shouldFailNext) {
          return Future<http.Response>.value(http.Response('Server Error', 502));
        }
        final completer = pendingCompleter;
        if (completer != null) {
          final started = inFlightReachedClient;
          if (started != null && !started.isCompleted) {
            started.complete();
          }
          return completer.future;
        }
        return Future<http.Response>.value(
          http.Response(
            jsonEncode(<String, dynamic>{
              'recent_ipos': <Map<String, dynamic>>[
                <String, dynamic>{
                  'company': 'Anthropic',
                  'ticker': 'ANT',
                  'ipo_date': '2026-11-18',
                  'recent_price': 120.0,
                  'ipo_price': 68.0,
                  'current_best_product': 'Claude',
                  'sector': 'Generative AI',
                },
              ],
              'upcoming_ipos': <Map<String, dynamic>>[],
            }),
            200,
          ),
        );
      });

      final controller = IpoMonitorController(
        service: IpoRadarService(client: mockClient),
        preferences: prefs,
      );
      addTearDown(controller.dispose);

      await controller.initialize();
      await controller.updateDataSourceConfig(
        const DataSourceConfig(
          mode: DataSourceMode.live,
          endpointUrl: 'https://api.example.com/ipos',
        ),
      );
      expect(requestCount, equals(1));
      final previousSnapshot = controller.snapshot;
      expect(previousSnapshot, isNotNull);

      // Start an in-flight refresh and verify overlap prevention & non-blocking snapshot
      pendingCompleter = Completer<http.Response>();
      inFlightReachedClient = Completer<void>();
      final firstRefresh = controller.refreshNow();
      expect(controller.isRefreshing, isTrue);
      expect(controller.snapshot, same(previousSnapshot));

      await inFlightReachedClient.future;
      expect(requestCount, equals(2));

      // Second concurrent refreshNow must be ignored
      await controller.refreshNow();
      await Future<void>.delayed(Duration.zero);
      expect(requestCount, equals(2));

      pendingCompleter.complete(
        http.Response(
          jsonEncode(<String, dynamic>{
            'recent_ipos': <Map<String, dynamic>>[
              <String, dynamic>{
                'company': 'Anthropic',
                'ticker': 'ANT',
                'ipo_date': '2026-11-18',
                'recent_price': 125.0,
                'ipo_price': 68.0,
                'current_best_product': 'Claude',
                'sector': 'Generative AI',
              },
            ],
            'upcoming_ipos': <Map<String, dynamic>>[],
          }),
          200,
        ),
      );
      await firstRefresh;
      pendingCompleter = null;

      expect(controller.isRefreshing, isFalse);
      expect(controller.snapshot!.recentIpos.single.recentPrice, equals(125.0));

      // Trigger a failed refresh -> snapshot must be preserved, error surfaced
      shouldFailNext = true;
      await controller.refreshNow();
      expect(controller.errorMessage, isNotNull);
      expect(controller.snapshot, isNotNull);
      expect(controller.snapshot!.recentIpos.single.recentPrice, equals(125.0));

      controller.clearError();
      expect(controller.errorMessage, isNull);
    });

    test('countdown timer decrements and automatically triggers refresh at 0, and stops when paused or disposed',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        PreferencesService.keyRefreshIntervalValue: 10,
        PreferencesService.keyRefreshUnit: 'seconds',
        PreferencesService.keyAutoRefreshEnabled: true,
        PreferencesService.keyDataSourceMode: 'live',
        PreferencesService.keyEndpointUrl: 'https://api.example.com/ipos',
      });
      final prefs = await PreferencesService.create();

      var fetchCount = 0;
      final autoRefreshDone = Completer<void>();

      final mockClient = MockClient((_) async {
        fetchCount += 1;
        if (fetchCount >= 2 && !autoRefreshDone.isCompleted) {
          autoRefreshDone.complete();
        }
        return http.Response(
          jsonEncode(<String, dynamic>{
            'recent_ipos': <Map<String, dynamic>>[
              <String, dynamic>{
                'company': 'Anthropic',
                'ticker': 'ANT',
                'ipo_date': '2026-11-18',
                'recent_price': 110.0 + fetchCount,
                'ipo_price': 68.0,
                'current_best_product': 'Claude',
                'sector': 'Generative AI',
              },
            ],
            'upcoming_ipos': <Map<String, dynamic>>[],
          }),
          200,
        );
      });

      final controller = IpoMonitorController(
        service: IpoRadarService(client: mockClient),
        preferences: prefs,
        countdownTick: const Duration(milliseconds: 10),
      );
      addTearDown(controller.dispose);

      await controller.initialize();
      expect(fetchCount, equals(1));
      expect(controller.secondsUntilNextRefresh, equals(10));

      // Wait for countdown (10 ticks * 10ms = ~100ms) to trigger auto-refresh
      await autoRefreshDone.future.timeout(const Duration(seconds: 2));
      // Allow refreshNow finally block to settle
      await Future<void>.delayed(const Duration(milliseconds: 25));

      expect(fetchCount, greaterThanOrEqualTo(2));
      expect(controller.secondsUntilNextRefresh, greaterThan(0));

      // Pause auto-refresh -> no more fetches should occur
      await controller.setAutoRefresh(false);
      final countAtPause = fetchCount;
      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(fetchCount, equals(countAtPause));
    });

    test('delegates testConnection and downloadLatestApk with configured APK URL',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await PreferencesService.create();
      final fakeApk = _FakeApkDownloader();
      final controller = IpoMonitorController(
        service: IpoRadarService(),
        preferences: prefs,
        apkDownloader: fakeApk,
      );
      addTearDown(controller.dispose);

      await controller.initialize();
      await controller.updateDataSourceConfig(
        const DataSourceConfig(
          mode: DataSourceMode.demo,
          apkDownloadUrl: 'https://cdn.example.com/ipo-radar-monitor-latest.apk',
        ),
        refreshImmediately: false,
      );

      final connResult = await controller.testConnection(
        controller.dataSourceConfig,
      );
      expect(connResult.success, isTrue);

      final downloadResult = await controller.downloadLatestApk();
      expect(downloadResult.startedDownload, isTrue);
      expect(
        fakeApk.requestedUrls,
        equals(<String>['https://cdn.example.com/ipo-radar-monitor-latest.apk']),
      );
      expect(controller.statusNotice, equals(downloadResult.message));

      controller.clearStatusNotice();
      expect(controller.statusNotice, isNull);
    });

    test('dispose cancels active timer and ignores late async completion cleanly',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        PreferencesService.keyRefreshIntervalValue: 10,
        PreferencesService.keyRefreshUnit: 'seconds',
        PreferencesService.keyAutoRefreshEnabled: true,
        PreferencesService.keyDataSourceMode: 'live',
        PreferencesService.keyEndpointUrl: 'https://api.example.com/ipos',
      });
      final prefs = await PreferencesService.create();
      final completer = Completer<http.Response>();
      var notificationsAfterDispose = 0;

      final controller = IpoMonitorController(
        service: IpoRadarService(client: MockClient((_) => completer.future)),
        preferences: prefs,
        countdownTick: const Duration(milliseconds: 5),
      );
      var disposed = false;
      controller.addListener(() {
        if (disposed) {
          notificationsAfterDispose += 1;
        }
      });

      final initFuture = controller.initialize();
      disposed = true;
      controller.dispose();

      completer.complete(
        http.Response(
          jsonEncode(<String, dynamic>{
            'recent_ipos': <Map<String, dynamic>>[],
            'upcoming_ipos': <Map<String, dynamic>>[],
          }),
          200,
        ),
      );
      await initFuture;
      await Future<void>.delayed(const Duration(milliseconds: 40));

      expect(notificationsAfterDispose, equals(0));
    });
  });
}
