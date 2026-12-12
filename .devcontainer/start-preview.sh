#!/usr/bin/env bash
set -euo pipefail

# Permit this codespace's exact forwarding hostname during Vite development.
export __VITE_ADDITIONAL_SERVER_ALLOWED_HOSTS="${CODESPACE_NAME}-3000.${GITHUB_CODESPACES_PORT_FORWARDING_DOMAIN}"
export PORT=3000

nix --extra-experimental-features 'nix-command flakes' develop --command bash -eu -c '
  bun install --frozen-lockfile
  cd apps/web
  bun run dev:prepare
  nohup bun run dev:server </dev/null > /tmp/macro-preview.log 2>&1 &
'

if ! curl --fail --silent --show-error --retry 25 --retry-connrefused \
    --retry-delay 2 --connect-timeout 2 --max-time 10 --retry-max-time 75 \
    --cacert infra/local/certs/ca.pem https://localhost:3000/app/ --output /dev/null; then
  tail -n 30 /tmp/macro-preview.log >&2
  exit 1
fi
echo "Macro preview is ready: https://${__VITE_ADDITIONAL_SERVER_ALLOWED_HOSTS}/app/"
