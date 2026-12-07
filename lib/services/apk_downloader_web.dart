import 'package:web/web.dart' as web;

import 'apk_downloader.dart';

class _WebApkDownloader implements ApkDownloader {
  const _WebApkDownloader();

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

    final parsed = Uri.parse(validation.normalizedUrl);
    final resolvedUrl = parsed.hasScheme
        ? parsed.toString()
        : Uri.base.resolveUri(parsed).toString();

    final anchor = web.HTMLAnchorElement()
      ..href = resolvedUrl
      ..download = ApkDownloader.defaultFileName
      ..rel = 'noopener noreferrer'
      ..style.display = 'none';

    web.document.body?.appendChild(anchor);
    anchor.click();
    anchor.remove();

    return ApkDownloadResult(
      startedDownload: true,
      resolvedUrl: resolvedUrl,
      message: 'Download started: ${ApkDownloader.defaultFileName}',
    );
  }
}

/// Browser implementation that triggers a direct `.apk` file download via a
/// temporary `HTMLAnchorElement`.
ApkDownloader createPlatformApkDownloader() => const _WebApkDownloader();
