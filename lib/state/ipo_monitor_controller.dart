import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:ipo_radar_monitor/models/models.dart';
import 'package:ipo_radar_monitor/services/services.dart';

/// Primary state controller for IPO Radar Monitor.
///
/// Owns snapshot loading, non-blocking auto-refresh countdown polling,
/// persisted preferences (refresh interval, data source config, theme mode),
/// search & sector filtering with strict [RecentIpo.sortDefault] preservation,
/// and APK download triggering.
class IpoMonitorController extends ChangeNotifier {
  final IpoRadarService _service;
  final PreferencesService _preferences;
  final ApkDownloader _apkDownloader;
  final DateTime Function() _clock;
  final Duration _countdownTick;

  IpoSnapshot? _snapshot;
  RefreshConfig _refreshConfig = RefreshConfig.defaultConfig;
  DataSourceConfig _dataSourceConfig = DataSourceConfig.defaultConfig;
  bool _isDarkMode = true;
  String _searchQuery = '';
  String _selectedSector = 'All';
  bool _isInitialLoading = true;
  bool _isRefreshing = false;
  String? _errorMessage;
  String? _statusNotice;
  int _secondsUntilNextRefresh = RefreshConfig.defaultConfig.totalSeconds;
  DateTime? _lastUpdated;

  Timer? _countdownTimer;
  bool _disposed = false;

  IpoMonitorController({
    required this._service,
    required this._preferences,
    ApkDownloader? apkDownloader,
    DateTime Function()? clock,
    this._countdownTick = const Duration(seconds: 1),
  })  : _apkDownloader = apkDownloader ?? createApkDownloader(),
        _clock = clock ?? DateTime.now;

  /// Latest loaded IPO snapshot (preserved during background refreshes and on
  /// transient refresh errors).
  IpoSnapshot? get snapshot => _snapshot;

  /// Recent IPOs filtered by [searchQuery] and [selectedSector], strictly
  /// sorted via [RecentIpo.sortDefault].
  List<RecentIpo> get filteredRecentIpos {
    final source = _snapshot?.recentIpos;
    if (source == null || source.isEmpty) {
      return const <RecentIpo>[];
    }

    final query = _searchQuery.trim().toLowerCase();
    final sectorFilter = _selectedSector.trim().toLowerCase();
    final filterBySector = sectorFilter.isNotEmpty && sectorFilter != 'all';

    final matches = source.where((ipo) {
      if (filterBySector && ipo.sector.trim().toLowerCase() != sectorFilter) {
        return false;
      }
      if (query.isEmpty) {
        return true;
      }
      return ipo.company.toLowerCase().contains(query) ||
          ipo.ticker.toLowerCase().contains(query) ||
          ipo.companyWithTicker.toLowerCase().contains(query) ||
          ipo.currentBestProduct.toLowerCase().contains(query) ||
          ipo.sector.toLowerCase().contains(query);
    });

    return List<RecentIpo>.unmodifiable(RecentIpo.sortDefault(matches));
  }

  /// Upcoming IPO watchlist filtered by [searchQuery] and [selectedSector].
  List<UpcomingIpo> get filteredUpcomingIpos {
    final source = _snapshot?.upcomingIpos;
    if (source == null || source.isEmpty) {
      return const <UpcomingIpo>[];
    }

    final query = _searchQuery.trim().toLowerCase();
    final sectorFilter = _selectedSector.trim().toLowerCase();
    final filterBySector = sectorFilter.isNotEmpty && sectorFilter != 'all';

    final matches = source.where((ipo) {
      if (filterBySector && ipo.sector.trim().toLowerCase() != sectorFilter) {
        return false;
      }
      if (query.isEmpty) {
        return true;
      }
      return ipo.company.toLowerCase().contains(query) ||
          ipo.expectedWindow.toLowerCase().contains(query) ||
          ipo.valuationOrFilingSize.toLowerCase().contains(query) ||
          ipo.currentBestProduct.toLowerCase().contains(query) ||
          ipo.sector.toLowerCase().contains(query) ||
          ipo.statusLabel.toLowerCase().contains(query);
    });

    return List<UpcomingIpo>.unmodifiable(matches);
  }

  /// Available sector filter chips: starts with the canonical 6 sectors
  /// (`All`, `Generative AI`, `Biotech`, `Defense Tech`, `AI Infrastructure`,
  /// `Cybersecurity`) followed by any additional sectors present in [snapshot].
  List<String> get availableSectors {
    final sectors = List<String>.of(SeedData.defaultSectors);
    final seenLower = sectors.map((s) => s.toLowerCase()).toSet();
    final extras = <String>[];

    final current = _snapshot;
    if (current != null) {
      for (final ipo in current.recentIpos) {
        final sector = ipo.sector.trim();
        if (sector.isNotEmpty && seenLower.add(sector.toLowerCase())) {
          extras.add(sector);
        }
      }
      for (final ipo in current.upcomingIpos) {
        final sector = ipo.sector.trim();
        if (sector.isNotEmpty && seenLower.add(sector.toLowerCase())) {
          extras.add(sector);
        }
      }
    }

    extras.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    sectors.addAll(extras);
    return List<String>.unmodifiable(sectors);
  }

  RefreshConfig get refreshConfig => _refreshConfig;
  DataSourceConfig get dataSourceConfig => _dataSourceConfig;
  bool get isDarkMode => _isDarkMode;
  String get searchQuery => _searchQuery;
  String get selectedSector => _selectedSector;
  bool get isInitialLoading => _isInitialLoading;
  bool get isRefreshing => _isRefreshing;
  String? get errorMessage => _errorMessage;
  String? get statusNotice => _statusNotice;
  int get secondsUntilNextRefresh => _secondsUntilNextRefresh;
  DateTime? get lastUpdated => _lastUpdated;

  /// Loads persisted settings, starts auto-refresh countdown if enabled, and
  /// fetches the initial [IpoSnapshot].
  Future<void> initialize() async {
    if (_disposed) return;

    _refreshConfig = _preferences.loadRefreshConfig();
    _dataSourceConfig = _preferences.loadDataSourceConfig();
    _isDarkMode = _preferences.loadIsDarkMode();
    _secondsUntilNextRefresh = _refreshConfig.totalSeconds;
    _isInitialLoading = true;
    _errorMessage = null;
    _syncTimer();
    _notifySafely();

    try {
      await refreshNow();
    } finally {
      _isInitialLoading = false;
      _notifySafely();
    }
  }

  /// Fetches the latest [IpoSnapshot] without blocking existing UI data.
  ///
  /// Ignores overlapping refresh calls while a refresh is already in progress.
  /// On error, preserves the previous [snapshot] and populates [errorMessage].
  Future<void> refreshNow() async {
    if (_disposed || _isRefreshing) return;

    _isRefreshing = true;
    _notifySafely();

    try {
      final fetched = await _service.fetchSnapshot(_dataSourceConfig);
      if (_disposed) return;

      _snapshot = fetched;
      _lastUpdated = _clock();
      _errorMessage = null;
    } on IpoRadarException catch (e) {
      if (_disposed) return;
      _errorMessage = e.message;
    } catch (e) {
      if (_disposed) return;
      _errorMessage = 'Unexpected error while refreshing IPO data: $e';
    } finally {
      if (!_disposed) {
        _isRefreshing = false;
        _secondsUntilNextRefresh = _refreshConfig.totalSeconds;
        _syncTimer();
        _notifySafely();
      }
    }
  }

  /// Updates numeric interval value, clamping to >= 10 seconds, persists, and
  /// resets the countdown timer.
  Future<void> setIntervalValue(int value) async {
    final minForUnit = RefreshConfig.minValueForUnit(_refreshConfig.unit);
    final next = _refreshConfig.copyWith(intervalValue: value);
    final clampedNotice = value < minForUnit
        ? 'Minimum refresh interval is ${RefreshConfig.minIntervalSeconds} seconds.'
        : null;
    await _applyRefreshConfig(next, statusNotice: clampedNotice);
  }

  /// Updates refresh time unit, clamping to >= 10 seconds, persists, and
  /// resets the countdown timer.
  Future<void> setRefreshUnit(RefreshUnit unit) async {
    final next = _refreshConfig.copyWith(unit: unit);
    await _applyRefreshConfig(next);
  }

  /// Decrements the interval by 1 unit while respecting the 10-second floor,
  /// persists, and resets the countdown timer.
  Future<void> stepDecrease() async {
    final next = _refreshConfig.decrement();
    await _applyRefreshConfig(next);
  }

  /// Increments the interval by 1 unit, persists, and resets the countdown timer.
  Future<void> stepIncrease() async {
    final next = _refreshConfig.increment();
    await _applyRefreshConfig(next);
  }

  /// Applies a [RefreshPreset], preserving the current auto-refresh enabled
  /// state, persists, and resets the countdown timer.
  Future<void> applyPreset(RefreshPreset preset) async {
    final next = preset.toConfig(
      autoRefreshEnabled: _refreshConfig.autoRefreshEnabled,
    );
    await _applyRefreshConfig(next);
  }

  /// Toggles automatic countdown-driven refreshes on or off and persists.
  Future<void> toggleAutoRefresh() async {
    await setAutoRefresh(!_refreshConfig.autoRefreshEnabled);
  }

  /// Enables or pauses automatic refreshes, persists, and starts/stops timer.
  Future<void> setAutoRefresh(bool enabled) async {
    if (_disposed) return;

    _refreshConfig = _refreshConfig.copyWith(autoRefreshEnabled: enabled);
    if (enabled) {
      if (_secondsUntilNextRefresh <= 0) {
        _secondsUntilNextRefresh = _refreshConfig.totalSeconds;
      }
      _syncTimer();
    } else {
      _cancelTimer();
    }
    _notifySafely();
    await _preferences.saveRefreshConfig(_refreshConfig);
  }

  /// Updates and persists [DataSourceConfig], clears prior errors, and
  /// optionally triggers an immediate refresh.
  Future<void> updateDataSourceConfig(
    DataSourceConfig config, {
    bool refreshImmediately = true,
  }) async {
    if (_disposed) return;

    final trimmedApk = config.apkDownloadUrl.trim();
    final normalized = config.copyWith(
      endpointUrl: config.endpointUrl.trim(),
      apiKey: config.apiKey.trim(),
      apkDownloadUrl:
          trimmedApk.isEmpty ? DataSourceConfig.defaultApkDownloadUrl : trimmedApk,
    );

    _dataSourceConfig = normalized;
    _errorMessage = null;
    _notifySafely();

    await _preferences.saveDataSourceConfig(_dataSourceConfig);
    if (refreshImmediately && !_disposed) {
      await refreshNow();
    }
  }

  /// Tests connectivity for a candidate [DataSourceConfig] without mutating
  /// active state.
  Future<ConnectionTestResult> testConnection(DataSourceConfig config) {
    return _service.testConnection(config);
  }

  /// Updates the live search filter query.
  void setSearchQuery(String query) {
    if (_disposed || _searchQuery == query) return;
    _searchQuery = query;
    _notifySafely();
  }

  /// Updates the active sector chip filter (blank defaults to `'All'`).
  void setSelectedSector(String sector) {
    if (_disposed) return;
    final normalized = sector.trim().isEmpty ? 'All' : sector.trim();
    if (_selectedSector == normalized) return;
    _selectedSector = normalized;
    _notifySafely();
  }

  /// Toggles Dark / Light mode and persists the choice.
  Future<void> toggleThemeMode() async {
    if (_disposed) return;
    _isDarkMode = !_isDarkMode;
    _notifySafely();
    await _preferences.saveIsDarkMode(_isDarkMode);
  }

  /// Triggers download (on Web) or resolves download instructions (on Android/VM)
  /// for the configured latest Android APK URL.
  Future<ApkDownloadResult> downloadLatestApk() async {
    final result = await _apkDownloader.downloadLatestApk(
      _dataSourceConfig.apkDownloadUrl,
    );
    if (!_disposed) {
      _statusNotice = result.message;
      _notifySafely();
    }
    return result;
  }

  /// Clears any active [errorMessage] banner.
  void clearError() {
    if (_disposed || _errorMessage == null) return;
    _errorMessage = null;
    _notifySafely();
  }

  /// Clears any active [statusNotice].
  void clearStatusNotice() {
    if (_disposed || _statusNotice == null) return;
    _statusNotice = null;
    _notifySafely();
  }

  Future<void> _applyRefreshConfig(
    RefreshConfig next, {
    String? statusNotice,
  }) async {
    if (_disposed) return;

    _refreshConfig = next;
    _secondsUntilNextRefresh = next.totalSeconds;
    if (statusNotice != null) {
      _statusNotice = statusNotice;
    }
    _syncTimer();
    _notifySafely();
    await _preferences.saveRefreshConfig(_refreshConfig);
  }

  void _syncTimer() {
    _cancelTimer();
    if (_disposed || !_refreshConfig.autoRefreshEnabled) {
      return;
    }
    _countdownTimer = Timer.periodic(_countdownTick, _onCountdownTick);
  }

  void _onCountdownTick(Timer timer) {
    if (_disposed || !_refreshConfig.autoRefreshEnabled) {
      timer.cancel();
      return;
    }
    if (_isRefreshing) {
      return;
    }
    if (_secondsUntilNextRefresh > 1) {
      _secondsUntilNextRefresh -= 1;
      _notifySafely();
      return;
    }

    _secondsUntilNextRefresh = 0;
    _notifySafely();
    unawaited(refreshNow());
  }

  void _cancelTimer() {
    _countdownTimer?.cancel();
    _countdownTimer = null;
  }

  void _notifySafely() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _cancelTimer();
    super.dispose();
  }
}
