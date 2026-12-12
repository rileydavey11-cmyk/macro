#!/usr/bin/env bash
# Start the already-prepared web app without importing another Nix flake.
set -euo pipefail
cd "$(dirname "$0")/../apps/web"

shopt -s nullglob
candidates=(/nix/store/*-nodejs*-24.*/bin/node)
if command -v node >/dev/null; then
  candidates+=("$(command -v node)")
fi
for node_bin in "${candidates[@]}"; do
  if "$node_bin" -e 'process.exit(process.versions.node.split(".")[0] === "24" && typeof require("node:module").registerHooks === "function" && process.report.getReport().header.glibcVersionRuntime ? 0 : 1)'; then
    export PATH="$(dirname "$node_bin"):$PATH"
    vite_package=$("$node_bin" -p 'require.resolve("vite/package.json")')
    export PORT=3000
    export __VITE_ADDITIONAL_SERVER_ALLOWED_HOSTS="${CODESPACE_NAME:?}-3000.${GITHUB_CODESPACES_PORT_FORWARDING_DOMAIN:?}"
    export NODE_OPTIONS="${NODE_OPTIONS:+$NODE_OPTIONS }--import=$PWD/../../.devcontainer/vite-native-bindings.mjs"
    echo "When Vite is ready, open https://${__VITE_ADDITIONAL_SERVER_ALLOWED_HOSTS}/app/"
    exec "$node_bin" "$(dirname "$vite_package")/bin/vite.js" -c vite.config.ts
  fi
done
echo "The prepared preview needs its Linux Node 24 runtime. Run .devcontainer/start-preview.sh with bash to install the toolchain." >&2
exit 1
