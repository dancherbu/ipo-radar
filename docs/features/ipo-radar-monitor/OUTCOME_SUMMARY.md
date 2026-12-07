# Outcome Summary — IPO Radar Monitor (Web + Android APK + EPMOC Deployment)

> **Status**: ✅ Deployed & Verified | **Date**: 2026-12-07 | **Branch**: `main`
> **App Commit SHA**: `f3b3d5f98932007ab6dd3618303fc1350c9bdf81` (`f3b3d5f`)

## Outcome & Invariants
- Delivered **IPO Radar Monitor**, a Flutter 3.50.1 (Dart 3.14.0) Web + Android APK financial terminal dashboard deployed live at `https://ipo-radar.epmocdstesting.xyz` with bundled APK download and automated Playwright E2E QA.
- **Strict Default Sort (`RecentIpo.sortDefault`)**: Normalized UTC IPO Date DESC -> `returnPercent` DESC -> company lowercase ASC -> ticker lowercase ASC; enforced unconditionally in `IpoSnapshot` constructor and `IpoMonitorController.filteredRecentIpos`.
- **First-Principles Returns**: `RecentIpo.returnPercent` computes `((recentPrice - ipoPrice) / ipoPrice) * 100.0` (when `ipoPrice > 0`); `SeedData` sets zero `explicitReturnPercent` overrides and includes same-date tie-breaker pairs (`ANT` > `CBRS`, `WWB` > `LYCA`) and negative returns.
- **Exact Column Order**: Recently Listed 6 cols (`Company (Ticker)`, `IPO Date`, `Recent Price / Return`, `Current Best Product`, `IPO Price`, `Sector`); Upcoming Watchlist 5 cols (`Company`, `Expected Window`, `Recent Price / Return`, `Current Best Product`, `Sector`).
- **10-Second Refresh Floor & Persistence**: `RefreshConfig.clamped` and `PreferencesService.loadRefreshConfig` strictly enforce `totalSeconds >= 10` across stepper, text input, presets (`30s`, `1m`, `5m`, `15m`, `1h`), and `SharedPreferences`.
- **UI & Accessibility**: Pinned top chrome stays inside viewport before and after vertical scroll; mobile `Table | Cards` toggles wrap `InkWell` in `Semantics(container: true, button: true, ...)` to prevent `TabBarView` merging; Flutter Web invokes `SemanticsBinding.instance.ensureSemantics()`.

## Code Map (Files, Symbols & Line Ranges)

| File | Key Symbols & Keys | Lines |
|------|--------------------|-------|
| `lib/main.dart` | `main()` (L11), `IpoRadarApp` (L29), Web semantics bootstrap | 1–53 |
| `lib/models/recent_ipo.dart` | `RecentIpo` (L2): `returnPercent`, `compareDefault`, `sortDefault`, snake/camel `fromJson` | 1–203 |
| `lib/models/upcoming_ipo.dart` | `UpcomingIpo` (L2): `preIpoDisplay`, snake/camel + valuation aliases `fromJson` | 1–113 |
| `lib/models/refresh_config.dart` | `RefreshUnit` (L2), `RefreshPreset` (L73), `RefreshConfig` (L124, `minIntervalSeconds = 10`) | 1–276 |
| `lib/models/data_source_config.dart` | `DataSourceMode` (L2), `DataSourceConfig` (L34, `defaultApkDownloadUrl`, `hasValidLiveEndpoint`) | 1–104 |
| `lib/models/ipo_snapshot.dart` | `IpoSnapshot` (L8): unmodifiable auto-sorted `recentIpos`, snake/camel `fromJson` | 1–140 |
| `lib/models/models.dart` | Barrel export of all 5 model files | 1–5 |
| `lib/services/seed_data.dart` | `SeedData` (L9): 10 late-2026 recent IPOs + 8 upcoming IPOs across all 5 sectors | 1–208 |
| `lib/services/ipo_radar_service.dart` | `IpoRadarException` (L11), `ConnectionTestResult` (L33), `IpoRadarService` (L60) | 1–275 |
| `lib/services/preferences_service.dart` | `PreferencesService` (L6): `SharedPreferences` persistence for refresh, data source, theme | 1–136 |
| `lib/services/apk_downloader*.dart` | `ApkDownloadResult` (L7), `ApkDownloader` (L26), `createApkDownloader()` (Web anchor / VM stub) | 1–94 / 1–44 |
| `lib/state/ipo_monitor_controller.dart` | `IpoMonitorController` (L13): timers, countdown, filters, settings, theme, APK trigger | 1–408 |
| `lib/theme/app_theme.dart` | `IpoColors` `ThemeExtension` (L5), `AppTheme.dark()` / `AppTheme.light()` (L174) | 1–428 |
| `lib/widgets/refresh_control_bar.dart` | `RefreshControlBar` (L9): `refresh_decrement_btn`, `refresh_interval_input`, `preset_*`, `refresh_play_pause_btn`, `refresh_now_btn` | 1–577 |
| `lib/widgets/search_filter_bar.dart` | `SearchFilterBar` (L5): `search_input`, `search_clear_btn`, `sector_chip_*` | 1–189 |
| `lib/widgets/recent_ipo_view.dart` | `RecentIpoView` (L9), `_ViewModeToggle` (L553): `recent_ipo_table`, `recent_ipo_cards`, `recent_view_toggle` | 1–635 |
| `lib/widgets/upcoming_ipo_view.dart` | `UpcomingIpoView` (L8), `_UpcomingViewModeToggle` (L505): `upcoming_ipo_table`, `upcoming_ipo_cards`, `upcoming_view_toggle` | 1–587 |
| `lib/widgets/settings_modal.dart` | `showSettingsModal` (L7), `SettingsModal` (L68): `settings_mode_*`, `settings_endpoint_input`, `settings_apikey_input`, `settings_apk_url_input`, `settings_test_btn`, `settings_download_apk_btn`, `settings_save_btn` | 1–627 |
| `lib/screens/dashboard_screen.dart` | `DashboardScreen` (L16): pinned chrome (`header_download_apk_btn`, `source_mode_badge`, `layout_split_toggle_btn`, `theme_toggle_btn`, `settings_open_btn`), `error_banner`, `tab_recent`/`tab_upcoming`, `split_dashboard_view` | 1–884 |
| `Dockerfile`, `nginx.conf`, `docker-compose.yml` | Nginx Alpine SPA container (`127.0.0.1:8092->80`), `no-cache` JS/HTML, APK MIME/attachment, `/health` | 14 / 138 / 28 |

## CLI Scripts & Tests
- **Scripts**:
  - `scripts/build_all.sh` (L1–50): runs `flutter analyze` + full `flutter test`, builds release APK, bundles `web/downloads/ipo-radar-monitor-latest.apk`, builds Flutter Web, checks byte parity.
  - `scripts/deploy_epmoc.sh` (L1–553): pre-deploy gate, APK/Web build + SHA-256 check, rsync to `/opt/ipo-radar`, Docker deploy, non-destructive NPM `10.conf` + Certbot TLS, live & peer verification.
  - `scripts/verify_browser_headless.py` (L1–976): Playwright Chromium 13-gate suite (local auto-serve or `--url`, desktop `1440x900` + mobile `390x844`, viewport bounds, persistence, APK magic probe, screenshots).
- **Test Suite (`63/63` passing; `flutter analyze` = 0 issues)**:
  - `test/models/models_test.dart` (13) | `test/services/ipo_radar_service_test.dart` (7) | `test/services/preferences_service_test.dart` (5)
  - `test/state/ipo_monitor_controller_test.dart` (7) | `test/widgets/widgets_test.dart` (18) | `test/screens/dashboard_screen_test.dart` (13)
- **Verification Commands**:
  - `flutter analyze && flutter test`
  - `python3 scripts/verify_browser_headless.py --url https://ipo-radar.epmocdstesting.xyz` (13/13 gates passed; 0 console/page/5xx errors)

## Artifacts & Live Endpoints
- **Live Web App**: `https://ipo-radar.epmocdstesting.xyz` (HTTP 200; HTTP -> HTTPS 301; `build_id: 20261207043156`)
- **Health Endpoint**: `https://ipo-radar.epmocdstesting.xyz/health` -> `200 {"status":"ok","app":"ipo-radar-monitor"}`
- **Android Release APK**: `https://ipo-radar.epmocdstesting.xyz/downloads/ipo-radar-monitor-latest.apk` (`52,401,973` bytes / 52.4 MB, `application/vnd.android.package-archive`, `PK\x03\x04`, SHA-256 `80b65dc724fb3074c4ef5c0cb853f659bac9203534d53b03fecdd0f6cc5b0cee`)
- **Hosting & TLS**: EPMOC VPS (`91.98.33.145`), container `ipo-radar-frontend` (`/opt/ipo-radar`, `127.0.0.1:8092`), NPM `/data/nginx/proxy_host/10.conf` + `waf_block.conf`, Let's Encrypt ECDSA cert (`YE1`) valid `2026-12-07` to `2027-03-07` with verified daily auto-renewal (`certbot renew --dry-run` OK).
- **GitHub Repo**: `https://github.com/dancherbu/ipo-radar.git` (`main`, Commit #1 `f3b3d5f98932007ab6dd3618303fc1350c9bdf81`).
