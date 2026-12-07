#!/usr/bin/env bash
# ==============================================================================
# IPO Radar Monitor — EPMOC Testing Server Deployment Script
# Server:       91.98.33.145 (SSH alias: epmoc)
# Remote Path:  /opt/ipo-radar
# Container:    ipo-radar-frontend (on shared Docker bridge app_network)
# Loopback:     127.0.0.1:8092 -> container:80
# Live URL:     https://ipo-radar.epmocdstesting.xyz
# APK URL:      https://ipo-radar.epmocdstesting.xyz/downloads/ipo-radar-monitor-latest.apk
#
# Reverse Proxy Architecture (EPMOC):
#   Nginx Proxy Manager (nginx-proxy-manager) routes proxy hosts via app_network
#   and stores configs in /data/nginx/proxy_host/<N>.conf.
#   Let's Encrypt certificates are issued with certbot inside nginx-proxy-manager
#   (webroot /data/letsencrypt-acme-challenge) and auto-renewed daily via
#   /etc/cron.daily/npm-certbot-renew.
#
# Usage:
#   ./scripts/deploy_epmoc.sh              # Full verify -> build -> sync -> deploy -> NPM/TLS -> live check
#   ./scripts/deploy_epmoc.sh --tls-only   # Check DNS, provision/upgrade Let's Encrypt TLS & verify HTTPS
#   ./scripts/deploy_epmoc.sh --verify-only # Run live endpoint checks only (no build/sync)
# ==============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
cd "${REPO_ROOT}"

REMOTE_HOST="${EPMOC_SSH_HOST:-epmoc}"
REMOTE_IP="${EPMOC_SERVER_IP:-91.98.33.145}"
REMOTE_DIR="${EPMOC_REMOTE_DIR:-/opt/ipo-radar}"
DOMAIN="${IPO_RADAR_DOMAIN:-ipo-radar.epmocdstesting.xyz}"
LIVE_URL="https://${DOMAIN}"
CONTAINER_NAME="ipo-radar-frontend"
HOST_LOOPBACK_PORT="${IPO_RADAR_HOST_PORT:-8092}"
NPM_CONTAINER="nginx-proxy-manager"

APK_SOURCE="build/app/outputs/flutter-apk/app-release.apk"
WEB_APK_DIR="web/downloads"
WEB_APK_TARGET="${WEB_APK_DIR}/ipo-radar-monitor-latest.apk"
BUNDLED_WEB_APK="build/web/downloads/ipo-radar-monitor-latest.apk"
APK_URL_PATH="/downloads/ipo-radar-monitor-latest.apk"

MODE="full"
REQUIRE_HTTPS=false

for arg in "$@"; do
  case "$arg" in
    --tls-only)
      MODE="tls-only"
      REQUIRE_HTTPS=true
      ;;
    --verify-only)
      MODE="verify-only"
      ;;
    --require-https)
      REQUIRE_HTTPS=true
      ;;
    -h|--help)
      sed -n '2,22p' "${BASH_SOURCE[0]}"
      exit 0
      ;;
    *)
      echo "ERROR: Unknown argument: $arg" >&2
      exit 1
      ;;
  esac
done

echo "================================================================="
echo "IPO Radar Monitor — EPMOC Deployment (${MODE})"
echo "  SSH Host   : ${REMOTE_HOST} (${REMOTE_IP})"
echo "  Remote Dir : ${REMOTE_DIR}"
echo "  Container  : ${CONTAINER_NAME} (127.0.0.1:${HOST_LOOPBACK_PORT} -> 80)"
echo "  Target URL : ${LIVE_URL}"
echo "  APK URL    : ${LIVE_URL}${APK_URL_PATH}"
echo "================================================================="

# ------------------------------------------------------------------------------
# Helper: Resolve domain IPv4 via public DNS (handles A and CNAME records)
# ------------------------------------------------------------------------------
resolve_domain_ip() {
  local target_domain="$1"
  if command -v dig >/dev/null 2>&1; then
    dig +short "${target_domain}" A @8.8.8.8 | grep -E '^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$' | tail -n 1 || true
  else
    getent ahostsv4 "${target_domain}" 2>/dev/null | awk '{print $1; exit}' || true
  fi
}

# ------------------------------------------------------------------------------
# Helper: Configure NPM proxy host non-destructively + Let's Encrypt certbot TLS
# ------------------------------------------------------------------------------
provision_npm_and_tls() {
  local dns_ip
  dns_ip="$(resolve_domain_ip "${DOMAIN}")"

  echo "==> [NPM] Checking DNS for ${DOMAIN}..."
  if [[ "${dns_ip}" == "${REMOTE_IP}" ]]; then
    echo "    DNS verified: ${DOMAIN} -> ${dns_ip}"
  else
    echo "    WARNING: ${DOMAIN} resolves to '${dns_ip:-<NXDOMAIN>}' (expected ${REMOTE_IP})."
  fi

  # Discover existing proxy host slot for DOMAIN or pick next free integer (<N>.conf)
  local slot_file
  slot_file="$(ssh "${REMOTE_HOST}" "docker exec ${NPM_CONTAINER} sh -c '
    existing=\$(grep -rlE \"server_name[[:space:]]+([^;]*[[:space:]])?${DOMAIN}([[:space:]]|;)\" /data/nginx/proxy_host/*.conf 2>/dev/null | head -n 1 || true)
    if [ -n \"\$existing\" ]; then
      basename \"\$existing\"
    else
      max_num=0
      for f in /data/nginx/proxy_host/*.conf; do
        [ -f \"\$f\" ] || continue
        n=\$(basename \"\$f\" .conf)
        case \"\$n\" in
          \"\"|*[!0-9]*) continue ;;
        esac
        if [ \"\$n\" -gt \"\$max_num\" ]; then
          max_num=\"\$n\"
        fi
      done
      echo \"\$((max_num + 1)).conf\"
    fi
  '")"
  slot_file="$(echo "${slot_file}" | tr -d '\r\n')"
  local slot_id="${slot_file%.conf}"
  echo "==> [NPM] Using proxy host config slot: /data/nginx/proxy_host/${slot_file} (existing hosts untouched)"

  # Check whether Let's Encrypt certificate already exists inside NPM
  local has_cert="no"
  if ssh "${REMOTE_HOST}" "docker exec ${NPM_CONTAINER} test -f /etc/letsencrypt/live/${DOMAIN}/fullchain.pem && docker exec ${NPM_CONTAINER} test -f /etc/letsencrypt/live/${DOMAIN}/privkey.pem"; then
    has_cert="yes"
    echo "==> [TLS] Existing Let's Encrypt certificate found for ${DOMAIN}"
  fi

  # Helper function to atomically write NPM vhost with backup + nginx -t rollback protection
  write_npm_vhost() {
    local vhost_mode="$1" # "http" or "https"
    local conf_content

    if [[ "${vhost_mode}" == "http" ]]; then
      conf_content=$(cat <<EOF
# ------------------------------------------------------------
# ${DOMAIN} (IPO Radar Monitor — HTTP + ACME webroot)
# Managed by scripts/deploy_epmoc.sh
# ------------------------------------------------------------
server {
  set \$forward_scheme http;
  set \$server         "${CONTAINER_NAME}";
  set \$port           80;

  listen 80;
  listen [::]:80;

  server_name ${DOMAIN};

  include /data/nginx/custom/waf_block.conf;

  access_log /data/logs/proxy-host-${slot_id}_access.log proxy;
  error_log /data/logs/proxy-host-${slot_id}_error.log warn;

  # Let's Encrypt ACME Challenge
  location ^~ /.well-known/acme-challenge/ {
    default_type "text/plain";
    root /data/letsencrypt-acme-challenge;
  }

  location / {
    resolver 127.0.0.11 valid=30s;
    proxy_set_header Upgrade \$http_upgrade;
    proxy_set_header Connection \$http_connection;
    proxy_http_version 1.1;

    proxy_set_header Host \$host;
    proxy_set_header X-Forwarded-Scheme \$scheme;
    proxy_set_header X-Forwarded-Proto  \$scheme;
    proxy_set_header X-Forwarded-For    \$proxy_add_x_forwarded_for;
    proxy_set_header X-Real-IP          \$remote_addr;
    proxy_pass \$forward_scheme://\$server:\$port;
  }
}
EOF
)
    else
      conf_content=$(cat <<EOF
# ------------------------------------------------------------
# ${DOMAIN} (IPO Radar Monitor — HTTPS + Self-Renewing Let's Encrypt)
# Managed by scripts/deploy_epmoc.sh
# ------------------------------------------------------------
server {
  set \$forward_scheme http;
  set \$server         "${CONTAINER_NAME}";
  set \$port           80;

  listen 80;
  listen [::]:80;

  server_name ${DOMAIN};

  access_log /data/logs/proxy-host-${slot_id}_access.log proxy;
  error_log /data/logs/proxy-host-${slot_id}_error.log warn;

  # Let's Encrypt ACME Challenge (used by daily /etc/cron.daily/npm-certbot-renew)
  location ^~ /.well-known/acme-challenge/ {
    default_type "text/plain";
    root /data/letsencrypt-acme-challenge;
  }

  location / {
    return 301 https://\$host\$request_uri;
  }
}

server {
  set \$forward_scheme http;
  set \$server         "${CONTAINER_NAME}";
  set \$port           80;

  listen 443 ssl;
  listen [::]:443 ssl;
  http2 on;

  server_name ${DOMAIN};

  # EPMOC WAF Protection & Exploit Filtering
  include /data/nginx/custom/waf_block.conf;

  # Self-renewing Let's Encrypt SSL (renewed daily via /etc/cron.daily/npm-certbot-renew)
  ssl_certificate /etc/letsencrypt/live/${DOMAIN}/fullchain.pem;
  ssl_certificate_key /etc/letsencrypt/live/${DOMAIN}/privkey.pem;

  # Security headers
  add_header Strict-Transport-Security "max-age=63072000; includeSubDomains; preload" always;
  add_header X-Content-Type-Options "nosniff" always;
  add_header X-Frame-Options "SAMEORIGIN" always;

  access_log /data/logs/proxy-host-${slot_id}_access.log proxy;
  error_log /data/logs/proxy-host-${slot_id}_error.log warn;

  location / {
    resolver 127.0.0.11 valid=30s;
    proxy_set_header Upgrade \$http_upgrade;
    proxy_set_header Connection \$http_connection;
    proxy_http_version 1.1;

    proxy_set_header Host \$host;
    proxy_set_header X-Forwarded-Scheme \$scheme;
    proxy_set_header X-Forwarded-Proto  \$scheme;
    proxy_set_header X-Forwarded-For    \$proxy_add_x_forwarded_for;
    proxy_set_header X-Real-IP          \$remote_addr;
    proxy_pass \$forward_scheme://\$server:\$port;
  }
}
EOF
)
    fi

    printf '%s\n' "${conf_content}" | ssh "${REMOTE_HOST}" "docker exec -i ${NPM_CONTAINER} sh -c '
      set -e
      TARGET=\"/data/nginx/proxy_host/${slot_file}\"
      BACKUP=\"/tmp/proxy_host_${slot_id}.conf.bak\"
      HAD_PRIOR=0
      if [ -f \"\$TARGET\" ]; then
        cp -f \"\$TARGET\" \"\$BACKUP\"
        HAD_PRIOR=1
      fi
      cat > \"\$TARGET\"
      chmod 644 \"\$TARGET\"
      if ! nginx -t; then
        echo \"ERROR: nginx -t failed; rolling back \$TARGET\" >&2
        if [ \"\$HAD_PRIOR\" -eq 1 ]; then
          mv -f \"\$BACKUP\" \"\$TARGET\"
        else
          rm -f \"\$TARGET\"
        fi
        exit 1
      fi
      rm -f \"\$BACKUP\"
      nginx -s reload
    '"
    echo "    Applied ${vhost_mode} proxy config at /data/nginx/proxy_host/${slot_file} and reloaded NPM."
  }

  # If certificate does not exist yet, deploy HTTP ACME vhost first and issue cert if DNS resolves
  if [[ "${has_cert}" == "no" ]]; then
    write_npm_vhost "http"

    if [[ "${dns_ip}" == "${REMOTE_IP}" ]]; then
      echo "==> [TLS] Issuing self-renewing Let's Encrypt ECDSA certificate for ${DOMAIN}..."
      ssh "${REMOTE_HOST}" "docker exec ${NPM_CONTAINER} /opt/certbot/bin/certbot certonly \
        --webroot -w /data/letsencrypt-acme-challenge \
        -d '${DOMAIN}' \
        --non-interactive --agree-tos --key-type ecdsa"

      if ssh "${REMOTE_HOST}" "docker exec ${NPM_CONTAINER} test -f /etc/letsencrypt/live/${DOMAIN}/fullchain.pem"; then
        has_cert="yes"
        echo "    Certificate issued and registered for daily auto-renewal via /etc/cron.daily/npm-certbot-renew."
      else
        echo "ERROR: certbot completed but certificate file not found for ${DOMAIN}." >&2
        exit 1
      fi
    else
      echo ""
      echo "================================================================="
      echo "ACTION REQUIRED: DNS NOT YET CONFIGURED FOR ${DOMAIN}"
      echo "  Create a CNAME (or A) record at your DNS registrar (GoDaddy):"
      echo "    Type : CNAME    Name : ${DOMAIN%%.*}    Value : epmocdstesting.xyz"
      echo "    (or Type: A, Name: ${DOMAIN%%.*}, Value: ${REMOTE_IP})"
      echo "  Once DNS resolves to ${REMOTE_IP}, run:"
      echo "    ./scripts/deploy_epmoc.sh --tls-only"
      echo "================================================================="
      if [[ "${REQUIRE_HTTPS}" == "true" ]]; then
        echo "ERROR: --tls-only / --require-https requested, but ${DOMAIN} does not resolve to ${REMOTE_IP} yet." >&2
        exit 1
      fi
      return 0
    fi
  fi

  # Upgrade / ensure full HTTPS + HTTP->HTTPS redirect vhost
  if [[ "${has_cert}" == "yes" ]]; then
    write_npm_vhost "https"

    # Verify renewal config exists and host daily renewal script is present
    ssh "${REMOTE_HOST}" "docker exec ${NPM_CONTAINER} test -f /etc/letsencrypt/renewal/${DOMAIN}.conf && test -x /etc/cron.daily/npm-certbot-renew"
    echo "    Verified certbot renewal profile (/etc/letsencrypt/renewal/${DOMAIN}.conf) + /etc/cron.daily/npm-certbot-renew."
  fi
}

# ------------------------------------------------------------------------------
# Helper: Verify live endpoints (HTTPS if DNS+TLS ready, else NPM HTTP via --resolve)
# ------------------------------------------------------------------------------
verify_live_endpoints() {
  local expected_apk_bytes="${1:-}"
  local dns_ip
  dns_ip="$(resolve_domain_ip "${DOMAIN}")"

  local has_cert="no"
  if ssh "${REMOTE_HOST}" "docker exec ${NPM_CONTAINER} test -f /etc/letsencrypt/live/${DOMAIN}/fullchain.pem"; then
    has_cert="yes"
  fi

  local base_url
  local curl_extra=()
  if [[ "${dns_ip}" == "${REMOTE_IP}" && "${has_cert}" == "yes" ]]; then
    base_url="https://${DOMAIN}"
    echo "==> [Verify] Probing live HTTPS endpoints at ${base_url}..."
  else
    base_url="http://${DOMAIN}"
    curl_extra=(--resolve "${DOMAIN}:80:${REMOTE_IP}")
    echo "==> [Verify] DNS/TLS pending; probing through EPMOC NPM via --resolve (${base_url} -> ${REMOTE_IP}:80)..."
  fi

  # 1. /health JSON check
  local health_body
  health_body="$(curl -fsS "${curl_extra[@]}" "${base_url}/health")"
  echo "    GET /health -> ${health_body}"
  echo "${health_body}" | grep -q '"status":"ok"'
  echo "${health_body}" | grep -q '"app":"ipo-radar-monitor"'

  # 2. Root SPA + Cache-Control header checks
  for path in "/" "/index.html" "/main.dart.js" "/flutter_bootstrap.js" "/flutter.js"; do
    local headers status
    headers="$(curl -fsSI "${curl_extra[@]}" "${base_url}${path}")"
    status="$(echo "${headers}" | awk 'NR==1{print $2}')"
    if [[ "${status}" != "200" ]]; then
      echo "ERROR: Expected HTTP 200 for ${base_url}${path}, got ${status}" >&2
      exit 1
    fi
    if ! echo "${headers}" | grep -iq '^cache-control:.*no-cache.*must-revalidate'; then
      echo "ERROR: Missing Cache-Control: no-cache, must-revalidate on ${base_url}${path}" >&2
      echo "${headers}" >&2
      exit 1
    fi
    echo "    HEAD ${path} -> HTTP ${status} (no-cache, must-revalidate OK)"
  done

  # 3. Bundled Android APK check
  local apk_headers apk_status apk_len
  apk_headers="$(curl -fsSI "${curl_extra[@]}" "${base_url}${APK_URL_PATH}")"
  apk_status="$(echo "${apk_headers}" | awk 'NR==1{print $2}')"
  if [[ "${apk_status}" != "200" ]]; then
    echo "ERROR: Expected HTTP 200 for ${base_url}${APK_URL_PATH}, got ${apk_status}" >&2
    exit 1
  fi
  if ! echo "${apk_headers}" | grep -iq '^content-type:.*application/vnd\.android\.package-archive'; then
    echo "ERROR: Wrong Content-Type for ${base_url}${APK_URL_PATH}" >&2
    echo "${apk_headers}" >&2
    exit 1
  fi
  if ! echo "${apk_headers}" | grep -iq '^content-disposition:.*attachment.*ipo-radar-monitor-latest\.apk'; then
    echo "ERROR: Missing Content-Disposition for ${base_url}${APK_URL_PATH}" >&2
    echo "${apk_headers}" >&2
    exit 1
  fi
  apk_len="$(echo "${apk_headers}" | awk -F': ' 'tolower($1)=="content-length"{gsub("\r",""); print $2}' | tail -n 1)"
  if [[ -z "${apk_len}" || "${apk_len}" -le 0 ]]; then
    echo "ERROR: Invalid APK Content-Length: '${apk_len}'" >&2
    exit 1
  fi
  if [[ -n "${expected_apk_bytes}" && "${apk_len}" != "${expected_apk_bytes}" ]]; then
    echo "ERROR: Live APK size (${apk_len}) != built APK size (${expected_apk_bytes})" >&2
    exit 1
  fi
  echo "    HEAD ${APK_URL_PATH} -> HTTP ${apk_status} (${apk_len} bytes, application/vnd.android.package-archive OK)"

  # 4. Zero-regression sanity check on an existing EPMOC peer app
  local peer_status
  peer_status="$(curl -s -o /dev/null -w '%{http_code}' https://epmocmanager.epmocdstesting.xyz/ || echo "000")"
  if [[ "${peer_status}" != "200" ]]; then
    echo "WARNING: Peer app health probe returned HTTP ${peer_status} for epmocmanager.epmocdstesting.xyz" >&2
  else
    echo "    Peer regression check (epmocmanager.epmocdstesting.xyz) -> HTTP ${peer_status} OK"
  fi
}

# ==============================================================================
# MODE DISPATCH
# ==============================================================================
if [[ "${MODE}" == "verify-only" ]]; then
  verify_live_endpoints ""
  exit 0
fi

if [[ "${MODE}" == "tls-only" ]]; then
  provision_npm_and_tls
  verify_live_endpoints ""
  echo ""
  echo "TLS provisioning and live HTTPS verification succeeded for ${LIVE_URL}"
  exit 0
fi

# ------------------------------------------------------------------------------
# STEP 1: Mandatory Pre-Deployment Verification Gate (0 issues, 100% full suite)
# ------------------------------------------------------------------------------
echo "==> [1/7] Running mandatory pre-deployment gate (flutter analyze + full flutter test)..."
flutter analyze
flutter test
echo "    Pre-deployment gate passed 100%."

# ------------------------------------------------------------------------------
# STEP 2: Build Release Android APK + Flutter Web Bundle
# ------------------------------------------------------------------------------
echo "==> [2/7] Building Android release APK..."
flutter build apk --release
if [[ ! -s "${APK_SOURCE}" ]]; then
  echo "ERROR: Release APK missing or empty at ${APK_SOURCE}" >&2
  exit 1
fi

echo "==> [3/7] Staging release APK and building Flutter Web release bundle..."
mkdir -p "${WEB_APK_DIR}"
cp -f "${APK_SOURCE}" "${WEB_APK_TARGET}"
flutter build web --release

# Ensure bundled web APK matches freshly built release APK byte-for-byte
mkdir -p "build/web/downloads"
cp -f "${APK_SOURCE}" "${BUNDLED_WEB_APK}"

APK_BYTES="$(stat -c%s "${APK_SOURCE}")"
WEB_APK_BYTES="$(stat -c%s "${BUNDLED_WEB_APK}")"
APK_SHA256="$(sha256sum "${APK_SOURCE}" | awk '{print $1}')"
WEB_APK_SHA256="$(sha256sum "${BUNDLED_WEB_APK}" | awk '{print $1}')"

if [[ "${APK_BYTES}" -ne "${WEB_APK_BYTES}" || "${APK_SHA256}" != "${WEB_APK_SHA256}" ]]; then
  echo "ERROR: Bundled APK integrity mismatch!" >&2
  exit 1
fi
echo "    APK verified (${APK_BYTES} bytes, sha256=${APK_SHA256:0:16}...)."

BUILD_ID="$(date -u +%Y%m%d%H%M%S)"
DEPLOYED_AT="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
cat <<EOF > build/web/version.json
{
  "app_name": "ipo_radar_monitor",
  "build_id": "${BUILD_ID}",
  "deployed_at": "${DEPLOYED_AT}",
  "domain": "${DOMAIN}",
  "apk_path": "${APK_URL_PATH}",
  "apk_bytes": ${APK_BYTES},
  "apk_sha256": "${APK_SHA256}"
}
EOF

# ------------------------------------------------------------------------------
# STEP 3: Sync Minimal Runtime Bundle to EPMOC (/opt/ipo-radar)
# ------------------------------------------------------------------------------
echo "==> [4/7] Syncing deployment bundle to ${REMOTE_HOST}:${REMOTE_DIR}..."
ssh "${REMOTE_HOST}" "mkdir -p '${REMOTE_DIR}'"
rsync -avz --delete \
  --include '/Dockerfile' \
  --include '/docker-compose.yml' \
  --include '/nginx.conf' \
  --include '/build/' \
  --include '/build/web/' \
  --include '/build/web/**' \
  --exclude '*' \
  "${REPO_ROOT}/" "${REMOTE_HOST}:${REMOTE_DIR}/"

# ------------------------------------------------------------------------------
# STEP 4: Rebuild and Restart Docker Container on EPMOC
# ------------------------------------------------------------------------------
echo "==> [5/7] Rebuilding and starting ${CONTAINER_NAME} on ${REMOTE_HOST}..."
ssh "${REMOTE_HOST}" "set -e
  docker network inspect app_network >/dev/null
  cd '${REMOTE_DIR}'
  docker compose build --no-cache frontend
  docker compose up -d
"

echo "    Waiting for ${CONTAINER_NAME} to become healthy..."
for i in $(seq 1 15); do
  HEALTH_STATE="$(ssh "${REMOTE_HOST}" "docker inspect -f '{{.State.Health.Status}}' ${CONTAINER_NAME} 2>/dev/null || echo starting" | tr -d '\r\n')"
  if [[ "${HEALTH_STATE}" == "healthy" ]]; then
    echo "    Container ${CONTAINER_NAME} is healthy."
    break
  fi
  if [[ "${i}" -eq 15 ]]; then
    echo "ERROR: Container ${CONTAINER_NAME} did not become healthy (state=${HEALTH_STATE})" >&2
    ssh "${REMOTE_HOST}" "docker logs --tail 50 ${CONTAINER_NAME}" >&2
    exit 1
  fi
  sleep 2
done

# Internal loopback verification on the VPS
ssh "${REMOTE_HOST}" "set -e
  curl -fsS http://127.0.0.1:${HOST_LOOPBACK_PORT}/health
  echo ''
  curl -fsSI http://127.0.0.1:${HOST_LOOPBACK_PORT}${APK_URL_PATH} | grep -iE '^(HTTP/|content-type:|content-disposition:|content-length:)'
"

# ------------------------------------------------------------------------------
# STEP 5: Non-Destructive Nginx Proxy Manager Config & Let's Encrypt TLS
# ------------------------------------------------------------------------------
echo "==> [6/7] Configuring Nginx Proxy Manager and Let's Encrypt TLS..."
provision_npm_and_tls

# ------------------------------------------------------------------------------
# STEP 6: Public / NPM Endpoint Verification
# ------------------------------------------------------------------------------
echo "==> [7/7] Verifying endpoints..."
verify_live_endpoints "${APK_BYTES}"

echo ""
echo "================================================================="
echo "Deployment complete for IPO Radar Monitor!"
echo "  Target URL : ${LIVE_URL}"
echo "  Health URL : ${LIVE_URL}/health"
echo "  APK URL    : ${LIVE_URL}${APK_URL_PATH} (${APK_BYTES} bytes)"
echo "  Build ID   : ${BUILD_ID}"
echo "================================================================="
