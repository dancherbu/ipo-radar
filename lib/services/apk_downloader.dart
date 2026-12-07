import 'package:ipo_radar_monitor/models/models.dart';

import 'apk_downloader_stub.dart'
    if (dart.library.js_interop) 'apk_downloader_web.dart' as impl;

/// Result of attempting to download or resolve the latest Android APK binary.
class ApkDownloadResult {
  final bool startedDownload;
  final String resolvedUrl;
  final String message;

  const ApkDownloadResult({
    required this.startedDownload,
    required this.resolvedUrl,
    required this.message,
  });

  @override
  String toString() {
    return 'ApkDownloadResult(startedDownload: $startedDownload, '
        'resolvedUrl: $resolvedUrl, message: $message)';
  }
}

/// Platform-abstracted Android APK download trigger.
abstract class ApkDownloader {
  static const String defaultFileName = 'ipo-radar-monitor-latest.apk';

  Future<ApkDownloadResult> downloadLatestApk(String url);
}

/// Validates and normalizes an APK download URL (relative or HTTP/HTTPS).
///
/// Blank URLs default to [DataSourceConfig.defaultApkDownloadUrl].
/// Rejects unsupported schemes such as `javascript:` or `data:`.
({bool isValid, String normalizedUrl, String? errorMessage})
    validateApkDownloadUrl(String rawUrl) {
  final trimmed = rawUrl.trim();
  final candidate =
      trimmed.isEmpty ? DataSourceConfig.defaultApkDownloadUrl : trimmed;

  if (RegExp(r'\s').hasMatch(candidate)) {
    return (
      isValid: false,
      normalizedUrl: candidate,
      errorMessage: 'Invalid APK download URL: URL must not contain whitespace.',
    );
  }

  final uri = Uri.tryParse(candidate);
  if (uri == null) {
    return (
      isValid: false,
      normalizedUrl: candidate,
      errorMessage: 'Invalid APK download URL format.',
    );
  }

  if (uri.hasScheme) {
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') {
      return (
        isValid: false,
        normalizedUrl: candidate,
        errorMessage:
            'Invalid APK download URL scheme "$scheme": use http://, https://, or a relative path.',
      );
    }
    if (!uri.hasAuthority || uri.host.trim().isEmpty) {
      return (
        isValid: false,
        normalizedUrl: candidate,
        errorMessage: 'Invalid APK download URL: missing host.',
      );
    }
  } else if (candidate.startsWith('//')) {
    return (
      isValid: false,
      normalizedUrl: candidate,
      errorMessage:
          'Invalid APK download URL: specify an explicit http:// or https:// scheme.',
    );
  }

  return (
    isValid: true,
    normalizedUrl: candidate,
    errorMessage: null,
  );
}

/// Creates the platform-specific [ApkDownloader] (browser anchor download on
/// Web, safe non-crashing URL resolver on Android/VM).
ApkDownloader createApkDownloader() => impl.createPlatformApkDownloader();
