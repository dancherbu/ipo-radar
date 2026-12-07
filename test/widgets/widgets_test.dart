import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ipo_radar_monitor/models/models.dart';
import 'package:ipo_radar_monitor/theme/app_theme.dart';
import 'package:ipo_radar_monitor/widgets/widgets.dart';

void main() {
  final sampleRecentIpos = <RecentIpo>[
    RecentIpo(
      company: 'CoreWeave',
      ticker: 'CRWV',
      ipoDate: DateTime.utc(2026, 3, 28),
      recentPrice: 142.50,
      ipoPrice: 96.00,
      currentBestProduct: 'GPU Cloud Superclusters for Frontier AI Training',
      sector: 'AI Infrastructure',
    ),
    RecentIpo(
      company: 'Helios Bio',
      ticker: 'HLIO',
      ipoDate: DateTime.utc(2026, 2, 14),
      recentPrice: 17.76,
      ipoPrice: 20.00,
      currentBestProduct: 'Precision RNA Oncology Platform',
      sector: 'Biotech',
    ),
  ];

  const sampleUpcomingIpos = <UpcomingIpo>[
    UpcomingIpo(
      company: 'Databricks',
      expectedWindow: 'Q3 2026',
      valuationOrFilingSize: r'$62B est.',
      currentBestProduct: 'Data Intelligence Lakehouse Platform',
      sector: 'Generative AI',
    ),
    UpcomingIpo(
      company: 'Anduril Industries',
      expectedWindow: 'H2 2026',
      valuationOrFilingSize: r'$28B est.',
      currentBestProduct: 'Lattice Autonomous Defense OS',
      sector: 'Defense Tech',
    ),
  ];

  Widget wrapApp(
    Widget child, {
    ThemeData? theme,
    Size surfaceSize = const Size(1280, 800),
  }) {
    return MaterialApp(
      theme: theme ?? AppTheme.darkTheme,
      home: MediaQuery(
        data: MediaQueryData(size: surfaceSize),
        child: Scaffold(body: child),
      ),
    );
  }

  Future<void> setSurface(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  group('AppTheme & IpoColors', () {
    test('darkTheme configures Material 3 dark terminal palette', () {
      final theme = AppTheme.darkTheme;
      expect(theme.useMaterial3, isTrue);
      expect(theme.brightness, Brightness.dark);
      expect(theme.scaffoldBackgroundColor, const Color(0xFF0B0F17));

      final colors = theme.extension<IpoColors>();
      expect(colors, isNotNull);
      expect(colors!.surfaceElevated, const Color(0xFF121826));
      expect(colors.border, const Color(0xFF1F2A3C));
      expect(colors.accent, const Color(0xFF38BDF8));
      expect(colors.positive, const Color(0xFF10B981));
      expect(colors.negative, const Color(0xFFF43F5E));
      expect(colors.preIpo, const Color(0xFFF59E0B));
    });

    test('lightTheme configures Material 3 high-contrast light palette', () {
      final theme = AppTheme.lightTheme;
      expect(theme.useMaterial3, isTrue);
      expect(theme.brightness, Brightness.light);
      expect(theme.scaffoldBackgroundColor, const Color(0xFFF8FAFC));

      final colors = theme.extension<IpoColors>();
      expect(colors, isNotNull);
      expect(colors!.surfaceElevated, const Color(0xFFFFFFFF));
      expect(colors.border, const Color(0xFFE2E8F0));
      expect(colors.positive, const Color(0xFF047857));
      expect(colors.negative, const Color(0xFFBE123C));
    });

    test('tabularNumericStyle enables tabular figures font feature', () {
      final style = AppTheme.tabularNumericStyle(const TextStyle(fontSize: 14));
      expect(style.fontFeatures, contains(const FontFeature.tabularFigures()));
    });
  });

  group('RecentIpoView', () {
    testWidgets(
      'renders exact 6 column headers in exact index order [0..5] on desktop',
      (tester) async {
        await setSurface(tester, const Size(1280, 800));
        await tester.pumpWidget(
          wrapApp(
            RecentIpoView(
              ipos: sampleRecentIpos,
              isMobile: false,
              useCardView: false,
              onRefresh: () async {},
            ),
          ),
        );

        final tableFinder = find.byKey(const Key('recent_ipo_table'));
        expect(tableFinder, findsOneWidget);

        final table = tester.widget<DataTable>(tableFinder);
        expect(table.columns.length, 6);

        final headerTitles = table.columns.map((col) {
          final text = _extractTextFromWidget(col.label);
          return text;
        }).toList();

        expect(
          headerTitles,
          equals(<String>[
            'Company (Ticker)',
            'IPO Date',
            'Recent Price / Return',
            'Current Best Product',
            'IPO Price',
            'Sector',
          ]),
        );
      },
    );

    testWidgets(
      'displays green badge for positive return and red badge for negative return',
      (tester) async {
        await setSurface(tester, const Size(1280, 800));
        await tester.pumpWidget(
          wrapApp(
            RecentIpoView(
              ipos: sampleRecentIpos,
              isMobile: false,
              useCardView: false,
              onRefresh: () async {},
            ),
          ),
        );

        expect(find.text('CoreWeave (CRWV)'), findsOneWidget);
        expect(find.text(r'$142.50'), findsOneWidget);
        expect(find.text('+48.4%'), findsOneWidget);
        expect(find.text(r'$17.76'), findsOneWidget);
        expect(find.text('-11.2%'), findsOneWidget);

        final posBadgeText = tester.widget<Text>(find.text('+48.4%'));
        final negBadgeText = tester.widget<Text>(find.text('-11.2%'));
        expect(posBadgeText.style?.color, IpoColors.dark.positive);
        expect(negBadgeText.style?.color, IpoColors.dark.negative);
        expect(posBadgeText.style?.color, isNot(negBadgeText.style?.color));
      },
    );

    testWidgets(
      'mobile toggles cleanly between 6-column table and card view at 390x844 with zero overflow',
      (tester) async {
        await setSurface(tester, const Size(390, 844));
        var useCards = false;

        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) {
              return wrapApp(
                RecentIpoView(
                  ipos: sampleRecentIpos,
                  isMobile: true,
                  useCardView: useCards,
                  onToggleCardView: () => setState(() => useCards = !useCards),
                  onRefresh: () async {},
                ),
                surfaceSize: const Size(390, 844),
              );
            },
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('recent_view_toggle')), findsOneWidget);
        expect(find.byKey(const Key('recent_ipo_table')), findsOneWidget);
        expect(find.byKey(const Key('recent_ipo_cards')), findsNothing);

        final mobileTable = tester.widget<DataTable>(
          find.byKey(const Key('recent_ipo_table')),
        );
        expect(mobileTable.columns.length, 6);

        await tester.tap(find.byKey(const Key('recent_view_toggle')));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('recent_ipo_cards')), findsOneWidget);
        expect(find.byKey(const Key('recent_ipo_table')), findsNothing);
        expect(find.text('CoreWeave (CRWV)'), findsOneWidget);
        expect(find.text('+48.4%'), findsOneWidget);
        expect(
          find.text('GPU Cloud Superclusters for Frontier AI Training'),
          findsOneWidget,
        );
      },
    );

    testWidgets('renders empty state message when list is empty', (
      tester,
    ) async {
      await setSurface(tester, const Size(1280, 800));
      await tester.pumpWidget(
        wrapApp(
          RecentIpoView(
            ipos: const <RecentIpo>[],
            isMobile: false,
            useCardView: false,
            onRefresh: () async {},
            emptyMessage: 'No matching recent IPOs found.',
          ),
        ),
      );

      expect(find.text('No matching recent IPOs found.'), findsOneWidget);
    });

    testWidgets('supports pull-to-refresh and light theme semantic colors', (
      tester,
    ) async {
      await setSurface(tester, const Size(390, 844));
      var refreshCount = 0;

      await tester.pumpWidget(
        wrapApp(
          RecentIpoView(
            ipos: sampleRecentIpos,
            isMobile: true,
            useCardView: true,
            onRefresh: () async => refreshCount++,
          ),
          theme: AppTheme.lightTheme,
          surfaceSize: const Size(390, 844),
        ),
      );

      final posBadgeText = tester.widget<Text>(find.text('+48.4%'));
      final negBadgeText = tester.widget<Text>(find.text('-11.2%'));
      expect(posBadgeText.style?.color, IpoColors.light.positive);
      expect(negBadgeText.style?.color, IpoColors.light.negative);

      await tester.fling(
        find.byKey(const Key('recent_ipo_cards')),
        const Offset(0, 300),
        1000,
      );
      await tester.pumpAndSettle();
      expect(refreshCount, 1);
    });

    testWidgets(
      'mobile view toggle exposes standalone button semantics inside TabBarView',
      (tester) async {
        final semanticsHandle = tester.ensureSemantics();
        try {
          await setSurface(tester, const Size(390, 844));
          var useCards = false;

          await tester.pumpWidget(
            StatefulBuilder(
              builder: (context, setState) {
                return wrapApp(
                  DefaultTabController(
                    length: 2,
                    child: TabBarView(
                      children: [
                        RecentIpoView(
                          ipos: sampleRecentIpos,
                          isMobile: true,
                          useCardView: useCards,
                          onToggleCardView: () =>
                              setState(() => useCards = !useCards),
                          onRefresh: () async {},
                        ),
                        const SizedBox.shrink(),
                      ],
                    ),
                  ),
                  surfaceSize: const Size(390, 844),
                );
              },
            ),
          );

          final toggleFinder = find.bySemanticsLabel(
            RegExp('Switch to Card view'),
          );
          expect(toggleFinder, findsOneWidget);

          final node = tester.getSemantics(toggleFinder);
          expect(
            node,
            matchesSemantics(
              isButton: true,
              isFocusable: true,
              hasTapAction: true,
              hasFocusAction: true,
              label: 'Switch to Card view\nTable\nCards',
            ),
          );
          // Must stay bounded to the compact toggle pill, never merged into TabBarView
          expect(node.rect.width, lessThan(260));
          expect(node.rect.height, lessThan(60));

          await tester.tap(toggleFinder);
          await tester.pumpAndSettle();

          final tableToggleFinder = find.bySemanticsLabel(
            RegExp('Switch to Table view'),
          );
          expect(tableToggleFinder, findsOneWidget);
          final tableToggleNode = tester.getSemantics(tableToggleFinder);
          expect(
            tableToggleNode,
            matchesSemantics(
              isButton: true,
              isFocusable: true,
              hasTapAction: true,
              hasFocusAction: true,
              label: 'Switch to Table view\nTable\nCards',
            ),
          );
        } finally {
          semanticsHandle.dispose();
        }
      },
    );
  });

  group('UpcomingIpoView', () {
    testWidgets(
      'renders exact 5 column headers in exact index order [0..4] with Pre-IPO badge',
      (tester) async {
        await setSurface(tester, const Size(1280, 800));
        await tester.pumpWidget(
          wrapApp(
            UpcomingIpoView(
              ipos: sampleUpcomingIpos,
              isMobile: false,
              useCardView: false,
              onRefresh: () async {},
            ),
          ),
        );

        final tableFinder = find.byKey(const Key('upcoming_ipo_table'));
        expect(tableFinder, findsOneWidget);

        final table = tester.widget<DataTable>(tableFinder);
        expect(table.columns.length, 5);

        final headerTitles = table.columns
            .map((col) => _extractTextFromWidget(col.label))
            .toList();

        expect(
          headerTitles,
          equals(<String>[
            'Company',
            'Expected Window',
            'Recent Price / Return',
            'Current Best Product',
            'Sector',
          ]),
        );

        expect(find.text('Pre-IPO'), findsNWidgets(2));
        expect(find.text(r'$62B est.'), findsOneWidget);

        final badgeText = tester.widget<Text>(find.text('Pre-IPO').first);
        expect(badgeText.style?.color, IpoColors.dark.preIpo);
      },
    );

    testWidgets(
      'mobile toggles cleanly between 5-column table and card view at 390x844 with zero overflow',
      (tester) async {
        await setSurface(tester, const Size(390, 844));
        var useCards = false;

        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) {
              return wrapApp(
                UpcomingIpoView(
                  ipos: sampleUpcomingIpos,
                  isMobile: true,
                  useCardView: useCards,
                  onToggleCardView: () => setState(() => useCards = !useCards),
                  onRefresh: () async {},
                ),
                surfaceSize: const Size(390, 844),
              );
            },
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('upcoming_view_toggle')), findsOneWidget);
        expect(find.byKey(const Key('upcoming_ipo_table')), findsOneWidget);
        expect(find.byKey(const Key('upcoming_ipo_cards')), findsNothing);

        await tester.tap(find.byKey(const Key('upcoming_view_toggle')));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('upcoming_ipo_cards')), findsOneWidget);
        expect(find.byKey(const Key('upcoming_ipo_table')), findsNothing);
        expect(find.text('Databricks'), findsOneWidget);
        expect(find.text('Pre-IPO'), findsNWidgets(2));
      },
    );

    testWidgets(
      'mobile view toggle exposes standalone button semantics inside TabBarView',
      (tester) async {
        final semanticsHandle = tester.ensureSemantics();
        try {
          await setSurface(tester, const Size(390, 844));
          var useCards = false;

          await tester.pumpWidget(
            StatefulBuilder(
              builder: (context, setState) {
                return wrapApp(
                  DefaultTabController(
                    length: 2,
                    child: TabBarView(
                      children: [
                        UpcomingIpoView(
                          ipos: sampleUpcomingIpos,
                          isMobile: true,
                          useCardView: useCards,
                          onToggleCardView: () =>
                              setState(() => useCards = !useCards),
                          onRefresh: () async {},
                        ),
                        const SizedBox.shrink(),
                      ],
                    ),
                  ),
                  surfaceSize: const Size(390, 844),
                );
              },
            ),
          );

          final toggleFinder = find.bySemanticsLabel(
            RegExp('Switch to Card view'),
          );
          expect(toggleFinder, findsOneWidget);

          final node = tester.getSemantics(toggleFinder);
          expect(
            node,
            matchesSemantics(
              isButton: true,
              isFocusable: true,
              hasTapAction: true,
              hasFocusAction: true,
              label: 'Switch to Card view\nTable\nCards',
            ),
          );
          expect(node.rect.width, lessThan(260));
          expect(node.rect.height, lessThan(60));

          await tester.tap(toggleFinder);
          await tester.pumpAndSettle();

          final tableToggleFinder = find.bySemanticsLabel(
            RegExp('Switch to Table view'),
          );
          expect(tableToggleFinder, findsOneWidget);
          final tableToggleNode = tester.getSemantics(tableToggleFinder);
          expect(
            tableToggleNode,
            matchesSemantics(
              isButton: true,
              isFocusable: true,
              hasTapAction: true,
              hasFocusAction: true,
              label: 'Switch to Table view\nTable\nCards',
            ),
          );
        } finally {
          semanticsHandle.dispose();
        }
      },
    );
  });

  group('RefreshControlBar', () {
    testWidgets(
      'renders all controls, fires callbacks, enforces min-10s disabling and zero layout shift',
      (tester) async {
        await setSurface(tester, const Size(1280, 800));
        var decreased = 0;
        var increased = 0;
        int? submittedInterval;
        RefreshUnit? selectedUnit;
        RefreshPreset? selectedPreset;
        var toggledAuto = 0;
        var manualRefreshed = 0;

        var config = RefreshConfig(
          intervalValue: 5,
          unit: RefreshUnit.minutes,
          autoRefreshEnabled: true,
        );
        var isRefreshing = false;
        DateTime? lastUpdated = DateTime(2026, 6, 15, 14, 32, 9);

        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) {
              return wrapApp(
                Column(
                  children: [
                    RefreshControlBar(
                      config: config,
                      secondsUntilNextRefresh: 295,
                      lastUpdated: lastUpdated,
                      isRefreshing: isRefreshing,
                      onDecrease: () => decreased++,
                      onIncrease: () => increased++,
                      onIntervalSubmitted: (v) {
                        submittedInterval = v;
                        setState(() => config = config.copyWith(intervalValue: v));
                      },
                      onUnitChanged: (u) {
                        selectedUnit = u;
                        setState(() => config = config.copyWith(unit: u));
                      },
                      onPresetSelected: (p) {
                        selectedPreset = p;
                        setState(() => config = p.toConfig(
                              autoRefreshEnabled: config.autoRefreshEnabled,
                            ));
                      },
                      onToggleAutoRefresh: () {
                        toggledAuto++;
                        setState(
                          () => config = config.copyWith(
                            autoRefreshEnabled: !config.autoRefreshEnabled,
                          ),
                        );
                      },
                      onManualRefresh: () => manualRefreshed++,
                    ),
                  ],
                ),
              );
            },
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('refresh_countdown_text')), findsOneWidget);
        expect(find.text('Next in 04:55'), findsOneWidget);
        expect(find.byKey(const Key('last_updated_text')), findsOneWidget);
        expect(find.text('Updated 14:32:09'), findsOneWidget);

        // Record bar height before refreshing
        final heightIdle = tester.getSize(find.byType(RefreshControlBar)).height;
        expect(find.byType(LinearProgressIndicator), findsNothing);

        // Steppers
        await tester.tap(find.byKey(const Key('refresh_decrement_btn')));
        await tester.tap(find.byKey(const Key('refresh_increment_btn')));
        expect(decreased, 1);
        expect(increased, 1);

        // All 5 presets present and selectable
        for (final preset in RefreshPreset.defaults) {
          expect(find.byKey(Key('preset_${preset.label}')), findsOneWidget);
        }
        await tester.tap(find.byKey(const Key('preset_30s')));
        await tester.pumpAndSettle();
        expect(selectedPreset, RefreshPreset.defaults.first);

        // Verify numeric input synced to 30
        final inputWidget = tester.widget<TextField>(
          find.byKey(const Key('refresh_interval_input')),
        );
        expect(inputWidget.controller?.text, '30');

        // Enter < 10 in seconds -> clamps to 10 and shows Min 10s hint
        await tester.enterText(
          find.byKey(const Key('refresh_interval_input')),
          '4',
        );
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        expect(submittedInterval, 10);
        expect(find.textContaining('Min 10s'), findsOneWidget);

        // At 10s minimum, decrement button must be disabled
        final decBtn = tester.widget<IconButton>(
          find.byKey(const Key('refresh_decrement_btn')),
        );
        expect(decBtn.onPressed, isNull);

        // Unit selector dropdown
        await tester.tap(find.byKey(const Key('refresh_unit_selector')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Hours').last);
        await tester.pumpAndSettle();
        expect(selectedUnit, RefreshUnit.hours);

        // Play / Pause toggle
        expect(find.text('Auto'), findsOneWidget);
        await tester.tap(find.byKey(const Key('refresh_play_pause_btn')));
        await tester.pumpAndSettle();
        expect(toggledAuto, 1);
        expect(find.text('Paused'), findsOneWidget);
        expect(find.text('Auto-refresh paused'), findsOneWidget);

        // Manual refresh
        await tester.tap(find.byKey(const Key('refresh_now_btn')));
        expect(manualRefreshed, 1);

        // Rebuild with isRefreshing: true -> 2px progress bar appears with ZERO height shift
        await tester.pumpWidget(
          wrapApp(
            Column(
              children: [
                RefreshControlBar(
                  config: RefreshConfig.defaultConfig,
                  secondsUntilNextRefresh: 3661,
                  lastUpdated: null,
                  isRefreshing: true,
                  onDecrease: () {},
                  onIncrease: () {},
                  onIntervalSubmitted: (_) {},
                  onUnitChanged: (_) {},
                  onPresetSelected: (_) {},
                  onToggleAutoRefresh: () {},
                  onManualRefresh: () {},
                ),
              ],
            ),
          ),
        );
        await tester.pump();

        expect(find.byType(LinearProgressIndicator), findsOneWidget);
        expect(find.text('Next in 01:01:01'), findsOneWidget);
        expect(find.text('Never'), findsOneWidget);
        final heightRefreshing =
            tester.getSize(find.byType(RefreshControlBar)).height;
        expect(heightRefreshing, equals(heightIdle));
      },
    );

    testWidgets('renders without overflow on 390x844 mobile viewport', (
      tester,
    ) async {
      await setSurface(tester, const Size(390, 844));
      await tester.pumpWidget(
        wrapApp(
          Column(
            children: [
              RefreshControlBar(
                config: RefreshConfig(
                  intervalValue: 10,
                  unit: RefreshUnit.seconds,
                ),
                secondsUntilNextRefresh: 10,
                lastUpdated: DateTime(2026, 6, 15, 9, 5, 1),
                isRefreshing: false,
                onDecrease: () {},
                onIncrease: () {},
                onIntervalSubmitted: (_) {},
                onUnitChanged: (_) {},
                onPresetSelected: (_) {},
                onToggleAutoRefresh: () {},
                onManualRefresh: () {},
              ),
            ],
          ),
          surfaceSize: const Size(390, 844),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('refresh_now_btn')), findsOneWidget);
      expect(find.byKey(const Key('preset_5m')), findsOneWidget);
    });
  });

  group('SearchFilterBar', () {
    testWidgets(
      'supports search input, clear button, and sector chip selection cleanly on mobile & desktop',
      (tester) async {
        await setSurface(tester, const Size(390, 844));
        var query = '';
        var selectedSector = 'All';

        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) {
              return wrapApp(
                SearchFilterBar(
                  searchQuery: query,
                  selectedSector: selectedSector,
                  sectors: const <String>[
                    'All',
                    'Generative AI',
                    'Biotech',
                    'Defense Tech',
                    'AI Infrastructure',
                    'Cybersecurity',
                  ],
                  onSearchChanged: (v) => setState(() => query = v),
                  onSectorSelected: (s) => setState(() => selectedSector = s),
                ),
                surfaceSize: const Size(390, 844),
              );
            },
          ),
        );

        expect(tester.takeException(), isNull);
        expect(
          find.text('Search company, ticker, or product...'),
          findsOneWidget,
        );

        await tester.enterText(find.byKey(const Key('search_input')), 'Core');
        await tester.pump();
        expect(query, 'Core');

        expect(find.byKey(const Key('search_clear_btn')), findsOneWidget);
        await tester.tap(find.byKey(const Key('search_clear_btn')));
        await tester.pump();
        expect(query, isEmpty);

        await tester.tap(find.byKey(const Key('sector_chip_Generative AI')));
        await tester.pump();
        expect(selectedSector, 'Generative AI');
      },
    );
  });

  group('SettingsModal', () {
    testWidgets(
      'toggles Demo/Live mode, validates Live URL, tests connection, downloads APK, and saves config',
      (tester) async {
        await setSurface(tester, const Size(1280, 800));
        DataSourceConfig? savedConfig;
        DataSourceConfig? testedConfig;
        var apkDownloaded = 0;

        await tester.pumpWidget(
          wrapApp(
            SingleChildScrollView(
              child: SettingsModal(
                initialConfig: DataSourceConfig.defaultConfig,
                onSave: (cfg) => savedConfig = cfg,
                onTestConnection: (cfg) async {
                  testedConfig = cfg;
                  return (success: true, message: 'HTTP 200 OK (12 IPOs)');
                },
                onDownloadApk: () => apkDownloaded++,
              ),
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('settings_mode_demo')), findsOneWidget);
        expect(find.byKey(const Key('settings_mode_live')), findsOneWidget);

        // Switch to Live mode
        await tester.tap(find.byKey(const Key('settings_mode_live')));
        await tester.pumpAndSettle();

        // Attempt save with invalid URL -> validation prevents save
        await tester.enterText(
          find.byKey(const Key('settings_endpoint_input')),
          'not-a-valid-url',
        );
        await tester.tap(find.byKey(const Key('settings_save_btn')));
        await tester.pumpAndSettle();
        expect(savedConfig, isNull);
        expect(find.textContaining('http'), findsWidgets);

        // Enter valid URL, API Key, and custom APK URL
        await tester.enterText(
          find.byKey(const Key('settings_endpoint_input')),
          'https://api.example.com/v1/ipos',
        );
        await tester.enterText(
          find.byKey(const Key('settings_apikey_input')),
          'secret-token-123',
        );
        await tester.enterText(
          find.byKey(const Key('settings_apk_url_input')),
          'https://example.com/ipo-radar.apk',
        );
        await tester.pump();

        // Test connection displays green status pill
        await tester.tap(find.byKey(const Key('settings_test_btn')));
        await tester.pumpAndSettle();
        expect(testedConfig?.endpointUrl, 'https://api.example.com/v1/ipos');
        expect(find.text('HTTP 200 OK (12 IPOs)'), findsOneWidget);

        // Download APK button
        await tester.tap(find.byKey(const Key('settings_download_apk_btn')));
        expect(apkDownloaded, 1);

        // Save valid config
        await tester.tap(find.byKey(const Key('settings_save_btn')));
        await tester.pumpAndSettle();
        expect(savedConfig, isNotNull);
        expect(savedConfig!.mode, DataSourceMode.live);
        expect(savedConfig!.endpointUrl, 'https://api.example.com/v1/ipos');
        expect(savedConfig!.apiKey, 'secret-token-123');
        expect(
          savedConfig!.apkDownloadUrl,
          'https://example.com/ipo-radar.apk',
        );
      },
    );

    testWidgets(
      'showSettingsModal opens responsive bottom sheet on 390x844 mobile without overflow',
      (tester) async {
        await setSurface(tester, const Size(390, 844));
        await tester.pumpWidget(
          wrapApp(
            Builder(
              builder: (context) {
                return Center(
                  child: ElevatedButton(
                    key: const Key('open_settings_btn'),
                    onPressed: () {
                      showSettingsModal(
                        context,
                        initialConfig: DataSourceConfig.defaultConfig,
                        onSave: (_) {},
                        onDownloadApk: () {},
                      );
                    },
                    child: const Text('Open Settings'),
                  ),
                );
              },
            ),
            surfaceSize: const Size(390, 844),
          ),
        );

        await tester.tap(find.byKey(const Key('open_settings_btn')));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(SettingsModal), findsOneWidget);
        expect(find.byKey(const Key('settings_save_btn')), findsOneWidget);
      },
    );

    testWidgets(
      'supports API key visibility toggle, error test status pill, and desktop Dialog',
      (tester) async {
        await setSurface(tester, const Size(1280, 800));
        await tester.pumpWidget(
          wrapApp(
            Builder(
              builder: (context) {
                return Center(
                  child: ElevatedButton(
                    key: const Key('open_desktop_settings_btn'),
                    onPressed: () {
                      showSettingsModal(
                        context,
                        initialConfig: const DataSourceConfig(
                          mode: DataSourceMode.live,
                          endpointUrl: 'https://api.example.com/ipos',
                          apiKey: 'my-secret',
                        ),
                        onSave: (_) {},
                        onTestConnection: (_) async => (
                          success: false,
                          message: 'HTTP 401 Unauthorized',
                        ),
                      );
                    },
                    child: const Text('Open Desktop Settings'),
                  ),
                );
              },
            ),
          ),
        );

        await tester.tap(find.byKey(const Key('open_desktop_settings_btn')));
        await tester.pumpAndSettle();

        expect(find.byType(Dialog), findsOneWidget);
        expect(find.byType(SettingsModal), findsOneWidget);

        // API key obscured initially, toggles visible when eye tapped
        var keyField = tester.widget<TextField>(
          find.byKey(const Key('settings_apikey_input')),
        );
        expect(keyField.obscureText, isTrue);

        await tester.tap(
          find.byKey(const Key('settings_apikey_visibility_btn')),
        );
        await tester.pump();

        keyField = tester.widget<TextField>(
          find.byKey(const Key('settings_apikey_input')),
        );
        expect(keyField.obscureText, isFalse);

        // Test connection failure renders red error pill
        await tester.tap(find.byKey(const Key('settings_test_btn')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('settings_test_status')), findsOneWidget);
        final errText = tester.widget<Text>(find.text('HTTP 401 Unauthorized'));
        expect(errText.style?.color, IpoColors.dark.negative);
      },
    );
  });
}

String _extractTextFromWidget(Widget widget) {
  if (widget is Text) {
    return widget.data ?? widget.textSpan?.toPlainText() ?? '';
  }
  if (widget is Tooltip && widget.child != null) {
    return _extractTextFromWidget(widget.child!);
  }
  if (widget is Padding && widget.child != null) {
    return _extractTextFromWidget(widget.child!);
  }
  if (widget is Center && widget.child != null) {
    return _extractTextFromWidget(widget.child!);
  }
  if (widget is Align && widget.child != null) {
    return _extractTextFromWidget(widget.child!);
  }
  return widget.toStringShort();
}
