#!/bin/bash
set -e

PROM_DATA_DIR="${PROM_DATA_DIR:-/prometheus}"
PROM_CONFIG_DIR="/etc/prometheus"
mkdir -p "$PROM_DATA_DIR"

ADMIN_USER="${ADMIN_USER:-admin}"
if [ -z "$ADMIN_PASSWORD" ]; then
  echo "FATAL: ADMIN_PASSWORD env var must be set." >&2
  exit 1
fi

HASH=$(python3 -c "import os, bcrypt; print(bcrypt.hashpw(os.environ['ADMIN_PASSWORD'].encode(), bcrypt.gensalt()).decode())")

cat > "$PROM_CONFIG_DIR/web-config.yml" <<WEBCFG
basic_auth_users:
  ${ADMIN_USER}: ${HASH}
WEBCFG

if [ -n "$PROMETHEUS_CONFIG_B64" ]; then
  echo "Using PROMETHEUS_CONFIG_B64 supplied via environment."
  echo "$PROMETHEUS_CONFIG_B64" | base64 -d > "$PROM_CONFIG_DIR/prometheus.yml"
else
  echo "Generating default prometheus.yml (self-scrape only)."
  python3 - <<'PY'
import os
src = open('/etc/prometheus/prometheus.default.yml').read()
out = (
    src.replace('__ADMIN_USER__', os.environ['ADMIN_USER'])
       .replace('__ADMIN_PASSWORD__', os.environ['ADMIN_PASSWORD'])
       .replace('__SCRAPE_INTERVAL__', os.environ.get('PROMETHEUS_SCRAPE_INTERVAL', '15s'))
       .replace('__EVAL_INTERVAL__', os.environ.get('PROMETHEUS_EVALUATION_INTERVAL', '15s'))
       .replace('__SELF_PORT__', os.environ.get('PORT', '9090'))
)
open('/etc/prometheus/prometheus.yml', 'w').write(out)
PY
fi

LISTEN_PORT="${PORT:-9090}"
RETENTION_TIME="${PROMETHEUS_RETENTION_TIME:-15d}"
RETENTION_SIZE="${PROMETHEUS_RETENTION_SIZE:-0}"
LOG_LEVEL="${PROMETHEUS_LOG_LEVEL:-info}"

ARGS=(
  --config.file=/etc/prometheus/prometheus.yml
  --storage.tsdb.path="${PROM_DATA_DIR}"
  --storage.tsdb.retention.time="${RETENTION_TIME}"
  --web.console.libraries=/usr/share/prometheus/console_libraries
  --web.console.templates=/usr/share/prometheus/consoles
  --web.enable-lifecycle
  --web.config.file=/etc/prometheus/web-config.yml
  --web.listen-address="0.0.0.0:${LISTEN_PORT}"
  --log.level="${LOG_LEVEL}"
)

if [ "${RETENTION_SIZE}" != "0" ]; then
  ARGS+=(--storage.tsdb.retention.size="${RETENTION_SIZE}")
fi

if [ -n "${PROMETHEUS_EXTERNAL_URL}" ]; then
  ARGS+=(--web.external-url="${PROMETHEUS_EXTERNAL_URL}")
fi

if [ "${PROMETHEUS_ENABLE_ADMIN_API:-false}" = "true" ]; then
  ARGS+=(--web.enable-admin-api)
fi

if [ "${PROMETHEUS_ENABLE_REMOTE_WRITE_RECEIVER:-false}" = "true" ]; then
  ARGS+=(--web.enable-remote-write-receiver)
fi

echo "Starting Prometheus on 0.0.0.0:${LISTEN_PORT} ..."
exec /usr/local/bin/prometheus "${ARGS[@]}"
