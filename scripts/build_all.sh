#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
cd "${REPO_ROOT}"

APK_SOURCE="build/app/outputs/flutter-apk/app-release.apk"
WEB_APK_DIR="web/downloads"
WEB_APK_TARGET="${WEB_APK_DIR}/ipo-radar-monitor-latest.apk"
BUNDLED_WEB_APK="build/web/downloads/ipo-radar-monitor-latest.apk"

echo "==> [1/5] Running flutter analyze..."
flutter analyze

echo "==> [2/5] Running full flutter test suite..."
flutter test

echo "==> [3/5] Building Android release APK..."
flutter build apk --release

if [[ ! -s "${APK_SOURCE}" ]]; then
  echo "ERROR: Expected release APK not found or empty at ${APK_SOURCE}" >&2
  exit 1
fi

echo "==> [4/5] Copying release APK into ${WEB_APK_TARGET}..."
mkdir -p "${WEB_APK_DIR}"
cp -f "${APK_SOURCE}" "${WEB_APK_TARGET}"

echo "==> [5/5] Building Flutter Web release bundle..."
flutter build web --release

if [[ ! -s "${BUNDLED_WEB_APK}" ]]; then
  echo "ERROR: Bundled Web APK not found or empty at ${BUNDLED_WEB_APK}" >&2
  exit 1
fi

APK_BYTES="$(stat -c%s "${APK_SOURCE}")"
WEB_APK_BYTES="$(stat -c%s "${BUNDLED_WEB_APK}")"
if [[ "${APK_BYTES}" -ne "${WEB_APK_BYTES}" ]]; then
  echo "ERROR: APK size mismatch (android=${APK_BYTES} bytes, web=${WEB_APK_BYTES} bytes)" >&2
  exit 1
fi

echo ""
echo "Build complete! Artifacts verified:"
echo "  - Android Release APK : ${APK_SOURCE} ($(du -h "${APK_SOURCE}" | cut -f1), ${APK_BYTES} bytes)"
echo "  - Bundled Web APK     : ${BUNDLED_WEB_APK} ($(du -h "${BUNDLED_WEB_APK}" | cut -f1), ${WEB_APK_BYTES} bytes)"
echo "  - Flutter Web Bundle  : build/web/"
