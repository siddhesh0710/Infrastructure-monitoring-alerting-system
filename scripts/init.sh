#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

if [[ ! -f .env ]]; then
  cp .env.example .env
  echo "Created .env from .env.example. Edit GRAFANA_ADMIN_PASSWORD before starting."
else
  echo ".env already exists; leaving it unchanged."
fi

if [[ ! -f alertmanager/alertmanager.yml ]]; then
  cp alertmanager/alertmanager.yml.example alertmanager/alertmanager.yml
  echo "Created alertmanager/alertmanager.yml. Edit SMTP settings and recipient before starting."
else
  echo "alertmanager/alertmanager.yml already exists; leaving it unchanged."
fi

echo
echo "Local configuration initialized. These files are ignored by Git: .env and alertmanager/alertmanager.yml"
