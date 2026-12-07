#!/usr/bin/env python3
"""Automated Headless Browser Verification for IPO Radar Monitor.

Runs empirical Playwright Chromium E2E checks against either a live deployment
(`--url https://...`) or an ephemeral local HTTP server serving `build/web`.

Verified Gates:
  1. HTTP 200 on `/`, zero 5xx, zero unexpected 401/403, zero uncaught JS
     pageerror, zero console errors.
  2. Direct HTTP HEAD/GET probe of `/downloads/ipo-radar-monitor-latest.apk`:
     HTTP 200, > 5 MB, valid ZIP/APK magic bytes (`PK\\x03\\x04`).
  3. Flutter Web mount (`flt-glass-pane` / `flutter-view`) + accessibility
     semantics (`flt-semantics`) exposing real UI with zero error overlays.
  4. Desktop (1440x900):
     - Pinned top chrome within viewport bounds at rest AND after scrolling.
     - Exact 6-column Recently Listed headers (left-to-right order) & seed rows
       with same-date return tie-breaker ordering.
     - Refresh Control Bar `30s` preset persistence in `localStorage` across
       full page reload (`flutter.ipo_radar_refresh_interval_value` = 30,
       `flutter.ipo_radar_refresh_unit` = seconds) & UI reflection.
     - Upcoming Watchlist tab: exact 5-column headers + OpenAI, Databricks,
       Anduril, Canva, Lambda, Pre-IPO badges.
     - Light Mode toggle & persistence, plus Dark Mode toggle back.
     - Split View toggle showing Recently Listed & Upcoming simultaneously.
     - Settings Modal: Demo/Live toggle, Endpoint URL, API Key, APK URL, Close.
  5. Mobile (390x844):
     - Zero horizontal document overflow (`scrollWidth <= innerWidth + 1`).
     - Pinned top controls within viewport bounds.
     - Stacked Card View toggle and clean rendering.
  6. Optional clean full-window screenshots into `--screenshot-dir`.
"""

from __future__ import annotations

import argparse
import functools
import http.server
import json
import mimetypes
import os
import pathlib
import socketserver
import sys
import threading
import time
import urllib.error
import urllib.request
from typing import Any

from playwright.sync_api import BrowserContext, Page, sync_playwright

APK_REL_PATH = "downloads/ipo-radar-monitor-latest.apk"
APK_MIN_BYTES = 5 * 1024 * 1024  # 5 MB
APK_MAGIC = b"PK\x03\x04"

RECENT_HEADERS = [
    "Company (Ticker)",
    "IPO Date",
    "Recent Price / Return",
    "Current Best Product",
    "IPO Price",
    "Sector",
]

UPCOMING_HEADERS = [
    "Company",
    "Expected Window",
    "Recent Price / Return",
    "Current Best Product",
    "Sector",
]

REQUIRED_RECENT_COMPANIES = [
    "Anthropic (ANT)",
    "Cerebras Systems (CBRS)",
    "Shield AI (SHLD)",
    "Windward Bio (WWB)",
    "Lycia Therapeutics (LYCA)",
    "Armis (ARMS)",
    "City Therapeutics (CTY)",
    "Amaero (AMRO)",
    "Iambic (IAM)",
    "Vanta (VNTA)",
]

REQUIRED_UPCOMING_COMPANIES = [
    "OpenAI",
    "Databricks",
    "Anduril",
    "Canva",
    "Lambda",
]

FORBIDDEN_ERROR_STRINGS = [
    "DioException",
    "RenderFlex overflowed",
    "A RenderFlex overflowed",
    "Unhandled Exception",
    "ErrorWidget",
    "NoSuchMethodError",
    "RangeError",
]


class _QuietStaticHandler(http.server.SimpleHTTPRequestHandler):
    """Static HTTP handler with proper APK/Flutter MIME types and quiet logs."""

    extensions_map = {
        **http.server.SimpleHTTPRequestHandler.extensions_map,
        ".apk": "application/vnd.android.package-archive",
        ".js": "application/javascript",
        ".mjs": "application/javascript",
        ".wasm": "application/wasm",
        ".json": "application/json",
        ".svg": "image/svg+xml",
        ".png": "image/png",
        ".ttf": "font/ttf",
        ".otf": "font/otf",
        ".woff2": "font/woff2",
    }

    def log_message(self, format: str, *args: Any) -> None:  # noqa: A002
        return


class _ThreadingHTTPServer(socketserver.ThreadingMixIn, http.server.HTTPServer):
    daemon_threads = True
    allow_reuse_address = True


def start_local_server(web_dir: pathlib.Path) -> tuple[_ThreadingHTTPServer, str]:
    if not (web_dir / "index.html").is_file():
        raise RuntimeError(
            f"Flutter web bundle not found at {web_dir} (missing index.html). "
            "Run ./scripts/build_all.sh first."
        )
    handler = functools.partial(_QuietStaticHandler, directory=str(web_dir))
    server = _ThreadingHTTPServer(("127.0.0.1", 0), handler)
    port = server.server_address[1]
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    return server, f"http://127.0.0.1:{port}"


def probe_http_and_apk(base_url: str) -> dict[str, Any]:
    root_url = base_url.rstrip("/") + "/"
    apk_url = base_url.rstrip("/") + "/" + APK_REL_PATH

    # 1. Probe root /
    req = urllib.request.Request(root_url, method="GET")
    with urllib.request.urlopen(req, timeout=20) as resp:
        root_status = resp.status
        root_body = resp.read(4096).decode("utf-8", errors="replace")
    if root_status != 200:
        raise AssertionError(f"GET {root_url} returned HTTP {root_status}, expected 200")
    if "IPO Radar Monitor" not in root_body:
        raise AssertionError(f"GET {root_url} HTML missing 'IPO Radar Monitor' title")

    # 2. Probe APK HEAD (if supported) + GET magic bytes & full size
    head_req = urllib.request.Request(apk_url, method="HEAD")
    head_status = None
    head_content_type = ""
    head_content_length = None
    try:
        with urllib.request.urlopen(head_req, timeout=20) as hresp:
            head_status = hresp.status
            head_content_type = hresp.headers.get("Content-Type", "")
            cl = hresp.headers.get("Content-Length")
            head_content_length = int(cl) if cl and cl.isdigit() else None
    except urllib.error.HTTPError as exc:
        if exc.code != 405:
            raise AssertionError(f"HEAD {apk_url} failed with HTTP {exc.code}") from exc

    if head_status is not None and head_status != 200:
        raise AssertionError(f"HEAD {apk_url} returned HTTP {head_status}, expected 200")

    get_req = urllib.request.Request(apk_url, method="GET")
    total_bytes = 0
    first_chunk = b""
    with urllib.request.urlopen(get_req, timeout=60) as gresp:
        get_status = gresp.status
        get_content_type = gresp.headers.get("Content-Type", "")
        while True:
            chunk = gresp.read(65536)
            if not chunk:
                break
            if len(first_chunk) < 4:
                first_chunk += chunk[: 4 - len(first_chunk)]
            total_bytes += len(chunk)

    if get_status != 200:
        raise AssertionError(f"GET {apk_url} returned HTTP {get_status}, expected 200")
    if total_bytes <= APK_MIN_BYTES:
        raise AssertionError(
            f"APK too small at {apk_url}: {total_bytes} bytes (must be > {APK_MIN_BYTES})"
        )
    if head_content_length is not None and head_content_length != total_bytes:
        raise AssertionError(
            f"APK Content-Length mismatch: HEAD={head_content_length}, GET={total_bytes}"
        )
    if first_chunk != APK_MAGIC:
        raise AssertionError(
            f"APK magic bytes invalid at {apk_url}: got {first_chunk!r}, expected {APK_MAGIC!r}"
        )
    if "text/html" in (get_content_type or "").lower():
        raise AssertionError(
            f"APK Content-Type must not be text/html (got {get_content_type!r})"
        )

    return {
        "root_url": root_url,
        "root_status": root_status,
        "apk_url": apk_url,
        "apk_status": get_status,
        "apk_bytes": total_bytes,
        "apk_content_type": get_content_type or head_content_type,
        "apk_magic_ok": True,
    }


# JS helper that recursively traverses light DOM AND open Shadow DOM so Flutter
# Web semantics and inputs are discovered reliably across Flutter versions.
_JS_COLLECT_SEMANTICS = r"""
() => {
  const results = [];
  const seen = new Set();
  const rootExists = {
    glassPane: false,
    flutterView: false,
    semanticsHost: false,
    canvasCount: 0,
  };

  function walk(node) {
    if (!node) return;
    if (node.nodeType === 1) {
      const tag = node.tagName ? node.tagName.toLowerCase() : '';
      if (tag === 'flt-glass-pane') rootExists.glassPane = true;
      if (tag === 'flutter-view') rootExists.flutterView = true;
      if (tag === 'flt-semantics-host') rootExists.semanticsHost = true;
      if (tag === 'canvas') rootExists.canvasCount += 1;

      const isSemantics =
        tag === 'flt-semantics' ||
        /^h[1-6]$/.test(tag) ||
        tag === 'input' ||
        tag === 'textarea' ||
        tag === 'button' ||
        node.hasAttribute('aria-label') ||
        node.hasAttribute('role');

      if (isSemantics && !seen.has(node)) {
        seen.add(node);
        const aria = (node.getAttribute('aria-label') || '').trim();
        const role = (node.getAttribute('role') || '').trim();
        const placeholder = (node.getAttribute('placeholder') || '').trim();
        const hasChildSemantics = Boolean(node.querySelector('flt-semantics'));
        let ownText = '';
        if (!hasChildSemantics && tag !== 'input' && tag !== 'textarea') {
          ownText = (node.textContent || '').trim();
        } else {
          for (const child of node.childNodes) {
            if (child.nodeType === 3) {
              ownText += child.textContent || '';
            }
          }
          ownText = ownText.trim();
        }
        const val = (tag === 'input' || tag === 'textarea') ? (node.value || '') : '';
        const text = aria || ownText || val || placeholder;
        const rect = node.getBoundingClientRect();
        if (text || role || tag === 'input' || tag === 'textarea') {
          results.push({
            tag,
            role,
            aria,
            text,
            val,
            placeholder,
            top: rect.top,
            bottom: rect.bottom,
            left: rect.left,
            right: rect.right,
            width: rect.width,
            height: rect.height,
          });
        }
      }
    }

    if (node.shadowRoot) {
      walk(node.shadowRoot);
    }
    const children = node.children || node.childNodes || [];
    for (let i = 0; i < children.length; i++) {
      walk(children[i]);
    }
  }

  walk(document.documentElement);
  return {
    meta: rootExists,
    viewport: { width: window.innerWidth, height: window.innerHeight },
    overflow: {
      docScrollWidth: document.documentElement.scrollWidth,
      bodyScrollWidth: document.body ? document.body.scrollWidth : 0,
      innerWidth: window.innerWidth,
    },
    nodes: results,
  };
}
"""


def get_semantics_snapshot(page: Page) -> dict[str, Any]:
    return page.evaluate(_JS_COLLECT_SEMANTICS)


def find_nodes(
    snapshot: dict[str, Any],
    needle: str,
    *,
    exact: bool = False,
    case_sensitive: bool = True,
    require_visible: bool = False,
) -> list[dict[str, Any]]:
    matches = []
    n_cmp = needle if case_sensitive else needle.lower()
    for node in snapshot["nodes"]:
        if require_visible and (node["width"] <= 0 or node["height"] <= 0):
            continue
        candidates = [
            node.get("text", ""),
            node.get("aria", ""),
            node.get("val", ""),
            node.get("placeholder", ""),
        ]
        matched = False
        for cand in candidates:
            if not cand:
                continue
            c_cmp = cand if case_sensitive else cand.lower()
            if exact:
                if c_cmp == n_cmp:
                    matched = True
                    break
            else:
                if n_cmp in c_cmp:
                    matched = True
                    break
        if matched:
            matches.append(node)
    return matches


def wait_for_text(
    page: Page,
    needle: str,
    *,
    timeout_s: float = 25.0,
    exact: bool = False,
    require_visible: bool = True,
) -> dict[str, Any]:
    deadline = time.monotonic() + timeout_s
    last_snap: dict[str, Any] | None = None
    while time.monotonic() < deadline:
        last_snap = get_semantics_snapshot(page)
        hits = find_nodes(
            last_snap, needle, exact=exact, require_visible=require_visible
        )
        if hits:
            return last_snap
        time.sleep(0.25)
    sample = []
    if last_snap:
        sample = [n["text"] for n in last_snap["nodes"] if n["text"]][:40]
    raise AssertionError(
        f"Timed out after {timeout_s}s waiting for semantics text {needle!r}. "
        f"Meta={last_snap['meta'] if last_snap else None}, sample={sample}"
    )


def assert_no_forbidden_errors(snapshot: dict[str, Any], context_label: str) -> None:
    all_text = "\n".join(n.get("text", "") for n in snapshot["nodes"])
    for bad in FORBIDDEN_ERROR_STRINGS:
        if bad in all_text:
            raise AssertionError(
                f"Forbidden error string {bad!r} found in UI during {context_label}"
            )


def assert_in_viewport(
    snapshot: dict[str, Any],
    needle: str,
    *,
    vp_width: int,
    vp_height: int,
    exact: bool = False,
    label: str | None = None,
) -> dict[str, Any]:
    hits = find_nodes(snapshot, needle, exact=exact, require_visible=True)
    if not hits:
        raise AssertionError(
            f"Control {label or needle!r} not found as visible semantics node"
        )
    for hit in hits:
        if (
            hit["top"] >= -1.0
            and hit["bottom"] <= vp_height + 1.0
            and hit["left"] >= -1.0
            and hit["right"] <= vp_width + 1.0
            and hit["width"] > 0
            and hit["height"] > 0
        ):
            return hit
    raise AssertionError(
        f"Control {label or needle!r} is OUTSIDE viewport ({vp_width}x{vp_height}): "
        f"rects={[(h['left'], h['top'], h['right'], h['bottom']) for h in hits]}"
    )


def click_semantic(
    page: Page,
    needle: str,
    *,
    exact: bool = False,
    prefer_role: str | None = None,
    index: int = 0,
    timeout_s: float = 10.0,
) -> dict[str, Any]:
    """Clicks the center of a visible Flutter semantics node via real mouse click."""
    snap = wait_for_text(page, needle, timeout_s=timeout_s, exact=exact, require_visible=True)
    hits = find_nodes(snap, needle, exact=exact, require_visible=True)
    if prefer_role:
        role_hits = [h for h in hits if h.get("role") == prefer_role]
        if role_hits:
            hits = role_hits
    # Prefer smaller/tighter clickable targets when wrapper nodes share text
    hits.sort(key=lambda h: (h["width"] * h["height"], h["top"], h["left"]))
    target = hits[min(index, len(hits) - 1)]
    cx = target["left"] + target["width"] / 2.0
    cy = target["top"] + target["height"] / 2.0
    page.mouse.click(cx, cy)
    return target


def verify_column_headers_order(
    snapshot: dict[str, Any],
    expected_headers: list[str],
    context_label: str,
) -> None:
    positions: list[tuple[str, float]] = []
    for hdr in expected_headers:
        hits = find_nodes(snapshot, hdr, exact=True, require_visible=True)
        if not hits:
            hits = find_nodes(snapshot, hdr, exact=False, require_visible=True)
        if not hits:
            raise AssertionError(
                f"[{context_label}] Missing required column header: {hdr!r}"
            )
        # Pick the topmost matching header node
        hits.sort(key=lambda h: (h["top"], h["left"]))
        positions.append((hdr, hits[0]["left"]))

    for idx in range(len(positions) - 1):
        h1, x1 = positions[idx]
        h2, x2 = positions[idx + 1]
        if not (x1 < x2):
            raise AssertionError(
                f"[{context_label}] Column header order violation: "
                f"{h1!r} (x={x1:.1f}) is not left of {h2!r} (x={x2:.1f}). "
                f"All={positions}"
            )


class TelemetryGuard:
    """Collects network, console, and uncaught JS errors across page lifecycle."""

    def __init__(self) -> None:
        self.page_errors: list[str] = []
        self.console_errors: list[str] = []
        self.http_5xx: list[str] = []
        self.http_auth_errors: list[str] = []
        self.failed_requests: list[str] = []

    def attach(self, page: Page) -> None:
        page.on("pageerror", lambda err: self.page_errors.append(str(err)))
        page.on("console", self._on_console)
        page.on("response", self._on_response)
        page.on("requestfailed", self._on_request_failed)

    def _on_console(self, msg: Any) -> None:
        if msg.type == "error":
            self.console_errors.append(msg.text)

    def _on_response(self, resp: Any) -> None:
        status = resp.status
        url = resp.url
        if status >= 500:
            self.http_5xx.append(f"HTTP {status} {url}")
        elif status in (401, 403):
            self.http_auth_errors.append(f"HTTP {status} {url}")

    def _on_request_failed(self, req: Any) -> None:
        failure = req.failure or ""
        # Ignore intentional aborts on reload/navigation
        if "ERR_ABORTED" in str(failure):
            return
        self.failed_requests.append(f"{req.url} ({failure})")

    def assert_clean(self, label: str) -> None:
        problems = []
        if self.page_errors:
            problems.append(f"pageerrors={self.page_errors}")
        if self.console_errors:
            problems.append(f"console_errors={self.console_errors}")
        if self.http_5xx:
            problems.append(f"http_5xx={self.http_5xx}")
        if self.http_auth_errors:
            problems.append(f"http_401_403={self.http_auth_errors}")
        if self.failed_requests:
            problems.append(f"failed_requests={self.failed_requests}")
        if problems:
            raise AssertionError(
                f"[{label}] Browser runtime/network errors detected: "
                + "; ".join(problems)
            )


def _normalize_pref_str(raw: str | None) -> str:
    if raw is None:
        return ""
    stripped = raw.strip()
    try:
        decoded = json.loads(stripped)
        if isinstance(decoded, str):
            return decoded
    except Exception:
        pass
    return stripped.strip('"')


def run_desktop_suite(
    context: BrowserContext,
    base_url: str,
    screenshot_dir: pathlib.Path | None,
) -> list[str]:
    checks: list[str] = []
    guard = TelemetryGuard()
    page = context.new_page()
    guard.attach(page)

    root_url = base_url.rstrip("/") + "/"
    resp = page.goto(root_url, wait_until="domcontentloaded", timeout=30000)
    if resp is None or resp.status != 200:
        raise AssertionError(
            f"Desktop navigation to {root_url} returned {resp.status if resp else None}"
        )

    # Clear storage on initial load to guarantee clean default test state
    page.evaluate("() => localStorage.clear()")
    page.reload(wait_until="domcontentloaded", timeout=30000)

    # 1. Wait for Flutter mount + semantics hydration
    snap = wait_for_text(page, "Anthropic (ANT)", timeout_s=30.0)
    meta = snap["meta"]
    if not (meta["glassPane"] or meta["flutterView"]):
        raise AssertionError(f"Flutter root element did not mount cleanly: {meta}")
    if len(snap["nodes"]) < 15:
        raise AssertionError(
            f"Accessibility semantics tree appears empty/broken ({len(snap['nodes'])} nodes)"
        )
    assert_no_forbidden_errors(snap, "desktop_initial_load")
    checks.append(
        f"Desktop Flutter mount & semantics hydrated ({len(snap['nodes'])} nodes, canvas={meta['canvasCount']})"
    )

    # 2. Verify pinned header controls within 1440x900 viewport bounds
    pinned_checks = [
        ("IPO Radar Monitor", False),
        ("Download APK", False),
        ("Refresh Now", False),
        ("30s", True),
        ("Auto", False),
        ("All", True),
    ]
    for needle, exact in pinned_checks:
        assert_in_viewport(snap, needle, vp_width=1440, vp_height=900, exact=exact)
    checks.append("Desktop pinned header controls verified within 1440x900 viewport bounds")

    # 3. Verify exact 6-column headers left-to-right & all seed recent companies + tie-breakers
    verify_column_headers_order(snap, RECENT_HEADERS, "desktop_recent_table")
    for company in REQUIRED_RECENT_COMPANIES:
        hits = find_nodes(snap, company, exact=False, require_visible=True)
        if not hits:
            raise AssertionError(f"Missing seed recent IPO row: {company!r}")

    # Verify tie-breaker row ordering vertically (Anthropic above Cerebras, Windward above Lycia)
    ant_y = min(h["top"] for h in find_nodes(snap, "Anthropic (ANT)", require_visible=True))
    cbrs_y = min(h["top"] for h in find_nodes(snap, "Cerebras Systems (CBRS)", require_visible=True))
    wwb_y = min(h["top"] for h in find_nodes(snap, "Windward Bio (WWB)", require_visible=True))
    lyca_y = min(h["top"] for h in find_nodes(snap, "Lycia Therapeutics (LYCA)", require_visible=True))
    if not (ant_y < cbrs_y < wwb_y < lyca_y):
        raise AssertionError(
            f"Default sort / tie-breaker Y-order invalid: "
            f"ANT={ant_y:.1f}, CBRS={cbrs_y:.1f}, WWB={wwb_y:.1f}, LYCA={lyca_y:.1f}"
        )
    checks.append(
        "Desktop Recently Listed 6-column exact order, 10 seed rows & same-date return tie-breakers verified"
    )

    # Verify pinned top chrome stays in viewport after vertical scroll on table
    page.mouse.move(720, 560)
    page.mouse.wheel(0, 600)
    time.sleep(0.4)
    snap_scrolled = get_semantics_snapshot(page)
    for needle, exact in [("IPO Radar Monitor", False), ("Download APK", False), ("Refresh Now", False), ("All", True)]:
        assert_in_viewport(
            snap_scrolled,
            needle,
            vp_width=1440,
            vp_height=900,
            exact=exact,
            label=f"{needle} (after scroll)",
        )
    # Scroll back to top before taking clean screenshot
    page.mouse.wheel(0, -800)
    time.sleep(0.35)
    checks.append("Desktop pinned header stays inside viewport after vertical table scroll")

    # Screenshot 1: Desktop Dark Mode Recently Listed
    if screenshot_dir is not None:
        page.mouse.move(10, 500)
        time.sleep(0.35)
        shot1 = screenshot_dir / "desktop_dark_recent.png"
        page.screenshot(path=str(shot1), full_page=False)

    # 4. Refresh Control Bar 30s preset -> localStorage persistence across reload
    click_semantic(page, "30s", exact=True)
    time.sleep(0.6)
    ls_before = page.evaluate(
        """() => ({
            val: localStorage.getItem('flutter.ipo_radar_refresh_interval_value'),
            unit: localStorage.getItem('flutter.ipo_radar_refresh_unit'),
            enabled: localStorage.getItem('flutter.ipo_radar_auto_refresh_enabled'),
        })"""
    )
    if str(ls_before["val"]) != "30" or _normalize_pref_str(ls_before["unit"]) != "seconds":
        raise AssertionError(
            f"Expected localStorage refresh 30 seconds after clicking 30s preset, got {ls_before}"
        )

    # Reload and verify persistence in both localStorage and rendered UI
    page.reload(wait_until="domcontentloaded", timeout=30000)
    snap_reloaded = wait_for_text(page, "Anthropic (ANT)", timeout_s=30.0)
    ls_after = page.evaluate(
        """() => ({
            val: localStorage.getItem('flutter.ipo_radar_refresh_interval_value'),
            unit: localStorage.getItem('flutter.ipo_radar_refresh_unit'),
        })"""
    )
    if str(ls_after["val"]) != "30" or _normalize_pref_str(ls_after["unit"]) != "seconds":
        raise AssertionError(
            f"localStorage refresh config did not persist after reload: {ls_after}"
        )
    # UI must show 'Seconds', 'Min 10s', countdown <= 00:30, and focused interval input == '30'
    has_min10s = bool(find_nodes(snap_reloaded, "Min 10s", exact=False, require_visible=True))
    has_seconds = bool(find_nodes(snap_reloaded, "Seconds", exact=False, require_visible=True))
    countdown_nodes = find_nodes(snap_reloaded, "Next in 00:", exact=False, require_visible=True)
    countdown_ok = False
    for cn in countdown_nodes:
        parts = cn["text"].split("Next in 00:")
        if len(parts) > 1 and len(parts[1]) >= 2 and parts[1][:2].isdigit():
            secs = int(parts[1][:2])
            if 1 <= secs <= 30:
                countdown_ok = True
                break
    # Focus the interval TextField (between Decrease and Increase buttons) to read its Flutter editing value
    dec_nodes = find_nodes(snap_reloaded, "Decrease refresh interval", require_visible=True)
    inc_nodes = find_nodes(snap_reloaded, "Increase refresh interval", require_visible=True)
    focused_val_ok = False
    if dec_nodes and inc_nodes:
        mid_x = (dec_nodes[0]["right"] + inc_nodes[0]["left"]) / 2.0
        mid_y = (dec_nodes[0]["top"] + dec_nodes[0]["bottom"]) / 2.0
        page.mouse.click(mid_x, mid_y)
        time.sleep(0.25)
        input_vals = page.evaluate(
            "() => Array.from(document.querySelectorAll('input')).map(i => i.value)"
        )
        focused_val_ok = "30" in input_vals
        # Blur input cleanly by pressing Escape
        page.keyboard.press("Escape")
        time.sleep(0.15)
    if not (has_min10s and has_seconds and countdown_ok and focused_val_ok):
        raise AssertionError(
            f"Reloaded UI did not reflect persisted 30s refresh config: "
            f"has_min10s={has_min10s}, has_seconds={has_seconds}, "
            f"countdown_ok={countdown_ok}, focused_val_ok={focused_val_ok}"
        )
    checks.append(
        "Refresh Control Bar 30s preset persisted to localStorage (val=30, unit=seconds) & hydrated after reload (input=30, Seconds, Min 10s, countdown<=00:30)"
    )

    # 5. Switch to Upcoming Watchlist tab -> verify 5 columns & companies & Pre-IPO
    click_semantic(page, "Upcoming Watchlist", exact=False)
    snap_upcoming = wait_for_text(page, "OpenAI", timeout_s=10.0)
    time.sleep(0.35)
    snap_upcoming = get_semantics_snapshot(page)
    verify_column_headers_order(snap_upcoming, UPCOMING_HEADERS, "desktop_upcoming_table")
    for company in REQUIRED_UPCOMING_COMPANIES:
        if not find_nodes(snap_upcoming, company, exact=False, require_visible=True):
            raise AssertionError(f"Missing upcoming watchlist company: {company!r}")
    if not find_nodes(snap_upcoming, "Pre-IPO", exact=False, require_visible=True):
        raise AssertionError("Missing 'Pre-IPO' badge on Upcoming Watchlist tab")
    checks.append(
        "Upcoming Watchlist tab verified: exact 5-column order, OpenAI/Databricks/Anduril/Canva/Lambda & Pre-IPO badges"
    )

    # 6. Toggle Light Mode -> capture Screenshot 3 -> toggle back to Dark Mode
    click_semantic(page, "Toggle Light/Dark Mode", exact=False)
    time.sleep(0.5)
    dark_pref_light = page.evaluate(
        "() => localStorage.getItem('flutter.ipo_radar_is_dark_mode')"
    )
    if dark_pref_light != "false":
        raise AssertionError(
            f"Expected flutter.ipo_radar_is_dark_mode=='false' in Light Mode, got {dark_pref_light!r}"
        )
    snap_light = get_semantics_snapshot(page)
    assert_no_forbidden_errors(snap_light, "desktop_light_upcoming")
    if screenshot_dir is not None:
        page.mouse.move(10, 500)
        time.sleep(0.45)
        shot3 = screenshot_dir / "desktop_light_upcoming.png"
        page.screenshot(path=str(shot3), full_page=False)

    # Toggle back to Dark Mode
    click_semantic(page, "Toggle Light/Dark Mode", exact=False)
    time.sleep(0.5)
    dark_pref_dark = page.evaluate(
        "() => localStorage.getItem('flutter.ipo_radar_is_dark_mode')"
    )
    if dark_pref_dark != "true":
        raise AssertionError(
            f"Expected flutter.ipo_radar_is_dark_mode=='true' after toggling back to Dark Mode, got {dark_pref_dark!r}"
        )
    checks.append("Light Mode <-> Dark Mode toggle verified & persisted cleanly")

    # 7. Toggle Split View -> verify both Recently Listed & Upcoming Watchlist simultaneously
    click_semantic(page, "Split View", exact=False)
    snap_split = wait_for_text(page, "Recently Listed IPOs", timeout_s=10.0)
    time.sleep(0.4)
    snap_split = get_semantics_snapshot(page)
    for token in ["Recently Listed IPOs", "Upcoming Watchlist", "Anthropic (ANT)", "OpenAI", "Pre-IPO"]:
        if not find_nodes(snap_split, token, exact=False, require_visible=True):
            raise AssertionError(f"Split View missing expected visible content: {token!r}")
    assert_no_forbidden_errors(snap_split, "desktop_dark_split")
    if screenshot_dir is not None:
        page.mouse.move(10, 500)
        time.sleep(0.45)
        shot2 = screenshot_dir / "desktop_dark_split.png"
        page.screenshot(path=str(shot2), full_page=False)
    checks.append("Desktop Split View verified: Recently Listed & Upcoming Watchlist visible simultaneously")

    # 8. Open Settings modal -> verify controls -> close cleanly
    click_semantic(page, "Data Source & Settings", exact=False)
    snap_settings = wait_for_text(page, "Data Source & App Settings", timeout_s=10.0)
    time.sleep(0.35)
    snap_settings = get_semantics_snapshot(page)
    for field in [
        "Demo / Seed Data",
        "Live Endpoint (JSON/REST)",
        "API Endpoint URL",
        "Bearer Token / API Key (Optional)",
        "Latest Android APK URL",
        "Test Connection",
        "Download Latest APK",
        "Save Settings",
        "Cancel",
    ]:
        if not find_nodes(snap_settings, field, exact=False, require_visible=True):
            raise AssertionError(f"Settings modal missing expected control/label: {field!r}")
    assert_no_forbidden_errors(snap_settings, "desktop_settings_modal")

    click_semantic(page, "Cancel", exact=True)
    time.sleep(0.4)
    snap_after_close = get_semantics_snapshot(page)
    if find_nodes(snap_after_close, "Data Source & App Settings", exact=False, require_visible=True):
        raise AssertionError("Settings modal did not close after clicking Cancel")
    checks.append("Settings modal verified (Demo/Live toggle, Endpoint URL, API Key, APK URL) & closed cleanly")

    guard.assert_clean("desktop_1440x900")
    page.close()
    return checks


def run_mobile_suite(
    context: BrowserContext,
    base_url: str,
    screenshot_dir: pathlib.Path | None,
) -> list[str]:
    checks: list[str] = []
    guard = TelemetryGuard()
    page = context.new_page()
    guard.attach(page)

    root_url = base_url.rstrip("/") + "/"
    resp = page.goto(root_url, wait_until="domcontentloaded", timeout=30000)
    if resp is None or resp.status != 200:
        raise AssertionError(
            f"Mobile navigation to {root_url} returned {resp.status if resp else None}"
        )

    page.evaluate("() => localStorage.clear()")
    page.reload(wait_until="domcontentloaded", timeout=30000)

    snap = wait_for_text(page, "Anthropic (ANT)", timeout_s=30.0)
    assert_no_forbidden_errors(snap, "mobile_initial_load")

    # 1. Verify zero horizontal document overflow
    ov = snap["overflow"]
    if ov["docScrollWidth"] > ov["innerWidth"] + 1 or ov["bodyScrollWidth"] > ov["innerWidth"] + 1:
        raise AssertionError(
            f"Mobile 390x844 horizontal document overflow detected: {ov}"
        )

    # 2. Verify pinned top controls within 390x844 viewport bounds
    for needle in ["IPO Radar Monitor", "Download Latest Android APK", "Refresh Now"]:
        assert_in_viewport(snap, needle, vp_width=390, vp_height=844, exact=False)
    checks.append("Mobile 390x844 zero horizontal overflow & pinned top controls within viewport bounds")

    # 3. Toggle mobile Card View via its dedicated accessible button -> verify stacked cards
    click_semantic(page, "Switch to Card view", exact=False, prefer_role="button")
    snap_cards = wait_for_text(page, "IPO: $68.00", timeout_s=10.0)
    time.sleep(0.4)
    snap_cards = get_semantics_snapshot(page)
    for expected in [
        "Anthropic (ANT)",
        "Claude 4.5 Enterprise & Agentic Suite",
        "IPO: $68.00",
        "Cerebras Systems (CBRS)",
    ]:
        if not find_nodes(snap_cards, expected, exact=False, require_visible=True):
            raise AssertionError(f"Mobile Card View missing expected card text: {expected!r}")
    ov_cards = snap_cards["overflow"]
    if ov_cards["docScrollWidth"] > ov_cards["innerWidth"] + 1:
        raise AssertionError(
            f"Mobile Card View horizontal document overflow detected: {ov_cards}"
        )
    assert_no_forbidden_errors(snap_cards, "mobile_dark_cards")

    if screenshot_dir is not None:
        page.mouse.move(10, 500)
        time.sleep(0.35)
        shot4 = screenshot_dir / "mobile_dark_cards.png"
        page.screenshot(path=str(shot4), full_page=False)
    checks.append("Mobile 390x844 stacked Card View toggled & verified cleanly")

    guard.assert_clean("mobile_390x844")
    page.close()
    return checks


def parse_args(argv: list[str]) -> argparse.Namespace:
    repo_root = pathlib.Path(__file__).resolve().parent.parent
    parser = argparse.ArgumentParser(
        description="Headless Chromium E2E verifier for IPO Radar Monitor"
    )
    parser.add_argument(
        "--url",
        default=None,
        help="Target base URL (e.g. https://ipo-radar.epmocdstesting.xyz). "
        "If omitted, serves --web-dir on an ephemeral local HTTP server.",
    )
    parser.add_argument(
        "--web-dir",
        default=str(repo_root / "build" / "web"),
        help="Path to compiled Flutter web bundle when --url is omitted.",
    )
    parser.add_argument(
        "--screenshot-dir",
        default=None,
        help="Optional output directory to save the 4 full-window PNG screenshots.",
    )
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv or sys.argv[1:])
    server: _ThreadingHTTPServer | None = None
    screenshot_dir: pathlib.Path | None = None

    if args.screenshot_dir:
        screenshot_dir = pathlib.Path(args.screenshot_dir).resolve()
        screenshot_dir.mkdir(parents=True, exist_ok=True)

    try:
        if args.url:
            base_url = args.url.rstrip("/")
            print(f"[verify] Target URL (remote/live): {base_url}")
        else:
            web_dir = pathlib.Path(args.web_dir).resolve()
            server, base_url = start_local_server(web_dir)
            print(f"[verify] Serving {web_dir} locally at {base_url}")

        # Gate 1 & 2: Direct HTTP & APK binary probe
        http_info = probe_http_and_apk(base_url)
        print(
            f"[PASS] HTTP 200 on {http_info['root_url']} & APK probe OK "
            f"({http_info['apk_bytes']:,} bytes, "
            f"Content-Type={http_info['apk_content_type']!r}, magic=PK\\x03\\x04)"
        )

        # Gate 3, 4, 5: Headless Chromium Playwright E2E
        all_checks: list[str] = []
        with sync_playwright() as p:
            browser = p.chromium.launch(headless=True)
            try:
                desktop_ctx = browser.new_context(
                    viewport={"width": 1440, "height": 900},
                    device_scale_factor=1,
                )
                try:
                    desktop_checks = run_desktop_suite(
                        desktop_ctx, base_url, screenshot_dir
                    )
                    all_checks.extend(desktop_checks)
                finally:
                    desktop_ctx.close()

                mobile_ctx = browser.new_context(
                    viewport={"width": 390, "height": 844},
                    device_scale_factor=2,
                    is_mobile=True,
                    has_touch=True,
                )
                try:
                    mobile_checks = run_mobile_suite(
                        mobile_ctx, base_url, screenshot_dir
                    )
                    all_checks.extend(mobile_checks)
                finally:
                    mobile_ctx.close()
            finally:
                browser.close()

        for chk in all_checks:
            print(f"[PASS] {chk}")

        if screenshot_dir is not None:
            for name in [
                "desktop_dark_recent.png",
                "desktop_dark_split.png",
                "desktop_light_upcoming.png",
                "mobile_dark_cards.png",
            ]:
                path = screenshot_dir / name
                if not path.is_file() or path.stat().st_size == 0:
                    raise AssertionError(f"Expected screenshot missing or empty: {path}")
                print(f"[SHOT] {path} ({path.stat().st_size:,} bytes)")

        print(
            f"\n[SUCCESS] All {len(all_checks) + 2} Playwright & HTTP verification gates passed!"
        )
        return 0
    except Exception as exc:
        print(f"\n[FAIL] Verification failed: {exc}", file=sys.stderr)
        return 1
    finally:
        if server is not None:
            server.shutdown()
            server.server_close()


if __name__ == "__main__":
    raise SystemExit(main())
