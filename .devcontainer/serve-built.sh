#!/usr/bin/env bash
# Start the already-prepared web app without importing the Macro flake.
set -euo pipefail
cd "$(dirname "$0")/../apps/web"

runtime="$PWD/../../node_modules/.cache/macro-preview/node24"
shopt -s nullglob
candidates=("$runtime/bin/node")
if command -v node >/dev/null; then
  candidates+=("$(command -v node)")
fi
candidates+=(/nix/store/*-nodejs*24.*/bin/node)

node_bin=
for candidate in "${candidates[@]}"; do
  if [[ -x "$candidate" ]] && "$candidate" --input-type=module -e '
    import { usesGlibc } from "../../.devcontainer/vite-native-bindings.mjs";
    process.exit(process.versions.node.startsWith("24.") && usesGlibc ? 0 : 1);
  ' 2>/dev/null; then
    node_bin="$candidate"
    break
  fi
done

if [[ -z "$node_bin" ]]; then
  export PATH="$PATH:$HOME/.nix-profile/bin:/nix/var/nix/profiles/default/bin"
  if ! command -v nix-store >/dev/null; then
    echo "The prepared preview needs Node 24. This shell could find neither a compatible node nor nix-store." >&2
    exit 1
  fi
  # nodejs-slim_24.outPath from flake.lock's nixpkgs 241313f4e8e5.
  # Pin the binary cache paths so recovery does not need a nixpkgs checkout.
  case "$(uname -m)" in
    x86_64) node_hash=0nbp03038s33ck712yx9219gcj3a2sqm ;;
    aarch64) node_hash=px68283z70s7iadlccd6sclniknh9n1k ;;
    *) echo "No pinned preview runtime for $(uname -m)." >&2; exit 1 ;;
  esac
  echo "Requesting the prebuilt Node 24.18.0 preview runtime..."
  if ! mkdir -p "$(dirname "$runtime")" ||
     ! nix-store --realise --add-root "$runtime" "/nix/store/${node_hash}-nodejs-slim-24.18.0"; then
    df -h . /nix >&2
    df -i . /nix >&2
    exit 1
  fi
  node_bin="$runtime/bin/node"
fi

export PATH="$(dirname "$node_bin"):$PATH"
vite_package=$("$node_bin" -p 'require.resolve("vite/package.json")')
export PORT=3000
export __VITE_ADDITIONAL_SERVER_ALLOWED_HOSTS="${CODESPACE_NAME:?}-3000.${GITHUB_CODESPACES_PORT_FORWARDING_DOMAIN:?}"
export NODE_OPTIONS="${NODE_OPTIONS:+$NODE_OPTIONS }--import=$PWD/../../.devcontainer/vite-native-bindings.mjs"
echo "Starting Vite with $("$node_bin" --version). When ready, open https://${__VITE_ADDITIONAL_SERVER_ALLOWED_HOSTS}/app/"
exec "$node_bin" "$(dirname "$vite_package")/bin/vite.js" -c vite.config.ts
