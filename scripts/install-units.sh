#!/usr/bin/env bash
# Install systemd user units that run quickAdapt from this checkout.
# They hang off graphical-session.target, so start niri with `niri-session`.
#   quickadaptd.service       activity daemon (daemon/target/release/quickadaptd)
#   quickadapt-shell.service  Quickshell shell (live QML from ./shell)
# Both restart on crash. Logs: journalctl --user -u quickadaptd -u quickadapt-shell
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
units="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"
mkdir -p "$units"

# Pinned Quickshell from the flake; the out-link is also a GC root.
nix build --out-link "$root/.dev/quickshell" "$root#quickshell"
[[ -x "$root/daemon/target/release/quickadaptd" ]] ||
  (cd "$root/daemon" && nix develop "$root" -c cargo build --release)

cat > "$units/quickadaptd.service" <<EOF
[Unit]
Description=quickAdapt activity daemon
PartOf=graphical-session.target
After=graphical-session.target
Requisite=graphical-session.target

[Service]
ExecStart=$root/daemon/target/release/quickadaptd
Restart=on-failure
RestartSec=1

[Install]
WantedBy=graphical-session.target
EOF

cat > "$units/quickadapt-shell.service" <<EOF
[Unit]
Description=quickAdapt Quickshell shell
PartOf=graphical-session.target
After=graphical-session.target quickadaptd.service
Wants=quickadaptd.service
Requisite=graphical-session.target

[Service]
ExecStart=$root/.dev/quickshell/bin/qs -p $root/shell
Restart=on-failure
RestartSec=1

[Install]
WantedBy=graphical-session.target
EOF

systemctl --user daemon-reload
systemctl --user enable quickadaptd.service quickadapt-shell.service
echo "installed to $units; start niri with 'niri-session' to launch them"
