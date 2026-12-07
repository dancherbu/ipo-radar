import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:ipo_radar_monitor/models/models.dart';

import 'seed_data.dart';

/// Typed exception raised by [IpoRadarService] when loading or validating IPO
/// snapshot data fails.
class IpoRadarException implements Exception {
  final String message;
  final int? statusCode;
  final Object? cause;

  const IpoRadarException(
    this.message, {
    this.statusCode,
    this.cause,
  });

  @override
  String toString() {
    if (statusCode != null) {
      return 'IpoRadarException(HTTP $statusCode): $message';
    }
    return 'IpoRadarException: $message';
  }
}

/// Diagnostic result returned by [IpoRadarService.testConnection] for the
/// Settings modal.
class ConnectionTestResult {
  final bool success;
  final String message;
  final int? statusCode;
  final int recentCount;
  final int upcomingCount;
  final Duration latency;

  const ConnectionTestResult({
    required this.success,
    required this.message,
    this.statusCode,
    this.recentCount = 0,
    this.upcomingCount = 0,
    required this.latency,
  });

  @override
  String toString() {
    return 'ConnectionTestResult(success: $success, statusCode: $statusCode, '
        'recentCount: $recentCount, upcomingCount: $upcomingCount, '
        'latency: ${latency.inMilliseconds}ms, message: $message)';
  }
}

/// Repository service responsible for fetching [IpoSnapshot] data from either
/// local demo/seed data or a configured live JSON REST endpoint.
class IpoRadarService {
  final http.Client _client;
  final bool _ownsClient;
  final Duration _timeout;
  final DateTime Function() _clock;

  IpoRadarService({
    http.Client? client,
    this._timeout = const Duration(seconds: 15),
    DateTime Function()? clock,
  })  : _client = client ?? http.Client(),
        _ownsClient = client == null,
        _clock = clock ?? DateTime.now;

  /// Fetches an [IpoSnapshot] using the selected [DataSourceMode].
  ///
  /// - In [DataSourceMode.demo], returns the late-2026 seed dataset sorted via
  ///   [RecentIpo.sortDefault].
  /// - In [DataSourceMode.live], validates [config.hasValidLiveEndpoint],
  ///   performs an HTTP GET request with `Accept: application/json` and optional
  ///   `Authorization: Bearer <token>`, parses JSON, and guarantees strict
  ///   [RecentIpo.sortDefault] ordering.
  Future<IpoSnapshot> fetchSnapshot(DataSourceConfig config) async {
    if (config.mode == DataSourceMode.demo) {
      return SeedData.createSnapshot(fetchedAt: _clock().toUtc());
    }
    final result = await _fetchLiveWithStatus(config);
    return result.snapshot;
  }

  /// Tests connectivity and schema parsing for [config] and measures latency.
  Future<ConnectionTestResult> testConnection(DataSourceConfig config) async {
    final stopwatch = Stopwatch()..start();

    if (config.mode == DataSourceMode.demo) {
      final snapshot = SeedData.createSnapshot(fetchedAt: _clock().toUtc());
      stopwatch.stop();
      return ConnectionTestResult(
        success: true,
        message: 'Demo / Seed Data ready (${snapshot.recentIpos.length} recent, '
            '${snapshot.upcomingIpos.length} upcoming IPOs).',
        statusCode: 200,
        recentCount: snapshot.recentIpos.length,
        upcomingCount: snapshot.upcomingIpos.length,
        latency: stopwatch.elapsed,
      );
    }

    try {
      final result = await _fetchLiveWithStatus(config);
      stopwatch.stop();
      final recentCount = result.snapshot.recentIpos.length;
      final upcomingCount = result.snapshot.upcomingIpos.length;
      return ConnectionTestResult(
        success: true,
        message: 'Connected (HTTP ${result.statusCode}) · '
            '$recentCount recent, $upcomingCount upcoming '
            '(${stopwatch.elapsedMilliseconds}ms)',
        statusCode: result.statusCode,
        recentCount: recentCount,
        upcomingCount: upcomingCount,
        latency: stopwatch.elapsed,
      );
    } on IpoRadarException catch (e) {
      stopwatch.stop();
      return ConnectionTestResult(
        success: false,
        message: e.message,
        statusCode: e.statusCode,
        recentCount: 0,
        upcomingCount: 0,
        latency: stopwatch.elapsed,
      );
    } catch (e) {
      stopwatch.stop();
      return ConnectionTestResult(
        success: false,
        message: 'Unexpected connection test failure: $e',
        recentCount: 0,
        upcomingCount: 0,
        latency: stopwatch.elapsed,
      );
    }
  }

  Future<({IpoSnapshot snapshot, int statusCode})> _fetchLiveWithStatus(
    DataSourceConfig config,
  ) async {
    if (!config.hasValidLiveEndpoint) {
      throw const IpoRadarException(
        'Invalid live API endpoint URL. Enter a valid http:// or https:// URL.',
      );
    }

    final uri = Uri.parse(config.endpointUrl.trim());
    final trimmedApiKey = config.apiKey.trim();
    final headers = <String, String>{
      'Accept': 'application/json',
      if (trimmedApiKey.isNotEmpty) 'Authorization': 'Bearer $trimmedApiKey',
    };

    final http.Response response;
    try {
      response = await _client.get(uri, headers: headers).timeout(_timeout);
    } on TimeoutException catch (e) {
      throw IpoRadarException(
        'Request timed out after ${_timeout.inSeconds}s while contacting ${uri.host}.',
        cause: e,
      );
    } on http.ClientException catch (e) {
      throw IpoRadarException(
        'Network error contacting ${uri.host}: ${e.message}',
        cause: e,
      );
    } catch (e) {
      throw IpoRadarException(
        'Failed to contact live endpoint ${uri.host}: $e',
        cause: e,
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw IpoRadarException(
        _describeHttpError(response.statusCode, uri.host),
        statusCode: response.statusCode,
      );
    }

    final dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException catch (e) {
      throw IpoRadarException(
        'Live endpoint returned malformed JSON: ${e.message}',
        statusCode: response.statusCode,
        cause: e,
      );
    }

    if (decoded is! Map) {
      throw IpoRadarException(
        'Live endpoint must return a JSON object containing recent_ipos/upcoming_ipos.',
        statusCode: response.statusCode,
      );
    }

    final payload = Map<String, dynamic>.from(decoded);
    final hasRecognizedKeys = payload.containsKey('recent_ipos') ||
        payload.containsKey('recentIpos') ||
        payload.containsKey('upcoming_ipos') ||
        payload.containsKey('upcomingIpos');
    if (!hasRecognizedKeys) {
      throw IpoRadarException(
        'Live JSON payload is missing expected IPO keys (recent_ipos / upcoming_ipos).',
        statusCode: response.statusCode,
      );
    }

    final rawRecent = payload['recent_ipos'] ?? payload['recentIpos'];
    final rawUpcoming = payload['upcoming_ipos'] ?? payload['upcomingIpos'];
    if (rawRecent != null && rawRecent is! List) {
      throw IpoRadarException(
        'Field recent_ipos must be a JSON array.',
        statusCode: response.statusCode,
      );
    }
    if (rawUpcoming != null && rawUpcoming is! List) {
      throw IpoRadarException(
        'Field upcoming_ipos must be a JSON array.',
        statusCode: response.statusCode,
      );
    }

    final rawFetchedAt = payload['fetched_at'] ?? payload['fetchedAt'];
    final hasValidPayloadTimestamp = rawFetchedAt is String &&
        rawFetchedAt.trim().isNotEmpty &&
        DateTime.tryParse(rawFetchedAt.trim()) != null;

    try {
      final snapshot = IpoSnapshot.fromJson(
        payload,
        sourceLabel: 'Live API (${uri.host})',
        isDemoData: false,
        fetchedAt: hasValidPayloadTimestamp ? null : _clock().toUtc(),
      );
      // IpoSnapshot constructor guarantees RecentIpo.sortDefault ordering.
      return (snapshot: snapshot, statusCode: response.statusCode);
    } on FormatException catch (e) {
      throw IpoRadarException(
        'Invalid IPO record format in live payload: ${e.message}',
        statusCode: response.statusCode,
        cause: e,
      );
    }
  }

  String _describeHttpError(int statusCode, String host) {
    if (statusCode == 401 || statusCode == 403) {
      return 'Authentication failed (HTTP $statusCode) from $host. Check your Bearer token / API key.';
    }
    if (statusCode == 404) {
      return 'Endpoint not found (HTTP 404) at $host. Verify the configured API URL.';
    }
    if (statusCode >= 500) {
      return 'Live API server error (HTTP $statusCode) from $host. Retry shortly.';
    }
    return 'Live API request failed with HTTP $statusCode from $host.';
  }

  /// Closes the underlying HTTP client when owned by this service instance.
  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
  }
}
