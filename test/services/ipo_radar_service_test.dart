import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ipo_radar_monitor/models/models.dart';
import 'package:ipo_radar_monitor/services/services.dart';

void main() {
  group('SeedData', () {
    test('provides clearly marked late-2026 demo snapshot with required entries',
        () {
      final fixedTime = DateTime.utc(2026, 12, 7, 12, 0);
      final snapshot = SeedData.createSnapshot(fetchedAt: fixedTime);

      expect(snapshot.isDemoData, isTrue);
      expect(snapshot.sourceLabel, equals('Demo / Seed Data'));
      expect(snapshot.fetchedAt, equals(fixedTime));

      // Required recently listed IPOs
      final recentByTicker = <String, RecentIpo>{
        for (final ipo in snapshot.recentIpos) ipo.ticker: ipo,
      };
      expect(recentByTicker.keys, containsAll(<String>[
        'ANT', // Anthropic
        'WWB', // Windward Bio
        'LYCA', // Lycia Therapeutics
        'CTY', // City Therapeutics
        'AMRO', // Amaero
        'IAM', // Iambic
      ]));
      expect(recentByTicker['ANT']!.company, equals('Anthropic'));
      expect(recentByTicker['ANT']!.sector, equals('Generative AI'));
      expect(recentByTicker['WWB']!.company, equals('Windward Bio'));
      expect(recentByTicker['WWB']!.sector, equals('Biotech'));
      expect(recentByTicker['LYCA']!.company, equals('Lycia Therapeutics'));
      expect(recentByTicker['LYCA']!.sector, equals('Biotech'));
      expect(recentByTicker['CTY']!.company, equals('City Therapeutics'));
      expect(recentByTicker['CTY']!.sector, equals('Biotech'));
      expect(recentByTicker['AMRO']!.company, equals('Amaero'));
      expect(recentByTicker['IAM']!.company, equals('Iambic'));
      expect(recentByTicker['IAM']!.sector, equals('Biotech'));

      // Every primary filter sector must have at least 1 recent IPO row
      const requiredSectors = <String>[
        'Generative AI',
        'Biotech',
        'Defense Tech',
        'AI Infrastructure',
        'Cybersecurity',
      ];
      final recentSectors = snapshot.recentIpos.map((e) => e.sector).toSet();
      expect(recentSectors, containsAll(requiredSectors));

      // Never set explicitReturnPercent in seed data; return % must be computed
      for (final ipo in snapshot.recentIpos) {
        expect(ipo.explicitReturnPercent, isNull);
        final expectedReturn =
            ((ipo.recentPrice - ipo.ipoPrice) / ipo.ipoPrice) * 100.0;
        expect(ipo.returnPercent, closeTo(expectedReturn, 1e-9));
      }

      // Must include at least 2 negative returns AND positive winners
      final negativeCount =
          snapshot.recentIpos.where((e) => e.returnPercent < 0).length;
      final positiveCount =
          snapshot.recentIpos.where((e) => e.returnPercent > 0).length;
      expect(negativeCount, greaterThanOrEqualTo(2));
      expect(positiveCount, greaterThanOrEqualTo(2));

      // Must include at least one pair sharing exact same ipoDate with
      // different return percentages, strictly ordered by return DESC
      final groupedByDate = <DateTime, List<RecentIpo>>{};
      for (final ipo in snapshot.recentIpos) {
        groupedByDate.putIfAbsent(ipo.normalizedIpoDate, () => <RecentIpo>[]).add(
              ipo,
            );
      }
      final sameDatePairsWithDiffReturn = groupedByDate.values.where((group) {
        if (group.length < 2) return false;
        final distinctReturns =
            group.map((e) => e.returnPercent.toStringAsFixed(4)).toSet();
        return distinctReturns.length >= 2;
      }).toList();
      expect(sameDatePairsWithDiffReturn, isNotEmpty);

      for (final group in sameDatePairsWithDiffReturn) {
        for (var i = 0; i < group.length - 1; i++) {
          expect(
            group[i].returnPercent,
            greaterThanOrEqualTo(group[i + 1].returnPercent),
          );
        }
      }

      // Overall list strictly adheres to RecentIpo.sortDefault
      expect(
        snapshot.recentIpos,
        equals(RecentIpo.sortDefault(snapshot.recentIpos)),
      );

      // Required upcoming IPO watchlist entries
      final upcomingByCompany = <String, UpcomingIpo>{
        for (final ipo in snapshot.upcomingIpos) ipo.company: ipo,
      };
      expect(upcomingByCompany.keys, containsAll(<String>[
        'OpenAI',
        'Databricks',
        'Anduril',
        'Canva',
        'Lambda',
      ]));
      expect(upcomingByCompany['OpenAI']!.sector, equals('Generative AI'));
      expect(upcomingByCompany['Databricks']!.sector, equals('AI Infrastructure'));
      expect(upcomingByCompany['Anduril']!.sector, equals('Defense Tech'));
      expect(upcomingByCompany['Canva']!.sector, equals('Generative AI'));
      expect(upcomingByCompany['Lambda']!.sector, equals('AI Infrastructure'));

      final upcomingSectors =
          snapshot.upcomingIpos.map((e) => e.sector).toSet();
      expect(upcomingSectors, containsAll(requiredSectors));

      for (final upcoming in snapshot.upcomingIpos) {
        expect(upcoming.statusLabel, equals('Pre-IPO'));
        expect(upcoming.expectedWindow, isNotEmpty);
        expect(upcoming.valuationOrFilingSize, isNotEmpty);
        expect(upcoming.currentBestProduct, isNotEmpty);
      }
    });
  });

  group('IpoRadarService', () {
    test('fetchSnapshot in demo mode returns sorted demo seed snapshot',
        () async {
      final fixedNow = DateTime.utc(2026, 12, 7, 15, 30);
      final service = IpoRadarService(
        client: MockClient((_) async {
          fail('Demo mode must not issue HTTP requests');
        }),
        clock: () => fixedNow,
      );

      final snapshot = await service.fetchSnapshot(DataSourceConfig.defaultConfig);

      expect(snapshot.isDemoData, isTrue);
      expect(snapshot.sourceLabel, equals('Demo / Seed Data'));
      expect(snapshot.fetchedAt, equals(fixedNow));
      expect(
        snapshot.recentIpos,
        equals(RecentIpo.sortDefault(snapshot.recentIpos)),
      );
      expect(snapshot.recentIpos, isNotEmpty);
      expect(snapshot.upcomingIpos, isNotEmpty);
    });

    test(
        'fetchSnapshot in live mode sends Accept header, Bearer token, parses snake_case, and enforces sortDefault',
        () async {
      late http.Request capturedRequest;
      final mockClient = MockClient((request) async {
        capturedRequest = request;
        return http.Response(
          jsonEncode(<String, dynamic>{
            'fetched_at': '2026-12-07T14:00:00.000Z',
            'recent_ipos': <Map<String, dynamic>>[
              <String, dynamic>{
                'company': 'Older Winner',
                'ticker': 'OLDW',
                'ipo_date': '2026-09-01',
                'recent_price': 100.0,
                'ipo_price': 20.0, // +400%
                'current_best_product': 'Legacy AI',
                'sector': 'Generative AI',
              },
              <String, dynamic>{
                'company': 'Same Day Lower',
                'ticker': 'SDL',
                'ipo_date': '2026-11-20',
                'recent_price': 22.0,
                'ipo_price': 20.0, // +10%
                'current_best_product': 'Cloud Guard',
                'sector': 'Cybersecurity',
              },
              <String, dynamic>{
                'company': 'Same Day Higher',
                'ticker': 'SDH',
                'ipo_date': '2026-11-20',
                'recent_price': 36.0,
                'ipo_price': 20.0, // +80%
                'current_best_product': 'Photon Chip',
                'sector': 'AI Infrastructure',
              },
            ],
            'upcoming_ipos': <Map<String, dynamic>>[
              <String, dynamic>{
                'company': 'OpenAI',
                'expected_window': 'Q1 2027',
                'valuation_or_filing_size': r'$157B Est. Valuation',
                'current_best_product': 'GPT-5 Suite',
                'sector': 'Generative AI',
              },
            ],
          }),
          200,
          headers: <String, String>{'content-type': 'application/json'},
        );
      });

      final service = IpoRadarService(client: mockClient);
      const config = DataSourceConfig(
        mode: DataSourceMode.live,
        endpointUrl: 'https://api.ipo-radar.example/v1/snapshot',
        apiKey: '  secret-live-token  ',
      );

      final snapshot = await service.fetchSnapshot(config);

      expect(capturedRequest.method, equals('GET'));
      expect(
        capturedRequest.url.toString(),
        equals('https://api.ipo-radar.example/v1/snapshot'),
      );
      expect(capturedRequest.headers['Accept'], equals('application/json'));
      expect(
        capturedRequest.headers['Authorization'],
        equals('Bearer secret-live-token'),
      );
      expect(snapshot.isDemoData, isFalse);
      expect(snapshot.sourceLabel, contains('api.ipo-radar.example'));
      expect(snapshot.fetchedAt, equals(DateTime.utc(2026, 12, 7, 14, 0)));
      expect(
        snapshot.recentIpos.map((e) => e.ticker).toList(),
        equals(<String>['SDH', 'SDL', 'OLDW']),
      );
      expect(snapshot.upcomingIpos.single.company, equals('OpenAI'));
    });

    test('fetchSnapshot in live mode omits Authorization header when apiKey blank and parses camelCase',
        () async {
      late http.Request capturedRequest;
      final mockClient = MockClient((request) async {
        capturedRequest = request;
        return http.Response(
          jsonEncode(<String, dynamic>{
            'recentIpos': <Map<String, dynamic>>[
              <String, dynamic>{
                'company': 'Camel Bio',
                'ticker': 'CMLB',
                'ipoDate': '2026-10-10',
                'recentPrice': 18.0,
                'ipoPrice': 20.0,
                'currentBestProduct': 'RNA Editor',
                'sector': 'Biotech',
              },
            ],
            'upcomingIpos': <Map<String, dynamic>>[
              <String, dynamic>{
                'company': 'Quantum Corp',
                'expectedWindow': 'H2 2027',
                'valuationOrFilingSize': r'$4B Est. Valuation',
                'currentBestProduct': 'Logical Qubit Array',
                'sector': 'Quantum Computing',
              },
            ],
          }),
          200,
        );
      });

      final clockNow = DateTime.utc(2026, 12, 7, 18, 0);
      final service = IpoRadarService(
        client: mockClient,
        clock: () => clockNow,
      );
      final snapshot = await service.fetchSnapshot(
        const DataSourceConfig(
          mode: DataSourceMode.live,
          endpointUrl: 'https://feeds.example.org/ipos.json',
          apiKey: '   ',
        ),
      );

      expect(capturedRequest.headers.containsKey('Authorization'), isFalse);
      expect(snapshot.fetchedAt, equals(clockNow));
      expect(snapshot.recentIpos.single.ticker, equals('CMLB'));
      expect(snapshot.recentIpos.single.returnPercent, closeTo(-10.0, 1e-9));
      expect(snapshot.upcomingIpos.single.sector, equals('Quantum Computing'));
    });

    test('fetchSnapshot throws typed IpoRadarException on invalid URL, HTTP errors, bad JSON, network error, and timeout',
        () async {
      final invalidUrlService = IpoRadarService(
        client: MockClient((_) async => http.Response('{}', 200)),
      );
      await expectLater(
        invalidUrlService.fetchSnapshot(
          const DataSourceConfig(
            mode: DataSourceMode.live,
            endpointUrl: 'not-a-url',
          ),
        ),
        throwsA(isA<IpoRadarException>()),
      );

      // HTTP 401 unauthorized
      final authFailService = IpoRadarService(
        client: MockClient((_) async => http.Response('Unauthorized', 401)),
      );
      await expectLater(
        authFailService.fetchSnapshot(
          const DataSourceConfig(
            mode: DataSourceMode.live,
            endpointUrl: 'https://api.example.com/ipos',
          ),
        ),
        throwsA(
          isA<IpoRadarException>().having((e) => e.statusCode, 'statusCode', 401),
        ),
      );

      // HTTP 500 server error
      final serverFailService = IpoRadarService(
        client: MockClient((_) async => http.Response('Internal Error', 500)),
      );
      await expectLater(
        serverFailService.fetchSnapshot(
          const DataSourceConfig(
            mode: DataSourceMode.live,
            endpointUrl: 'https://api.example.com/ipos',
          ),
        ),
        throwsA(
          isA<IpoRadarException>().having((e) => e.statusCode, 'statusCode', 500),
        ),
      );

      // Malformed JSON
      final badJsonService = IpoRadarService(
        client: MockClient((_) async => http.Response('{invalid json', 200)),
      );
      await expectLater(
        badJsonService.fetchSnapshot(
          const DataSourceConfig(
            mode: DataSourceMode.live,
            endpointUrl: 'https://api.example.com/ipos',
          ),
        ),
        throwsA(isA<IpoRadarException>()),
      );

      // Valid JSON object missing recognized IPO schema keys
      final wrongSchemaService = IpoRadarService(
        client: MockClient(
          (_) async => http.Response(jsonEncode(<String, dynamic>{'ok': true}), 200),
        ),
      );
      await expectLater(
        wrongSchemaService.fetchSnapshot(
          const DataSourceConfig(
            mode: DataSourceMode.live,
            endpointUrl: 'https://api.example.com/ipos',
          ),
        ),
        throwsA(isA<IpoRadarException>()),
      );

      // Non-list recent_ipos field
      final nonListFieldService = IpoRadarService(
        client: MockClient(
          (_) async => http.Response(
            jsonEncode(<String, dynamic>{'recent_ipos': 'not-a-list'}),
            200,
          ),
        ),
      );
      await expectLater(
        nonListFieldService.fetchSnapshot(
          const DataSourceConfig(
            mode: DataSourceMode.live,
            endpointUrl: 'https://api.example.com/ipos',
          ),
        ),
        throwsA(isA<IpoRadarException>()),
      );

      // Malformed ipo_date inside recent_ipos entry
      final badDateService = IpoRadarService(
        client: MockClient(
          (_) async => http.Response(
            jsonEncode(<String, dynamic>{
              'recent_ipos': <Map<String, dynamic>>[
                <String, dynamic>{
                  'company': 'Broken Date Inc',
                  'ticker': 'BRKD',
                  'ipo_date': 'not-a-date',
                  'recent_price': 20.0,
                  'ipo_price': 10.0,
                  'current_best_product': 'Clock',
                  'sector': 'Biotech',
                },
              ],
            }),
            200,
          ),
        ),
      );
      await expectLater(
        badDateService.fetchSnapshot(
          const DataSourceConfig(
            mode: DataSourceMode.live,
            endpointUrl: 'https://api.example.com/ipos',
          ),
        ),
        throwsA(isA<IpoRadarException>()),
      );

      // Network ClientException
      final networkFailService = IpoRadarService(
        client: MockClient(
          (_) async => throw http.ClientException('Connection refused'),
        ),
      );
      await expectLater(
        networkFailService.fetchSnapshot(
          const DataSourceConfig(
            mode: DataSourceMode.live,
            endpointUrl: 'https://api.example.com/ipos',
          ),
        ),
        throwsA(isA<IpoRadarException>()),
      );

      // Timeout
      final timeoutService = IpoRadarService(
        timeout: const Duration(milliseconds: 20),
        client: MockClient((_) async {
          await Future<void>.delayed(const Duration(milliseconds: 120));
          return http.Response('{}', 200);
        }),
      );
      await expectLater(
        timeoutService.fetchSnapshot(
          const DataSourceConfig(
            mode: DataSourceMode.live,
            endpointUrl: 'https://api.example.com/ipos',
          ),
        ),
        throwsA(isA<IpoRadarException>()),
      );
    });

    test('testConnection reports success counts and latency for demo and live, and graceful failure on error',
        () async {
      final liveSuccessService = IpoRadarService(
        client: MockClient((_) async {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'recent_ipos': <Map<String, dynamic>>[
                <String, dynamic>{
                  'company': 'Anthropic',
                  'ticker': 'ANT',
                  'ipo_date': '2026-11-18',
                  'recent_price': 112.4,
                  'ipo_price': 68.0,
                  'current_best_product': 'Claude',
                  'sector': 'Generative AI',
                },
              ],
              'upcoming_ipos': <Map<String, dynamic>>[
                <String, dynamic>{
                  'company': 'OpenAI',
                  'expected_window': 'Q1 2027',
                  'valuation_or_filing_size': r'$157B Est. Valuation',
                  'current_best_product': 'GPT-5',
                  'sector': 'Generative AI',
                },
                <String, dynamic>{
                  'company': 'Databricks',
                  'expected_window': 'Q1 2027',
                  'valuation_or_filing_size': r'$62B Est. Valuation',
                  'current_best_product': 'Lakehouse',
                  'sector': 'AI Infrastructure',
                },
              ],
            }),
            200,
          );
        }),
      );

      final demoResult = await liveSuccessService.testConnection(
        DataSourceConfig.defaultConfig,
      );
      expect(demoResult.success, isTrue);
      expect(demoResult.recentCount, greaterThan(0));
      expect(demoResult.upcomingCount, greaterThan(0));
      expect(demoResult.latency, greaterThanOrEqualTo(Duration.zero));

      final liveResult = await liveSuccessService.testConnection(
        const DataSourceConfig(
          mode: DataSourceMode.live,
          endpointUrl: 'https://api.example.com/v1/ipos',
        ),
      );
      expect(liveResult.success, isTrue);
      expect(liveResult.statusCode, equals(200));
      expect(liveResult.recentCount, equals(1));
      expect(liveResult.upcomingCount, equals(2));
      expect(liveResult.latency, greaterThanOrEqualTo(Duration.zero));

      final liveErrorService = IpoRadarService(
        client: MockClient((_) async => http.Response('Service down', 503)),
      );
      final errorResult = await liveErrorService.testConnection(
        const DataSourceConfig(
          mode: DataSourceMode.live,
          endpointUrl: 'https://api.example.com/v1/ipos',
        ),
      );
      expect(errorResult.success, isFalse);
      expect(errorResult.statusCode, equals(503));
      expect(errorResult.recentCount, equals(0));
      expect(errorResult.upcomingCount, equals(0));
      expect(errorResult.message, isNotEmpty);
    });
  });

  group('ApkDownloader (non-web stub)', () {
    test('resolves URL and returns graceful non-crashing result on non-web platforms',
        () async {
      final downloader = createApkDownloader();

      final defaultResult = await downloader.downloadLatestApk('');
      expect(defaultResult.startedDownload, isFalse);
      expect(
        defaultResult.resolvedUrl,
        equals(DataSourceConfig.defaultApkDownloadUrl),
      );
      expect(defaultResult.message, isNotEmpty);

      final customResult = await downloader.downloadLatestApk(
        '  https://downloads.example.com/ipo-radar-monitor-latest.apk  ',
      );
      expect(customResult.startedDownload, isFalse);
      expect(
        customResult.resolvedUrl,
        equals('https://downloads.example.com/ipo-radar-monitor-latest.apk'),
      );
      expect(customResult.message, contains('https://downloads.example.com/'));

      final unsafeResult = await downloader.downloadLatestApk(
        'javascript:alert(1)',
      );
      expect(unsafeResult.startedDownload, isFalse);
      expect(unsafeResult.message.toLowerCase(), contains('invalid'));
    });
  });
}
