# quickAdapt

A Quickshell Wayland shell (niri) that adapts to what you're doing — watching
video, working with Claude, coding, reading mail — plus a Firefox extension
that tells it what's happening in the browser.

```
 niri IPC event stream ─┐
                         ├─► quickadaptd ──(daemon.sock, JSON lines)──► Quickshell shell
 Firefox extension ──────┘        ▲                                        │
   (native messaging,             └──────── browser-command ◄──────────────┘
    browser.sock)
```

- `daemon/`: `quickadaptd`, a Rust daemon. It tracks niri windows and workspaces and
  the browser's active tab, classifies the current **activity**, and pushes
  state to the shell. The same binary is also the Firefox native-messaging host.
- `shell/`: the Quickshell config. `services/Activity.qml` is the live connection;
  `bar/context/*` holds the per-activity bar sections.
- `extension/`: Firefox WebExtension. It reports the active tab (never private
  windows) and runs commands from the shell (`toggle-media`, `toggle-mute`, `focus-url`).

Activity kinds: `idle claude coding terminal video email chat browsing generic`.
Claude Code in a terminal is detected by walking the terminal's process tree
for a `claude` process; NixOS `.claude-wrapped` names are handled.

## Run

Development (live-edit the QML, cargo-built daemon):

```sh
nix develop                                 # quickshell, cargo, clippy, rust-analyzer, web-ext
(cd daemon && cargo build --release)
./scripts/install-native-host.sh            # registers ~/.mozilla/native-messaging-hosts/quickadapt.json
daemon/target/release/quickadaptd &         # the daemon
qs -p shell                                 # the shell
(cd extension && web-ext run)               # or about:debugging → Load Temporary Add-on
```

Packaged (`nix build` → `bin/quickadaptd`, `bin/quickadapt`, and the
native-host manifest under `lib/mozilla/native-messaging-hosts/`):

```nix
# in a NixOS config, with this flake as input `quickadapt`:
environment.systemPackages = [ quickadapt.packages.${system}.default ];
programs.firefox.nativeMessagingHosts.packages = [ quickadapt.packages.${system}.quickadaptd ];
```

Note: once this directory is a git repo, flakes only see files tracked by git,
so `git add` new files before `nix build`.

Debug: `quickadaptd state` prints the current snapshot;
`quickadaptd send '{"type":"browser-command","command":"toggle-media"}'`.

## Protocol (newline-delimited JSON over `$XDG_RUNTIME_DIR/quickadapt/`)

| socket        | direction       | message |
|---------------|-----------------|---------|
| `daemon.sock` | daemon → shell  | `{"type":"state","activity":{kind,label,detail},"focused":…,"browser":…,"workspaces":[…]}` sent on connect and on every change |
| `daemon.sock` | shell → daemon  | `{"type":"browser-command","command":…}` |
| `browser.sock`| host → daemon   | `{"type":"tab","url","title","audible","muted"}` |
| `browser.sock`| daemon → host   | browser commands; the host also sends `{"type":"resync"}` to the extension on (re)connect |
