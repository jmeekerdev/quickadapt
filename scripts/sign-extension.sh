#!/usr/bin/env bash
# Sign the Firefox extension as an *unlisted* add-on on AMO (not published;
# automated signing only) and print the resulting .xpi.
#
# Credentials (AMO → Developer Hub → Manage API Keys), never committed:
#   WEB_EXT_API_KEY / WEB_EXT_API_SECRET in the environment, or in
#   ~/.config/quickadapt/amo.env as
#     WEB_EXT_API_KEY=user:12345:67
#     WEB_EXT_API_SECRET=...
#
# AMO refuses to re-sign a version it has seen: bump "version" in
# extension/manifest.json before each signing.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
env_file="${XDG_CONFIG_HOME:-$HOME/.config}/quickadapt/amo.env"
if [[ -z "${WEB_EXT_API_KEY:-}" && -r "$env_file" ]]; then
  set -a; source "$env_file"; set +a
fi
: "${WEB_EXT_API_KEY:?set WEB_EXT_API_KEY or create $env_file}"
: "${WEB_EXT_API_SECRET:?set WEB_EXT_API_SECRET or create $env_file}"
export WEB_EXT_API_KEY WEB_EXT_API_SECRET

cd "$root/extension"
web_ext=(web-ext)
command -v web-ext >/dev/null || web_ext=(nix shell "$root#devShells.x86_64-linux.default" -c web-ext)
command -v web-ext >/dev/null || web_ext=(nix run nixpkgs#web-ext --)

"${web_ext[@]}" lint
"${web_ext[@]}" sign --channel unlisted --artifacts-dir web-ext-artifacts
ls -t web-ext-artifacts/*.xpi | head -1
