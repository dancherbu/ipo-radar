import 'package:ipo_radar_monitor/models/models.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists user refresh interval settings, data source configuration, and
/// theme mode using [SharedPreferences].
class PreferencesService {
  static const String keyRefreshIntervalValue =
      'ipo_radar_refresh_interval_value';
  static const String keyRefreshUnit = 'ipo_radar_refresh_unit';
  static const String keyAutoRefreshEnabled = 'ipo_radar_auto_refresh_enabled';
  static const String keyDataSourceMode = 'ipo_radar_data_source_mode';
  static const String keyEndpointUrl = 'ipo_radar_endpoint_url';
  static const String keyApiKey = 'ipo_radar_api_key';
  static const String keyApkDownloadUrl = 'ipo_radar_apk_download_url';
  static const String keyIsDarkMode = 'ipo_radar_is_dark_mode';

  final SharedPreferences _prefs;

  const PreferencesService(this._prefs);

  /// Initializes a [PreferencesService] backed by [SharedPreferences.getInstance].
  static Future<PreferencesService> create() async {
    final prefs = await SharedPreferences.getInstance();
    return PreferencesService(prefs);
  }

  /// Persists [RefreshConfig] after clamping to enforce the >= 10-second floor.
  Future<void> saveRefreshConfig(RefreshConfig config) async {
    final clamped = RefreshConfig.clamped(
      intervalValue: config.intervalValue,
      unit: config.unit,
      autoRefreshEnabled: config.autoRefreshEnabled,
    );
    await Future.wait<bool>(<Future<bool>>[
      _prefs.setInt(keyRefreshIntervalValue, clamped.intervalValue),
      _prefs.setString(keyRefreshUnit, clamped.unit.toStorageString()),
      _prefs.setBool(keyAutoRefreshEnabled, clamped.autoRefreshEnabled),
    ]);
  }

  /// Loads persisted [RefreshConfig], ALWAYS clamping via [RefreshConfig.clamped]
  /// so legacy or corrupted values below 10 seconds never bypass the minimum floor.
  RefreshConfig loadRefreshConfig() {
    final rawValue = _readInt(keyRefreshIntervalValue);
    final rawUnit = _readString(keyRefreshUnit);
    final rawEnabled = _readBool(keyAutoRefreshEnabled);

    final unit = RefreshUnit.fromStorageString(
      rawUnit,
      fallback: RefreshConfig.defaultConfig.unit,
    );
    final intervalValue = rawValue ?? RefreshConfig.defaultConfig.intervalValue;
    final autoRefreshEnabled =
        rawEnabled ?? RefreshConfig.defaultConfig.autoRefreshEnabled;

    return RefreshConfig.clamped(
      intervalValue: intervalValue,
      unit: unit,
      autoRefreshEnabled: autoRefreshEnabled,
    );
  }

  /// Persists [DataSourceConfig], normalizing empty APK URLs to the default path.
  Future<void> saveDataSourceConfig(DataSourceConfig config) async {
    final trimmedEndpoint = config.endpointUrl.trim();
    final trimmedApiKey = config.apiKey.trim();
    final trimmedApkUrl = config.apkDownloadUrl.trim();
    final resolvedApkUrl = trimmedApkUrl.isEmpty
        ? DataSourceConfig.defaultApkDownloadUrl
        : trimmedApkUrl;

    await Future.wait<bool>(<Future<bool>>[
      _prefs.setString(keyDataSourceMode, config.mode.toStorageString()),
      _prefs.setString(keyEndpointUrl, trimmedEndpoint),
      _prefs.setString(keyApiKey, trimmedApiKey),
      _prefs.setString(keyApkDownloadUrl, resolvedApkUrl),
    ]);
  }

  /// Loads persisted [DataSourceConfig] with safe defaults.
  DataSourceConfig loadDataSourceConfig() {
    final mode = DataSourceMode.fromStorageString(
      _readString(keyDataSourceMode),
      fallback: DataSourceConfig.defaultConfig.mode,
    );
    final endpointUrl = _readString(keyEndpointUrl)?.trim() ?? '';
    final apiKey = _readString(keyApiKey)?.trim() ?? '';
    final storedApkUrl = _readString(keyApkDownloadUrl)?.trim() ?? '';
    final apkDownloadUrl = storedApkUrl.isEmpty
        ? DataSourceConfig.defaultApkDownloadUrl
        : storedApkUrl;

    return DataSourceConfig(
      mode: mode,
      endpointUrl: endpointUrl,
      apiKey: apiKey,
      apkDownloadUrl: apkDownloadUrl,
    );
  }

  /// Persists Dark Mode preference.
  Future<void> saveIsDarkMode(bool isDarkMode) async {
    await _prefs.setBool(keyIsDarkMode, isDarkMode);
  }

  /// Loads Dark Mode preference, defaulting to `true` for the Dark Mode
  /// financial terminal aesthetic.
  bool loadIsDarkMode() {
    return _readBool(keyIsDarkMode) ?? true;
  }

  int? _readInt(String key) {
    final raw = _prefs.get(key);
    if (raw is int) return raw;
    if (raw is double) return raw.round();
    if (raw is String) return int.tryParse(raw.trim());
    return null;
  }

  bool? _readBool(String key) {
    final raw = _prefs.get(key);
    if (raw is bool) return raw;
    if (raw is String) {
      final lower = raw.trim().toLowerCase();
      if (lower == 'true') return true;
      if (lower == 'false') return false;
    }
    return null;
  }

  String? _readString(String key) {
    final raw = _prefs.get(key);
    if (raw is String) return raw;
    return raw?.toString();
  }
}
