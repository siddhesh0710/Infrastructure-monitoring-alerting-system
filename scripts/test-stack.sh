#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

command -v curl >/dev/null 2>&1 || { echo "curl is required." >&2; exit 1; }

check_url() {
  local name="$1"
  local url="$2"
  if curl --silent --show-error --fail "$url" >/dev/null; then
    printf 'PASS  %s (%s)\n' "$name" "$url"
  else
    printf 'FAIL  %s (%s)\n' "$name" "$url" >&2
    return 1
  fi
}

BIND="127.0.0.1"
if [[ -f .env ]]; then
  # Read only the bind-address value; do not source a file that may contain secrets.
  CONFIGURED_BIND="$(grep -E '^MONITORING_BIND_ADDRESS=' .env | tail -n1 | cut -d= -f2- | tr -d '"' || true)"
  BIND="${CONFIGURED_BIND:-127.0.0.1}"
fi
BASE="http://${BIND}"
check_url "Prometheus ready" "$BASE:9090/-/ready"
check_url "Alertmanager ready" "$BASE:9093/-/ready"
check_url "Blackbox exporter metrics" "$BASE:9115/metrics"
check_url "Grafana health" "$BASE:3000/api/health"

printf '\nPrometheus targets:\n'
curl --silent --show-error "$BASE:9090/api/v1/targets" | head -c 1200
printf '\n\nStack smoke tests completed. Check /targets and Grafana dashboards for target-level health.\n'
