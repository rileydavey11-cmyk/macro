#!/usr/bin/env bash
set -euo pipefail

# Permit this codespace's exact forwarding hostname during Vite development.
export __VITE_ADDITIONAL_SERVER_ALLOWED_HOSTS="${CODESPACE_NAME}-3000.${GITHUB_CODESPACES_PORT_FORWARDING_DOMAIN}"
export PORT=3000

# Lifecycle commands can run before a login shell loads the Nix profile.
if ! command -v nix >/dev/null; then
  export PATH="$HOME/.nix-profile/bin:/nix/var/nix/profiles/default/bin:$PATH"
fi

if ! command -v nix >/dev/null; then
  if (( EUID == 0 )); then
    echo "This shell is running as root. Run 'Codespaces: Rebuild Container' to load the preview branch's codespace user." >&2
    exit 1
  fi
  echo "Installing Nix for the Codespace user..."
  installer=$(mktemp)
  trap 'rm -f "$installer"' EXIT
  curl --fail --show-error --silent --location --retry 2 \
    https://releases.nixos.org/nix/nix-2.31.3/install --output "$installer"
  echo "c9289c896c8ec670134e74330aa466732d3d3b06f9cda9f0b593baf1345d6616  $installer" | sha256sum --check
  USER="$(id -un)" sh "$installer" --no-daemon --no-channel-add --no-modify-profile
fi

nix --version
nix --extra-experimental-features 'nix-command flakes' develop --command bash -eu -c '
  bun install --frozen-lockfile
  export MACRO_PREVIEW_WASM_PACK="$(command -v wasm-pack)"
  export MACRO_PREVIEW_TARGET_ROOT="$PWD/target"
  mkdir -p "$MACRO_PREVIEW_TARGET_ROOT"
  preview_bin="$PWD/.devcontainer/bin"
  cd apps/web
  PATH="$preview_bin:$PATH" RUSTC_WRAPPER= CARGO_INCREMENTAL=0 bun run dev:prepare
  export NODE_OPTIONS="${NODE_OPTIONS:+$NODE_OPTIONS }--import=$PWD/../../.devcontainer/vite-native-bindings.mjs"
  nohup bun run dev:server </dev/null > /tmp/macro-preview.log 2>&1 &
'

if ! curl --fail --silent --show-error --retry 25 --retry-connrefused \
    --retry-delay 2 --connect-timeout 2 --max-time 10 --retry-max-time 75 \
    --cacert infra/local/certs/ca.pem https://localhost:3000/app/ --output /dev/null; then
  tail -n 30 /tmp/macro-preview.log >&2
  exit 1
fi
echo "Macro preview is ready: https://${__VITE_ADDITIONAL_SERVER_ALLOWED_HOSTS}/app/"
