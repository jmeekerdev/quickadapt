#!/bin/sh
# Run by `wl-paste --watch` on every clipboard change (see ClipHistory.qml).
# Saves the new selection to $1/<hash> and prints "kind<TAB>hash<TAB>mime"
# for the shell to index. Text wins over images; anything else is ignored.
# Selections a password manager marks as secret are never stored.
dir=$1
cat >/dev/null   # wl-paste hands us one type on stdin; we choose our own below

# wl-clipboard 2.2+: "data", "nil" (cleared), "clear" or "sensitive".
[ "${CLIPBOARD_STATE:-data}" = data ] || exit 0
types=$(wl-paste -n -l 2>/dev/null) || exit 0
case "$types" in *x-kde-passwordManagerHint*) exit 0 ;; esac

kind=text mime=text/plain
if ! printf '%s\n' "$types" | grep -qE '^(text/plain|UTF8_STRING|STRING|TEXT)'; then
  mime=$(printf '%s\n' "$types" | grep -m1 -E '^image/(png|jpeg|webp|gif)$') || exit 0
  kind=image
fi

tmp="$dir/.incoming.$$"
if [ "$kind" = text ]; then wl-paste -n -t text >"$tmp"; else wl-paste -n -t "$mime" >"$tmp"; fi
# Empty or whitespace-only text isn't worth keeping; neither is anything over 16 MB.
if [ ! -s "$tmp" ] || [ "$(wc -c <"$tmp")" -gt 16777216 ] ||
   { [ "$kind" = text ] && ! grep -q '[^[:space:]]' "$tmp"; }; then
  rm -f "$tmp"; exit 0
fi
hash=$(sha1sum "$tmp" | cut -c1-16)
mv -f "$tmp" "$dir/$hash"
printf '%s\t%s\t%s\n' "$kind" "$hash" "$mime"
