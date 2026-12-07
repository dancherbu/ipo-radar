import 'apk_downloader.dart';

class _StubApkDownloader implements ApkDownloader {
  const _StubApkDownloader();

  @override
  Future<ApkDownloadResult> downloadLatestApk(String url) async {
    final validation = validateApkDownloadUrl(url);
    if (!validation.isValid) {
      return ApkDownloadResult(
        startedDownload: false,
        resolvedUrl: validation.normalizedUrl,
        message: validation.errorMessage ?? 'Invalid APK download URL.',
      );
    }

    return ApkDownloadResult(
      startedDownload: false,
      resolvedUrl: validation.normalizedUrl,
      message:
          'Open ${validation.normalizedUrl} in your browser to download the latest Android APK.',
    );
  }
}

/// Non-web implementation used on Android, desktop, and VM tests.
ApkDownloader createPlatformApkDownloader() => const _StubApkDownloader();
