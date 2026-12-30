#!/usr/bin/env bash
# `quickadapt-claude-hooks [DAEMON]` points every quickAdapt hook in
# ~/.claude/settings.json at DAEMON (default: quickadaptd on PATH).
# Only hooks whose command runs `quickadaptd claude-hook` are touched;
# everything else in the file is kept as it is.
set -euo pipefail

daemon="${1:-$(command -v quickadaptd || true)}"
if [ -z "$daemon" ]; then
  echo "quickadapt-claude-hooks: quickadaptd isn't on PATH; pass its path" >&2
  exit 1
fi
f="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/settings.json"
if [ -L "$f" ]; then
  echo "quickadapt-claude-hooks: $f is a symlink (managed elsewhere?); not adding hooks" >&2
  exit 0
fi
mkdir -p "$(dirname "$f")"
[ -s "$f" ] || echo '{}' > "$f"
jq --arg cmd "$daemon claude-hook 2>/dev/null || true" '
  def strip: map(.hooks |= map(select((.command // "") | test("quickadaptd claude-hook") | not)))
             | map(select(.hooks | length > 0));
  def ours($m): (if $m then { matcher: $m } else {} end)
                + { hooks: [ { type: "command", command: $cmd, timeout: 2 } ] };
  .hooks = (.hooks // {})
  | reduce (["SessionStart", null], ["UserPromptSubmit", null], ["PostToolUse", "*"],
            ["Notification", null], ["Stop", null], ["SessionEnd", null]) as [$e, $m]
      (.; .hooks[$e] = (((.hooks[$e] // []) | strip) + [ ours($m) ]))
' "$f" > "$f.quickadapt-tmp"
if cmp -s "$f" "$f.quickadapt-tmp"; then rm "$f.quickadapt-tmp"
else mv "$f.quickadapt-tmp" "$f"; echo "quickadapt-claude-hooks: updated $f"; fi
