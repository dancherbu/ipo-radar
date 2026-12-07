# IPO Radar Monitor

**IPO Radar Monitor** is a responsive Flutter Web and Android financial dashboard built for the `ipo-radar` skill. It tracks **Recently Listed IPOs** and **Promising Upcoming IPOs (Watchlist)** in a clean Material 3 financial terminal interface with configurable auto-refresh, live REST/JSON endpoint connectivity, and one-click Android APK distribution.

---

## Features

- **Strict Default Sorting (`RecentIpo.sortDefault`)**:
  1. **IPO Date descending** (normalized UTC calendar day, newest listings first)
  2. **Return % descending** (tie-breaker for companies listing on the same day, highest return first)
  3. **Company name ascending** (case-insensitive deterministic final tie-breaker)
- **First-Principles Return Calculation**:
  - Automatically computes `((recentPrice - ipoPrice) / ipoPrice) * 100.0` whenever `ipoPrice > 0`.
  - Respects an explicit `return_percent` / `returnPercent` only when supplied by a live API payload.
- **Exact Column Layouts**:
  - **Recently Listed IPOs (6 columns)**:
    `Company (Ticker)` | `IPO Date` | `Recent Price / Return` | `Current Best Product` | `IPO Price` | `Sector`
  - **Promising Upcoming IPOs (5 columns)**:
    `Company` | `Expected Window` | `Recent Price / Return` (`Pre-IPO · <Valuation/Filing Size>`) | `Current Best Product` | `Sector`
- **Configurable Auto-Refresh Bar (10-Second Floor)**:
  - Quick presets (`30s`, `1m`, `5m`, `15m`, `1h`), `+`/`-` stepper buttons, direct numeric entry, and unit selector (`Seconds`, `Minutes`, `Hours`).
  - Hard floor of **10 seconds minimum** enforced at both the model (`RefreshConfig.clamped`) and persistence layers.
  - Play/Pause toggle, manual **Refresh Now** button, live countdown indicator, and last-updated timestamp.
  - Persists preferences across sessions via `SharedPreferences`.
- **Demo / Seed Mode & Live JSON Endpoint**:
  - Ships with realistic demo/seed data clearly badged as demo data for immediate evaluation.
  - Supports switching to any custom HTTP/HTTPS JSON endpoint with optional `Authorization: Bearer <token>` header and an in-modal **Test Connection** check.
- **Download Latest APK Button**:
  - Built-in button (header and Settings modal) targeting `downloads/ipo-radar-monitor-latest.apk` (configurable in Settings).
  - Bundled automatically into the Flutter Web release output by `scripts/build_all.sh`.
- **Responsive Material 3 Financial Terminal**:
  - Dark Mode by default with instant Light Mode toggle (persisted).
  - Real-time search and sector filtering (`Generative AI`, `Biotech`, `Defense Tech`, `AI Infrastructure`, `Cybersecurity`).
  - Responsive Web desktop tables + Android mobile table/card view toggle.

---

## Live Endpoint JSON Schema

When **Live API** mode is enabled in Settings, IPO Radar Monitor sends:

```http
GET <endpoint_url> HTTP/1.1
Accept: application/json
Authorization: Bearer <api_key>   # included only when API Key is non-empty
```

The parser (`IpoSnapshot.fromJson`, `RecentIpo.fromJson`, `UpcomingIpo.fromJson` in `lib/models/`) accepts **both `snake_case` and `camelCase`** keys.

### Top-Level Response Object

| Field (`snake_case`) | Alias (`camelCase`) | Type | Required | Description |
|----------------------|---------------------|------|----------|-------------|
| `recent_ipos` | `recentIpos` | `Array<RecentIpo>` | No (defaults `[]`) | Recently listed IPO entries (automatically sorted on ingest). |
| `upcoming_ipos` | `upcomingIpos` | `Array<UpcomingIpo>` | No (defaults `[]`) | Pre-IPO watchlist entries. |
| `fetched_at` | `fetchedAt` | `string` (ISO-8601) | No | Snapshot timestamp; defaults to client UTC fetch time if omitted. |

### `RecentIpo` Object

| Field (`snake_case`) | Alias (`camelCase`) | Type | Required | Description |
|----------------------|---------------------|------|----------|-------------|
| `company` | `company` | `string` | Yes | Company name (e.g. `"Anthropic"`). |
| `ticker` | `ticker` | `string` | Yes | Ticker symbol (e.g. `"ANT"`). |
| `ipo_date` | `ipoDate` | `string` (ISO-8601 date/datetime) | Yes | IPO listing date (e.g. `"2026-10-15"`). |
| `recent_price` | `recentPrice` | `number` (or numeric string) | Yes | Latest trading price. |
| `ipo_price` | `ipoPrice` | `number` (or numeric string) | Yes | Initial offering price. |
| `current_best_product` | `currentBestProduct` | `string` | Yes | Flagship or current standout product. |
| `sector` | `sector` | `string` | Yes | Industry sector (e.g. `"Generative AI"`). |
| `return_percent` | `returnPercent` | `number` (optional) | No | Optional explicit return % override. Omit to compute `((recent_price - ipo_price) / ipo_price) * 100`. |

### `UpcomingIpo` Object

| Field (`snake_case`) | Alias (`camelCase`) | Type | Required | Description |
|----------------------|---------------------|------|----------|-------------|
| `company` | `company` | `string` | Yes | Company name (e.g. `"OpenAI"`). |
| `expected_window` | `expectedWindow` | `string` | Yes | Target listing window (e.g. `"Q1 2027"`). |
| `valuation_or_filing_size` | `valuationOrFilingSize`, `valuation`, `filing_size`, `filingSize` | `string` | Yes | Estimated valuation or filing size (e.g. `"$157B Est. Valuation"`). |
| `current_best_product` | `currentBestProduct` | `string` | Yes | Flagship product or platform. |
| `sector` | `sector` | `string` | Yes | Industry sector. |
| `status_label` | `statusLabel` | `string` | No | Pre-IPO badge prefix; defaults to `"Pre-IPO"`. |

### Example Valid Live Payload

```json
{
  "fetched_at": "2026-11-18T14:30:00Z",
  "recent_ipos": [
    {
      "company": "Anthropic",
      "ticker": "ANT",
      "ipo_date": "2026-10-15",
      "recent_price": 148.50,
      "ipo_price": 95.00,
      "current_best_product": "Claude Enterprise & Coding Agents",
      "sector": "Generative AI"
    },
    {
      "company": "Cerebras Systems",
      "ticker": "CBRS",
      "ipo_date": "2026-10-15",
      "recent_price": 62.40,
      "ipo_price": 48.00,
      "current_best_product": "CS-3 Wafer-Scale AI Engine",
      "sector": "AI Infrastructure"
    },
    {
      "company": "Lycia Therapeutics",
      "ticker": "LYCA",
      "ipo_date": "2026-09-22",
      "recent_price": 16.20,
      "ipo_price": 18.00,
      "current_best_product": "LYTAC Targeted Protein Degraders",
      "sector": "Biotech"
    }
  ],
  "upcoming_ipos": [
    {
      "company": "OpenAI",
      "expected_window": "H1 2027",
      "valuation_or_filing_size": "$157B Est. Valuation",
      "current_best_product": "ChatGPT Enterprise & Reasoning Models",
      "sector": "Generative AI",
      "status_label": "Pre-IPO"
    },
    {
      "company": "Databricks",
      "expected_window": "Q1 2027",
      "valuation_or_filing_size": "$62B Est. Valuation",
      "current_best_product": "Data Intelligence Platform",
      "sector": "AI Infrastructure",
      "status_label": "Pre-IPO"
    }
  ]
}
```

---

## Development, Testing & Build Commands

### 1. Install Dependencies
```bash
flutter pub get
```

### 2. Static Analysis & Full Test Suite
```bash
flutter analyze
flutter test
```

### 3. Run Locally
```bash
# Run on Flutter Web (Chrome)
flutter run -d chrome

# Run on a connected Android device / emulator
flutter run -d android
```

### 4. Build Android Release APK & Bundle Into Flutter Web Release

Run the automated all-in-one build script (runs `flutter analyze` and `flutter test` first and aborts on any failure):

```bash
./scripts/build_all.sh
```

Or execute each step manually:

```bash
# 1. Verify analysis and tests pass
flutter analyze
flutter test

# 2. Build Android release APK
flutter build apk --release

# 3. Copy release APK into web/downloads for Web bundling
mkdir -p web/downloads
cp build/app/outputs/flutter-apk/app-release.apk web/downloads/ipo-radar-monitor-latest.apk

# 4. Build Flutter Web release (automatically bundles build/web/downloads/ipo-radar-monitor-latest.apk)
flutter build web --release
```

> **Note on Git hygiene**: Generated APK binaries under `web/downloads/*.apk` are excluded in `.gitignore` so large release binaries are not accidentally committed to git. Run `./scripts/build_all.sh` whenever producing a web + APK deployment bundle.

### 5. Preview the Production Web Bundle Locally
```bash
python3 -m http.server 8080 --directory build/web
# Open http://localhost:8080 (APK served at http://localhost:8080/downloads/ipo-radar-monitor-latest.apk)
```

---

## Live Deployment & Headless Browser QA

### Production Endpoints (EPMOC VPS)
- **Web App**: `https://ipo-radar.epmocdstesting.xyz`
- **Health Check**: `https://ipo-radar.epmocdstesting.xyz/health`
- **Latest Android APK**: `https://ipo-radar.epmocdstesting.xyz/downloads/ipo-radar-monitor-latest.apk`

### Deploy to EPMOC VPS
Runs `flutter analyze`, full `flutter test`, builds the release Android APK and Flutter Web bundle with SHA-256 parity check, deploys the Docker/Nginx container (`ipo-radar-frontend` on `127.0.0.1:8092`), updates Nginx Proxy Manager non-destructively with self-renewing Let's Encrypt TLS, and verifies all live endpoints:

```bash
./scripts/deploy_epmoc.sh --require-https
```

### Automated Headless Browser Verification (Playwright Chromium)
Verify either the local `build/web` bundle (auto-served on an ephemeral port) or the live HTTPS deployment:

```bash
# Local build/web verification
python3 scripts/verify_browser_headless.py

# Live HTTPS production verification
python3 scripts/verify_browser_headless.py --url https://ipo-radar.epmocdstesting.xyz
```

---

## Project Structure

```text
lib/
  models/       # Pure Dart models (RecentIpo, UpcomingIpo, RefreshConfig, DataSourceConfig, IpoSnapshot)
  services/     # Seed data, REST client, SharedPreferences persistence, platform APK downloader
  state/        # ChangeNotifier controller managing timers, filters, sorting, and theme
  theme/        # Material 3 dark & light financial terminal themes
  widgets/      # Tables, cards, refresh control bar, search/filter bar, settings modal
  screens/      # Responsive dashboard screen
  main.dart     # Application entry point
scripts/
  build_all.sh              # Analyze + full test gate + Release APK + Web bundle with embedded APK
  deploy_epmoc.sh           # Full pre-deploy gate + EPMOC Docker/NPM/TLS deployment
  verify_browser_headless.py # Playwright Chromium E2E, viewport, persistence & APK verification
docs/
  context/INDEX.md          # Master context index for fast cross-session navigation
  features/                 # Post-deployment outcome summaries
test/
  models/       # Model & sorting/clamping unit tests
  services/     # Service & persistence unit tests
  state/        # Controller state & timer unit tests
  widgets/      # Widget & layout verification tests
  screens/      # Full responsive dashboard E2E widget tests
```
