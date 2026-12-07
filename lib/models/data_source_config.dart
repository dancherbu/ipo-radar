/// Active data source mode for IPO Radar Monitor.
enum DataSourceMode {
  demo,
  live;

  String get displayLabel {
    switch (this) {
      case DataSourceMode.demo:
        return 'Demo Mode';
      case DataSourceMode.live:
        return 'Live API';
    }
  }

  String toStorageString() => name;

  static DataSourceMode fromStorageString(
    String? value, {
    DataSourceMode fallback = DataSourceMode.demo,
  }) {
    if (value == null) return fallback;
    switch (value.trim().toLowerCase()) {
      case 'live':
        return DataSourceMode.live;
      case 'demo':
        return DataSourceMode.demo;
      default:
        return fallback;
    }
  }
}

/// Configuration for IPO data loading and Android APK distribution download.
class DataSourceConfig {
  static const String defaultApkDownloadUrl =
      'downloads/ipo-radar-monitor-latest.apk';

  static const DataSourceConfig defaultConfig = DataSourceConfig();

  final DataSourceMode mode;
  final String endpointUrl;
  final String apiKey;
  final String apkDownloadUrl;

  const DataSourceConfig({
    this.mode = DataSourceMode.demo,
    this.endpointUrl = '',
    this.apiKey = '',
    this.apkDownloadUrl = defaultApkDownloadUrl,
  });

  /// Returns true when [endpointUrl] is a well-formed HTTP or HTTPS URL with
  /// a non-empty host and no embedded whitespace.
  bool get hasValidLiveEndpoint {
    final trimmed = endpointUrl.trim();
    if (trimmed.isEmpty || RegExp(r'\s').hasMatch(trimmed)) {
      return false;
    }
    final uri = Uri.tryParse(trimmed);
    if (uri == null) return false;
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') {
      return false;
    }
    return uri.hasAuthority && uri.host.trim().isNotEmpty;
  }

  /// True when live mode is selected and [hasValidLiveEndpoint] holds.
  bool get isLiveActive => mode == DataSourceMode.live && hasValidLiveEndpoint;

  DataSourceConfig copyWith({
    DataSourceMode? mode,
    String? endpointUrl,
    String? apiKey,
    String? apkDownloadUrl,
  }) {
    return DataSourceConfig(
      mode: mode ?? this.mode,
      endpointUrl: endpointUrl ?? this.endpointUrl,
      apiKey: apiKey ?? this.apiKey,
      apkDownloadUrl: apkDownloadUrl ?? this.apkDownloadUrl,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is DataSourceConfig &&
        other.mode == mode &&
        other.endpointUrl == endpointUrl &&
        other.apiKey == apiKey &&
        other.apkDownloadUrl == apkDownloadUrl;
  }

  @override
  int get hashCode => Object.hash(mode, endpointUrl, apiKey, apkDownloadUrl);

  @override
  String toString() {
    final redactedKey = apiKey.isEmpty ? '<empty>' : '<redacted>';
    return 'DataSourceConfig(mode: ${mode.name}, endpointUrl: $endpointUrl, '
        'apiKey: $redactedKey, apkDownloadUrl: $apkDownloadUrl)';
  }
}
