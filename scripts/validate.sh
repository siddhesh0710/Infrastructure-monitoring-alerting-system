#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

command -v docker >/dev/null 2>&1 || { echo "Docker is required." >&2; exit 1; }

echo "Checking Docker Compose configuration..."
GRAFANA_ADMIN_PASSWORD="validation-only-password-change-me" docker compose config --quiet

echo "Checking Prometheus configuration and alert rules..."
docker run --rm \
  -v "$ROOT_DIR/prometheus:/etc/prometheus:ro" \
  --entrypoint /bin/promtool \
  prom/prometheus:v3.17.0 \
  check config /etc/prometheus/prometheus.yml

echo "Checking Alertmanager example configuration..."
docker run --rm \
  -v "$ROOT_DIR/alertmanager/alertmanager.yml.example:/etc/alertmanager/alertmanager.yml:ro" \
  --entrypoint /bin/amtool \
  prom/alertmanager:v0.35.1 \
  check-config /etc/alertmanager/alertmanager.yml

echo "Configuration checks passed."
