# Master Context Index — IPO Radar Monitor

> **Repository**: `/home/dancherbu/Projects/ipo-radar` (`https://github.com/dancherbu/ipo-radar.git`, branch `main`)
> **Stack**: Flutter `3.50.1` / Dart `3.14.0` (`package:material_ui/material_ui.dart`, `http`, `shared_preferences`, `intl`, `web`) + Docker/Nginx + Playwright QA
> **Live URL**: `https://ipo-radar.epmocdstesting.xyz` | **APK**: `https://ipo-radar.epmocdstesting.xyz/downloads/ipo-radar-monitor-latest.apk`
> **Last Updated**: 2026-12-07

Read this index and the relevant feature `OUTCOME_SUMMARY.md` first before reading full source files.

---

## Completed Features

| Feature | Status | Summary Doc | App Commit | Live Endpoint |
|---------|--------|-------------|------------|---------------|
| IPO Radar Monitor (Web + Android APK + EPMOC Deploy) | ✅ Complete | [OUTCOME_SUMMARY.md](../features/ipo-radar-monitor/OUTCOME_SUMMARY.md) | `f3b3d5f` | `https://ipo-radar.epmocdstesting.xyz` |

---

## Core Module Map (Targeted Read Guide)

| Layer | File | Primary Exports / Responsibilities | Lines |
|-------|------|------------------------------------|-------|
| Entry | `lib/main.dart` | `main()`, `IpoRadarApp`, `kIsWeb` semantics enablement, reactive `ThemeMode` | 1–53 |
| Models | `lib/models/models.dart` | Barrel export of all 5 pure-Dart model files | 1–5 |
| Models | `lib/models/recent_ipo.dart` | `RecentIpo`, computed `returnPercent`, `compareDefault` / `sortDefault`, snake/camel JSON | 1–203 |
| Models | `lib/models/upcoming_ipo.dart` | `UpcomingIpo`, `preIpoDisplay`, snake/camel + valuation aliases JSON | 1–113 |
| Models | `lib/models/refresh_config.dart` | `RefreshUnit`, `RefreshPreset.defaults`, `RefreshConfig.clamped` (10s floor) | 1–276 |
| Models | `lib/models/data_source_config.dart` | `DataSourceMode`, `DataSourceConfig` (`defaultApkDownloadUrl`, `hasValidLiveEndpoint`) | 1–104 |
| Models | `lib/models/ipo_snapshot.dart` | `IpoSnapshot` (unmodifiable, auto-sorted `recentIpos`, snake/camel JSON) | 1–140 |
| Services | `lib/services/services.dart` | Barrel export for services | 1–4 |
| Services | `lib/services/seed_data.dart` | `SeedData`: 10 recent IPOs (0 return overrides, 2 tie-breaker pairs, 3 negative) + 8 upcoming IPOs | 1–208 |
| Services | `lib/services/ipo_radar_service.dart` | `IpoRadarService`, `IpoRadarException`, `ConnectionTestResult` (Demo + Live REST GET + Bearer) | 1–275 |
| Services | `lib/services/preferences_service.dart` | `PreferencesService` (`SharedPreferences` load/save, always clamps refresh >= 10s) | 1–136 |
| Services | `lib/services/apk_downloader.dart` | `ApkDownloader`, `ApkDownloadResult`, `createApkDownloader()` (`_web.dart` / `_stub.dart`) | 1–94 |
| State | `lib/state/ipo_monitor_controller.dart` | `IpoMonitorController` (`ChangeNotifier`, timer/countdown, search/sector filter, theme, APK) | 1–408 |
| Theme | `lib/theme/app_theme.dart` | `IpoColors` extension, `AppTheme.dark()` (default) & `AppTheme.light()` | 1–428 |
| Widgets | `lib/widgets/widgets.dart` | Barrel export for all 5 UI widgets | 1–5 |
| Widgets | `lib/widgets/refresh_control_bar.dart` | `RefreshControlBar`: presets (`30s`..`1h`), stepper, numeric input, unit, play/pause, manual refresh, countdown | 1–577 |
| Widgets | `lib/widgets/search_filter_bar.dart` | `SearchFilterBar`: search box + sector filter chips | 1–189 |
| Widgets | `lib/widgets/recent_ipo_view.dart` | `RecentIpoView`: exact 6-col table + mobile card view + standalone semantics toggle | 1–635 |
| Widgets | `lib/widgets/upcoming_ipo_view.dart` | `UpcomingIpoView`: exact 5-col table + mobile card view + standalone semantics toggle | 1–587 |
| Widgets | `lib/widgets/settings_modal.dart` | `showSettingsModal`, `SettingsModal`: Demo/Live toggle, Endpoint, Bearer Key, APK URL, Test Connection | 1–627 |
| Screen | `lib/screens/dashboard_screen.dart` | `DashboardScreen`: pinned top chrome, tabbed & desktop Split View, non-destructive error banner | 1–884 |

---

## Non-Negotiable Invariants & Constraints

1. **Strict Default Sort**: Recently Listed IPOs ALWAYS sort by normalized UTC `ipoDate` DESC, then `returnPercent` DESC on same-date ties, then `company` lowercase ASC.
2. **Computed Returns Only in Seed Data**: Never set `explicitReturnPercent` in `lib/services/seed_data.dart`; `returnPercent` derives from `((recentPrice - ipoPrice) / ipoPrice) * 100.0`.
3. **Exact Column Orders**:
   - `RecentIpoView`: `Company (Ticker)` | `IPO Date` | `Recent Price / Return` | `Current Best Product` | `IPO Price` | `Sector`
   - `UpcomingIpoView`: `Company` | `Expected Window` | `Recent Price / Return` | `Current Best Product` | `Sector`
4. **10-Second Polling Floor**: `RefreshConfig.minIntervalSeconds = 10` is enforced on construction, stepping, unit switches, and `SharedPreferences` hydration.
5. **Flutter 3.50 Material Import**: UI widgets import `package:material_ui/material_ui.dart` alongside Flutter SDK packages; keep `material_ui: ^1.1.0` in `pubspec.yaml`.
6. **APK Packaging Hygiene**: `web/downloads/*.apk` is gitignored; `scripts/build_all.sh` and `scripts/deploy_epmoc.sh` compile `app-release.apk`, copy it to `web/downloads/ipo-radar-monitor-latest.apk`, and bundle it into `build/web/downloads/ipo-radar-monitor-latest.apk` with SHA-256 parity verification.
7. **Android Permission**: `android/app/src/main/AndroidManifest.xml` must retain `<uses-permission android:name="android.permission.INTERNET" />` and `android:label="IPO Radar Monitor"`.

---

## Verification, Build & Deployment Runbook

- **Analyze & Full Tests (63/63)**:
  ```bash
  flutter analyze && flutter test
  ```
- **Local Release Build (APK + Web with embedded APK)**:
  ```bash
  ./scripts/build_all.sh
  ```
- **Headless Browser QA (13 Playwright Chromium Gates)**:
  ```bash
  python3 scripts/verify_browser_headless.py                                         # local build/web
  python3 scripts/verify_browser_headless.py --url https://ipo-radar.epmocdstesting.xyz  # live HTTPS
  ```
- **Deploy to EPMOC VPS (`ipo-radar-frontend` on `127.0.0.1:8092`, NPM `10.conf`, Let's Encrypt auto-renew)**:
  ```bash
  ./scripts/deploy_epmoc.sh --require-https
  ```
