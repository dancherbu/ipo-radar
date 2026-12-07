import 'package:flutter_test/flutter_test.dart';
import 'package:ipo_radar_monitor/models/models.dart';

void main() {
  group('RecentIpo', () {
    test('computes returnPercent from first principles when explicit is null',
        () {
      final positive = RecentIpo(
        company: 'CoreWeave',
        ticker: 'CRWV',
        ipoDate: DateTime.utc(2025, 3, 28),
        recentPrice: 60.0,
        ipoPrice: 40.0,
        currentBestProduct: 'GPU Cloud Platform',
        sector: 'AI Infrastructure',
      );
      expect(positive.returnPercent, closeTo(50.0, 1e-9));
      expect(positive.explicitReturnPercent, isNull);
      expect(positive.companyWithTicker, equals('CoreWeave (CRWV)'));

      final negative = RecentIpo(
        company: 'Downward Corp',
        ticker: 'DWN',
        ipoDate: DateTime.utc(2025, 2, 10),
        recentPrice: 15.0,
        ipoPrice: 20.0,
        currentBestProduct: 'Analytics Suite',
        sector: 'Software',
      );
      expect(negative.returnPercent, closeTo(-25.0, 1e-9));

      final flat = RecentIpo(
        company: 'Flatline Inc',
        ticker: 'FLT',
        ipoDate: DateTime.utc(2025, 2, 10),
        recentPrice: 25.0,
        ipoPrice: 25.0,
        currentBestProduct: 'Ledger Core',
        sector: 'Fintech',
      );
      expect(flat.returnPercent, closeTo(0.0, 1e-9));

      final zeroIpoPrice = RecentIpo(
        company: 'Zero Basis',
        ticker: 'ZRO',
        ipoDate: DateTime.utc(2025, 2, 10),
        recentPrice: 12.0,
        ipoPrice: 0.0,
        currentBestProduct: 'Direct Listing',
        sector: 'Consumer',
      );
      expect(zeroIpoPrice.returnPercent, equals(0.0));
    });

    test('uses explicitReturnPercent when provided', () {
      final ipo = RecentIpo(
        company: 'Override Corp',
        ticker: 'OVR',
        ipoDate: DateTime.utc(2025, 4, 1),
        recentPrice: 50.0,
        ipoPrice: 40.0,
        currentBestProduct: 'Edge API',
        sector: 'Cloud',
        explicitReturnPercent: 27.35,
      );
      expect(ipo.returnPercent, closeTo(27.35, 1e-9));
    });

    test(
        'compareDefault and sortDefault sort by normalized date DESC, return DESC, company ASC',
        () {
      final olderHighReturn = RecentIpo(
        company: 'Alpha Bio',
        ticker: 'ALPH',
        ipoDate: DateTime.utc(2025, 3, 1, 9, 30),
        recentPrice: 100.0,
        ipoPrice: 20.0, // +400%
        currentBestProduct: 'Gene Editor',
        sector: 'Biotech',
      );
      final sameDayLowerReturn = RecentIpo(
        company: 'Apex Cloud',
        ticker: 'APX',
        ipoDate: DateTime.utc(2025, 5, 15, 22, 45),
        recentPrice: 22.0,
        ipoPrice: 20.0, // +10%
        currentBestProduct: 'Cloud Mesh',
        sector: 'Cloud',
      );
      final sameDayHigherReturnZ = RecentIpo(
        company: 'Zeta Robotics',
        ticker: 'ZETA',
        ipoDate: DateTime.utc(2025, 5, 15, 8, 0),
        recentPrice: 30.0,
        ipoPrice: 20.0, // +50%
        currentBestProduct: 'Warehouse Bot',
        sector: 'Robotics',
      );
      final sameDaySameReturnBeta = RecentIpo(
        company: 'beta Labs',
        ticker: 'BETA',
        ipoDate: DateTime.utc(2025, 5, 15, 12, 0),
        recentPrice: 30.0,
        ipoPrice: 20.0, // +50%
        currentBestProduct: 'Model Studio',
        sector: 'AI',
      );
      final newestNegative = RecentIpo(
        company: 'Newest Energy',
        ticker: 'NWE',
        ipoDate: DateTime.utc(2025, 6, 1, 14, 0),
        recentPrice: 18.0,
        ipoPrice: 20.0, // -10%
        currentBestProduct: 'Grid Battery',
        sector: 'Energy',
      );

      final input = <RecentIpo>[
        olderHighReturn,
        sameDayLowerReturn,
        sameDayHigherReturnZ,
        sameDaySameReturnBeta,
        newestNegative,
      ];

      final sorted = RecentIpo.sortDefault(input);

      // Does not mutate original input list
      expect(input.first.ticker, equals('ALPH'));
      expect(
        sorted.map((e) => e.ticker).toList(),
        equals(<String>['NWE', 'BETA', 'ZETA', 'APX', 'ALPH']),
      );

      // Direct compareDefault checks
      expect(
        RecentIpo.compareDefault(newestNegative, sameDayHigherReturnZ),
        lessThan(0),
      );
      expect(
        RecentIpo.compareDefault(sameDaySameReturnBeta, sameDayHigherReturnZ),
        lessThan(0),
      );
      expect(
        RecentIpo.compareDefault(sameDayHigherReturnZ, sameDayLowerReturn),
        lessThan(0),
      );
      expect(
        RecentIpo.compareDefault(sameDayHigherReturnZ, sameDayHigherReturnZ),
        equals(0),
      );
    });

    test('fromJson parses snake_case and camelCase and toJson round-trips', () {
      final snakeJson = <String, dynamic>{
        'company': 'Figma',
        'ticker': 'FIG',
        'ipo_date': '2025-07-31',
        'recent_price': 66.0,
        'ipo_price': 33.0,
        'current_best_product': 'Figma Design & Dev Mode',
        'sector': 'Design Software',
      };
      final fromSnake = RecentIpo.fromJson(snakeJson);
      expect(fromSnake.company, equals('Figma'));
      expect(fromSnake.ticker, equals('FIG'));
      expect(fromSnake.ipoDate.year, equals(2025));
      expect(fromSnake.ipoDate.month, equals(7));
      expect(fromSnake.ipoDate.day, equals(31));
      expect(fromSnake.recentPrice, equals(66.0));
      expect(fromSnake.ipoPrice, equals(33.0));
      expect(fromSnake.explicitReturnPercent, isNull);
      expect(fromSnake.returnPercent, closeTo(100.0, 1e-9));
      expect(fromSnake.currentBestProduct, equals('Figma Design & Dev Mode'));
      expect(fromSnake.sector, equals('Design Software'));

      // Round-trip preserves computed mode (no explicit override injected)
      final roundTripSnake = RecentIpo.fromJson(fromSnake.toJson());
      expect(roundTripSnake, equals(fromSnake));
      expect(roundTripSnake.explicitReturnPercent, isNull);

      final camelJson = <String, dynamic>{
        'company': 'Circle Internet',
        'ticker': 'CRCL',
        'ipoDate': '2025-06-05T00:00:00.000Z',
        'recentPrice': 82.5,
        'ipoPrice': 31.0,
        'returnPercent': 166.13,
        'currentBestProduct': 'USDC Stablecoin Network',
        'sector': 'Fintech',
      };
      final fromCamel = RecentIpo.fromJson(camelJson);
      expect(fromCamel.company, equals('Circle Internet'));
      expect(fromCamel.ticker, equals('CRCL'));
      expect(fromCamel.ipoDate, equals(DateTime.utc(2025, 6, 5)));
      expect(fromCamel.recentPrice, equals(82.5));
      expect(fromCamel.ipoPrice, equals(31.0));
      expect(fromCamel.explicitReturnPercent, closeTo(166.13, 1e-9));
      expect(fromCamel.returnPercent, closeTo(166.13, 1e-9));
      expect(fromCamel.currentBestProduct, equals('USDC Stablecoin Network'));
      expect(fromCamel.sector, equals('Fintech'));

      final roundTripCamel = RecentIpo.fromJson(fromCamel.toJson());
      expect(roundTripCamel, equals(fromCamel));
      expect(roundTripCamel.hashCode, equals(fromCamel.hashCode));
    });
  });

  group('UpcomingIpo', () {
    test('defaults statusLabel to Pre-IPO and formats preIpoDisplay', () {
      const ipo = UpcomingIpo(
        company: 'Stripe',
        expectedWindow: 'H2 2026',
        valuationOrFilingSize: r'~$91.5B est.',
        currentBestProduct: 'Stripe Payments & Billing',
        sector: 'Fintech',
      );
      expect(ipo.statusLabel, equals('Pre-IPO'));
      expect(ipo.preIpoDisplay, equals(r'Pre-IPO · ~$91.5B est.'));
    });

    test('fromJson parses snake_case, camelCase, and valuation/filing aliases',
        () {
      final snake = UpcomingIpo.fromJson(<String, dynamic>{
        'company': 'Databricks',
        'expected_window': 'Q4 2026',
        'valuation_or_filing_size': r'$62B valuation',
        'current_best_product': 'Data Intelligence Platform',
        'sector': 'Data & AI',
        'status_label': 'Confidential S-1',
      });
      expect(snake.company, equals('Databricks'));
      expect(snake.expectedWindow, equals('Q4 2026'));
      expect(snake.valuationOrFilingSize, equals(r'$62B valuation'));
      expect(snake.currentBestProduct, equals('Data Intelligence Platform'));
      expect(snake.sector, equals('Data & AI'));
      expect(snake.statusLabel, equals('Confidential S-1'));
      expect(
        snake.preIpoDisplay,
        equals(r'Confidential S-1 · $62B valuation'),
      );

      final roundTrip = UpcomingIpo.fromJson(snake.toJson());
      expect(roundTrip, equals(snake));
      expect(roundTrip.hashCode, equals(snake.hashCode));

      final camelWithValuation = UpcomingIpo.fromJson(<String, dynamic>{
        'company': 'Canva',
        'expectedWindow': '2026',
        'valuation': r'$32B est.',
        'currentBestProduct': 'Canva Visual Suite',
        'sector': 'Design Software',
      });
      expect(camelWithValuation.valuationOrFilingSize, equals(r'$32B est.'));
      expect(camelWithValuation.statusLabel, equals('Pre-IPO'));

      final withFilingSize = UpcomingIpo.fromJson(<String, dynamic>{
        'company': 'Klarna',
        'expected_window': 'Q2 2026',
        'filing_size': r'$1B+ filing',
        'current_best_product': 'Flexible Payments Network',
        'sector': 'Fintech',
      });
      expect(withFilingSize.valuationOrFilingSize, equals(r'$1B+ filing'));
    });
  });

  group('RefreshUnit, RefreshPreset & RefreshConfig', () {
    test('RefreshUnit labels, multipliers, and storage serialization', () {
      expect(RefreshUnit.seconds.displayLabel, equals('Seconds'));
      expect(RefreshUnit.minutes.displayLabel, equals('Minutes'));
      expect(RefreshUnit.hours.displayLabel, equals('Hours'));

      expect(RefreshUnit.seconds.shortLabel, equals('s'));
      expect(RefreshUnit.minutes.shortLabel, equals('m'));
      expect(RefreshUnit.hours.shortLabel, equals('h'));

      expect(RefreshUnit.seconds.multiplierSeconds, equals(1));
      expect(RefreshUnit.minutes.multiplierSeconds, equals(60));
      expect(RefreshUnit.hours.multiplierSeconds, equals(3600));

      for (final unit in RefreshUnit.values) {
        expect(
          RefreshUnit.fromStorageString(unit.toStorageString()),
          equals(unit),
        );
      }
      expect(
        RefreshUnit.fromStorageString('unknown'),
        equals(RefreshUnit.minutes),
      );
      expect(
        RefreshUnit.fromStorageString(null, fallback: RefreshUnit.seconds),
        equals(RefreshUnit.seconds),
      );
    });

    test('RefreshPreset.defaults includes 30s, 1m, 5m, 15m, 1h', () {
      expect(
        RefreshPreset.defaults.map((p) => p.label).toList(),
        equals(<String>['30s', '1m', '5m', '15m', '1h']),
      );
      expect(RefreshPreset.defaults[0].value, equals(30));
      expect(RefreshPreset.defaults[0].unit, equals(RefreshUnit.seconds));
      expect(RefreshPreset.defaults[4].value, equals(1));
      expect(RefreshPreset.defaults[4].unit, equals(RefreshUnit.hours));
    });

    test('RefreshConfig.clamped enforces >= 10 seconds minimum across units',
        () {
      expect(RefreshConfig.minIntervalSeconds, equals(10));

      final clampedZeroSec = RefreshConfig.clamped(
        intervalValue: 0,
        unit: RefreshUnit.seconds,
      );
      expect(clampedZeroSec.intervalValue, equals(10));
      expect(clampedZeroSec.totalSeconds, equals(10));
      expect(clampedZeroSec.duration, equals(const Duration(seconds: 10)));
      expect(clampedZeroSec.isAtMinimum, isTrue);

      final clampedNegativeSec = RefreshConfig.clamped(
        intervalValue: -5,
        unit: RefreshUnit.seconds,
      );
      expect(clampedNegativeSec.intervalValue, equals(10));
      expect(clampedNegativeSec.totalSeconds, equals(10));

      final clampedNineSec = RefreshConfig.clamped(
        intervalValue: 9,
        unit: RefreshUnit.seconds,
      );
      expect(clampedNineSec.intervalValue, equals(10));
      expect(clampedNineSec.isAtMinimum, isTrue);

      final elevenSec = RefreshConfig.clamped(
        intervalValue: 11,
        unit: RefreshUnit.seconds,
      );
      expect(elevenSec.intervalValue, equals(11));
      expect(elevenSec.isAtMinimum, isFalse);

      final clampedZeroMin = RefreshConfig.clamped(
        intervalValue: 0,
        unit: RefreshUnit.minutes,
      );
      expect(clampedZeroMin.intervalValue, equals(1));
      expect(clampedZeroMin.totalSeconds, equals(60));
      expect(clampedZeroMin.duration, equals(const Duration(minutes: 1)));
      expect(clampedZeroMin.isAtMinimum, isFalse);

      final clampedZeroHour = RefreshConfig.clamped(
        intervalValue: -3,
        unit: RefreshUnit.hours,
      );
      expect(clampedZeroHour.intervalValue, equals(1));
      expect(clampedZeroHour.totalSeconds, equals(3600));
      expect(clampedZeroHour.duration, equals(const Duration(hours: 1)));
    });

    test('increment, decrement, copyWith, and equality respect minimum 10s',
        () {
      final atMin = RefreshConfig.clamped(
        intervalValue: 10,
        unit: RefreshUnit.seconds,
        autoRefreshEnabled: true,
      );
      expect(atMin.decrement(), equals(atMin));
      expect(atMin.decrement().totalSeconds, equals(10));

      final steppedUp = atMin.increment();
      expect(steppedUp.intervalValue, equals(11));
      expect(steppedUp.totalSeconds, equals(11));
      expect(steppedUp.decrement(), equals(atMin));

      final fiveMin = RefreshConfig.clamped(
        intervalValue: 5,
        unit: RefreshUnit.minutes,
        autoRefreshEnabled: true,
      );
      expect(fiveMin.decrement().intervalValue, equals(4));
      expect(fiveMin.increment().intervalValue, equals(6));

      final oneMin = RefreshConfig.clamped(
        intervalValue: 1,
        unit: RefreshUnit.minutes,
      );
      expect(oneMin.decrement().intervalValue, equals(1));
      expect(oneMin.decrement().unit, equals(RefreshUnit.minutes));

      // Switching unit from 5m to seconds clamps 5 -> 10 seconds
      final switchedToSec = fiveMin.copyWith(unit: RefreshUnit.seconds);
      expect(switchedToSec.unit, equals(RefreshUnit.seconds));
      expect(switchedToSec.intervalValue, equals(10));
      expect(switchedToSec.totalSeconds, equals(10));

      final toggled = fiveMin.copyWith(autoRefreshEnabled: false);
      expect(toggled.autoRefreshEnabled, isFalse);
      expect(toggled, isNot(equals(fiveMin)));
      expect(
        toggled.copyWith(autoRefreshEnabled: true).hashCode,
        equals(fiveMin.hashCode),
      );
    });
  });

  group('DataSourceConfig', () {
    test('validates live endpoint URLs accurately and supports copyWith/==',
        () {
      expect(
        DataSourceConfig.defaultApkDownloadUrl,
        equals('downloads/ipo-radar-monitor-latest.apk'),
      );

      const demoDefault = DataSourceConfig();
      expect(demoDefault.mode, equals(DataSourceMode.demo));
      expect(demoDefault.endpointUrl, isEmpty);
      expect(demoDefault.apiKey, isEmpty);
      expect(
        demoDefault.apkDownloadUrl,
        equals(DataSourceConfig.defaultApkDownloadUrl),
      );
      expect(demoDefault.hasValidLiveEndpoint, isFalse);

      expect(
        const DataSourceConfig(
          mode: DataSourceMode.live,
          endpointUrl: 'https://api.example.com/v1/ipos',
          apiKey: 'secret-token',
        ).hasValidLiveEndpoint,
        isTrue,
      );
      expect(
        const DataSourceConfig(
          mode: DataSourceMode.live,
          endpointUrl: 'http://localhost:8080/ipos',
        ).hasValidLiveEndpoint,
        isTrue,
      );
      expect(
        const DataSourceConfig(
          mode: DataSourceMode.live,
          endpointUrl: 'ftp://example.com/ipos',
        ).hasValidLiveEndpoint,
        isFalse,
      );
      expect(
        const DataSourceConfig(
          mode: DataSourceMode.live,
          endpointUrl: 'https://',
        ).hasValidLiveEndpoint,
        isFalse,
      );
      expect(
        const DataSourceConfig(
          mode: DataSourceMode.live,
          endpointUrl: 'not a valid url',
        ).hasValidLiveEndpoint,
        isFalse,
      );
      expect(
        const DataSourceConfig(
          mode: DataSourceMode.live,
          endpointUrl: 'https://example.com/path with space',
        ).hasValidLiveEndpoint,
        isFalse,
      );

      final updated = demoDefault.copyWith(
        mode: DataSourceMode.live,
        endpointUrl: 'https://api.example.com/ipos',
        apiKey: 'key-123',
        apkDownloadUrl: 'https://cdn.example.com/ipo-radar-latest.apk',
      );
      final same = const DataSourceConfig(
        mode: DataSourceMode.live,
        endpointUrl: 'https://api.example.com/ipos',
        apiKey: 'key-123',
        apkDownloadUrl: 'https://cdn.example.com/ipo-radar-latest.apk',
      );
      final differentApk = same.copyWith(
        apkDownloadUrl: 'downloads/other.apk',
      );
      expect(updated, equals(same));
      expect(updated.hashCode, equals(same.hashCode));
      expect(updated, isNot(equals(differentApk)));
      expect(
        updated.apkDownloadUrl,
        equals('https://cdn.example.com/ipo-radar-latest.apk'),
      );
      expect(updated.toString(), isNot(contains('key-123')));
    });
  });

  group('IpoSnapshot', () {
    test('always stores recentIpos sorted by default sort and unmodifiable',
        () {
      final fetched = DateTime.utc(2026, 1, 15, 10, 30);
      final snapshot = IpoSnapshot(
        recentIpos: <RecentIpo>[
          RecentIpo(
            company: 'Older Inc',
            ticker: 'OLD',
            ipoDate: DateTime.utc(2025, 1, 10),
            recentPrice: 80.0,
            ipoPrice: 20.0, // +300%
            currentBestProduct: 'Legacy Core',
            sector: 'Industrial',
          ),
          RecentIpo(
            company: 'SameDay Lower',
            ticker: 'SDL',
            ipoDate: DateTime.utc(2025, 9, 12),
            recentPrice: 25.0,
            ipoPrice: 20.0, // +25%
            currentBestProduct: 'Ops Tool',
            sector: 'SaaS',
          ),
          RecentIpo(
            company: 'SameDay Higher',
            ticker: 'SDH',
            ipoDate: DateTime.utc(2025, 9, 12),
            recentPrice: 40.0,
            ipoPrice: 20.0, // +100%
            currentBestProduct: 'AI Engine',
            sector: 'AI',
          ),
        ],
        upcomingIpos: const <UpcomingIpo>[
          UpcomingIpo(
            company: 'SpaceX Starlink',
            expectedWindow: '2026',
            valuationOrFilingSize: r'$150B+ est.',
            currentBestProduct: 'Low-Orbit Broadband',
            sector: 'Aerospace',
          ),
        ],
        fetchedAt: fetched,
        sourceLabel: 'Demo Dataset',
        isDemoData: true,
      );

      expect(
        snapshot.recentIpos.map((e) => e.ticker).toList(),
        equals(<String>['SDH', 'SDL', 'OLD']),
      );
      expect(snapshot.upcomingIpos.length, equals(1));
      expect(snapshot.fetchedAt, equals(fetched));
      expect(snapshot.sourceLabel, equals('Demo Dataset'));
      expect(snapshot.isDemoData, isTrue);

      expect(
        () => snapshot.recentIpos.clear(),
        throwsUnsupportedError,
      );
      expect(
        () => snapshot.upcomingIpos.clear(),
        throwsUnsupportedError,
      );
    });

    test('fromJson parses both snake_case and camelCase payloads and sorts',
        () {
      final snakeSnapshot = IpoSnapshot.fromJson(
        <String, dynamic>{
          'fetched_at': '2026-02-01T12:00:00.000Z',
          'recent_ipos': <Map<String, dynamic>>[
            <String, dynamic>{
              'company': 'First Earlier',
              'ticker': 'EARL',
              'ipo_date': '2025-04-01',
              'recent_price': 30.0,
              'ipo_price': 20.0,
              'current_best_product': 'Prod A',
              'sector': 'Tech',
            },
            <String, dynamic>{
              'company': 'Second Newer',
              'ticker': 'NEW',
              'ipo_date': '2025-08-15',
              'recent_price': 22.0,
              'ipo_price': 20.0,
              'current_best_product': 'Prod B',
              'sector': 'Tech',
            },
          ],
          'upcoming_ipos': <Map<String, dynamic>>[
            <String, dynamic>{
              'company': 'Future AI',
              'expected_window': 'Q3 2026',
              'valuation_or_filing_size': r'$12B est.',
              'current_best_product': 'Reasoning Engine',
              'sector': 'AI',
            },
          ],
        },
        sourceLabel: 'Live Endpoint',
        isDemoData: false,
      );

      expect(snakeSnapshot.sourceLabel, equals('Live Endpoint'));
      expect(snakeSnapshot.isDemoData, isFalse);
      expect(snakeSnapshot.fetchedAt, equals(DateTime.utc(2026, 2, 1, 12)));
      expect(
        snakeSnapshot.recentIpos.map((e) => e.ticker).toList(),
        equals(<String>['NEW', 'EARL']),
      );
      expect(snakeSnapshot.upcomingIpos.single.company, equals('Future AI'));

      final camelSnapshot = IpoSnapshot.fromJson(
        <String, dynamic>{
          'fetchedAt': '2026-02-02T08:00:00.000Z',
          'recentIpos': <Map<String, dynamic>>[
            <String, dynamic>{
              'company': 'Same Date Low',
              'ticker': 'LOW',
              'ipoDate': '2025-10-10',
              'recentPrice': 18.0,
              'ipoPrice': 20.0,
              'currentBestProduct': 'Widget Low',
              'sector': 'Hardware',
            },
            <String, dynamic>{
              'company': 'Same Date High',
              'ticker': 'HIGH',
              'ipoDate': '2025-10-10',
              'recentPrice': 28.0,
              'ipoPrice': 20.0,
              'currentBestProduct': 'Widget High',
              'sector': 'Hardware',
            },
          ],
          'upcomingIpos': <Map<String, dynamic>>[
            <String, dynamic>{
              'company': 'NextGen Bio',
              'expectedWindow': 'H1 2027',
              'valuationOrFilingSize': r'$4.5B est.',
              'currentBestProduct': 'Cell Therapy',
              'sector': 'Biotech',
            },
          ],
        },
        sourceLabel: 'Custom API',
        isDemoData: false,
      );

      expect(
        camelSnapshot.recentIpos.map((e) => e.ticker).toList(),
        equals(<String>['HIGH', 'LOW']),
      );
      expect(camelSnapshot.upcomingIpos.single.company, equals('NextGen Bio'));
      expect(camelSnapshot.fetchedAt, equals(DateTime.utc(2026, 2, 2, 8)));

      final roundTrip = IpoSnapshot.fromJson(
        camelSnapshot.toJson(),
        sourceLabel: camelSnapshot.sourceLabel,
        isDemoData: camelSnapshot.isDemoData,
      );
      expect(roundTrip, equals(camelSnapshot));
    });
  });
}
