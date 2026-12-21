#!/usr/bin/env bash
# Register quickadaptd as Firefox's "quickadapt" native-messaging host.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
bin="${1:-$root/daemon/target/release/quickadaptd}"
[[ -x "$bin" ]] || { echo "build first: (cd daemon && cargo build --release)" >&2; exit 1; }

dir="$HOME/.mozilla/native-messaging-hosts"
mkdir -p "$dir"
cat > "$dir/quickadapt.json" <<EOF
{
  "name": "quickadapt",
  "description": "quickAdapt activity bridge",
  "path": "$(realpath "$bin")",
  "type": "stdio",
  "allowed_extensions": ["quickadapt@local"]
}
EOF
echo "wrote $dir/quickadapt.json -> $bin"
