import 'package:flutter_test/flutter_test.dart';
import 'package:ipo_radar_monitor/models/models.dart';
import 'package:ipo_radar_monitor/services/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('PreferencesService', () {
    test('returns expected defaults when storage is empty', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await PreferencesService.create();

      expect(prefs.loadRefreshConfig(), equals(RefreshConfig.defaultConfig));
      expect(
        prefs.loadDataSourceConfig(),
        equals(DataSourceConfig.defaultConfig),
      );
      expect(prefs.loadIsDarkMode(), isTrue);
    });

    test('saves and loads RefreshConfig across all units and autoRefresh flag',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await PreferencesService.create();

      final customSeconds = RefreshConfig.clamped(
        intervalValue: 45,
        unit: RefreshUnit.seconds,
        autoRefreshEnabled: false,
      );
      await prefs.saveRefreshConfig(customSeconds);
      expect(prefs.loadRefreshConfig(), equals(customSeconds));

      final customHours = RefreshConfig.clamped(
        intervalValue: 2,
        unit: RefreshUnit.hours,
        autoRefreshEnabled: true,
      );
      await prefs.saveRefreshConfig(customHours);
      expect(prefs.loadRefreshConfig(), equals(customHours));
    });

    test('always clamps corrupted or sub-10s persisted values on load',
        () async {
      // Corrupted 3 seconds value in SharedPreferences
      SharedPreferences.setMockInitialValues(<String, Object>{
        PreferencesService.keyRefreshIntervalValue: 3,
        PreferencesService.keyRefreshUnit: 'seconds',
        PreferencesService.keyAutoRefreshEnabled: true,
      });
      var prefs = await PreferencesService.create();
      var loaded = prefs.loadRefreshConfig();
      expect(loaded.unit, equals(RefreshUnit.seconds));
      expect(loaded.intervalValue, equals(10));
      expect(loaded.totalSeconds, equals(10));
      expect(loaded.autoRefreshEnabled, isTrue);

      // Negative interval value in minutes -> clamped to 1m (60s)
      SharedPreferences.setMockInitialValues(<String, Object>{
        PreferencesService.keyRefreshIntervalValue: -12,
        PreferencesService.keyRefreshUnit: 'minutes',
        PreferencesService.keyAutoRefreshEnabled: false,
      });
      prefs = await PreferencesService.create();
      loaded = prefs.loadRefreshConfig();
      expect(loaded.unit, equals(RefreshUnit.minutes));
      expect(loaded.intervalValue, equals(1));
      expect(loaded.totalSeconds, equals(60));
      expect(loaded.autoRefreshEnabled, isFalse);

      // Zero value with unknown unit -> falls back to minutes & clamps to 1m
      SharedPreferences.setMockInitialValues(<String, Object>{
        PreferencesService.keyRefreshIntervalValue: 0,
        PreferencesService.keyRefreshUnit: 'nanoseconds',
      });
      prefs = await PreferencesService.create();
      loaded = prefs.loadRefreshConfig();
      expect(loaded.unit, equals(RefreshUnit.minutes));
      expect(loaded.intervalValue, equals(1));
      expect(loaded.totalSeconds, greaterThanOrEqualTo(10));
    });

    test('saves and loads DataSourceConfig including default APK URL fallback',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await PreferencesService.create();

      const liveConfig = DataSourceConfig(
        mode: DataSourceMode.live,
        endpointUrl: 'https://api.example.com/v1/ipo-radar',
        apiKey: 'bearer-xyz-987',
        apkDownloadUrl: 'https://releases.example.com/app-release.apk',
      );
      await prefs.saveDataSourceConfig(liveConfig);
      expect(prefs.loadDataSourceConfig(), equals(liveConfig));

      // Blank APK URL falls back to DataSourceConfig.defaultApkDownloadUrl
      await prefs.saveDataSourceConfig(
        liveConfig.copyWith(apkDownloadUrl: '   '),
      );
      expect(
        prefs.loadDataSourceConfig().apkDownloadUrl,
        equals(DataSourceConfig.defaultApkDownloadUrl),
      );
    });

    test('saves and loads isDarkMode toggle cleanly', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await PreferencesService.create();

      expect(prefs.loadIsDarkMode(), isTrue);

      await prefs.saveIsDarkMode(false);
      expect(prefs.loadIsDarkMode(), isFalse);

      await prefs.saveIsDarkMode(true);
      expect(prefs.loadIsDarkMode(), isTrue);
    });
  });
}
