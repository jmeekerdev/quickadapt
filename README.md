# quickAdapt

> [!WARNING]
> **This is a vibe-coded project.** It was built mostly by an AI coding agent
> (Claude Code), steered by prompts and day-to-day use, not by a line-by-line
> human review. It works on its author's machine. Expect rough edges, read the
> code before you trust it with your session, and use it at your own risk.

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

Activity kinds: `idle claude coding terminal video email chat meeting browsing generic`.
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

Run at login (systemd user units, restart on crash, stop at logout). For a full
NixOS setup, from boot through a login screen to niri with the shell, see
[docs/nixos.md](docs/nixos.md).
On Arch Linux, `arch/` has packages for pacman; see [docs/arch.md](docs/arch.md).

```sh
(cd daemon && cargo build --release)
./scripts/install-units.sh      # quickadaptd.service + quickadapt-shell.service → graphical-session.target
# then start niri with `niri-session` (not plain `niri`), which activates graphical-session.target
systemctl --user restart quickadaptd        # pick up a rebuilt daemon
journalctl --user -fu quickadapt-shell      # QML logs
```

The shell unit runs `./shell` from the checkout, so QML edits hot-reload.

### Installing with Home Manager

`nix build` gives `bin/quickadaptd`, `bin/quickadapt` (the shell, run from a
store copy of `./shell`), `bin/qa`, and the native-host manifest under
`lib/mozilla/native-messaging-hosts/`. The Home Manager module installs these
and wires everything up, so nothing runs from the checkout:

```nix
# flake inputs
quickadapt.url = "github:jmeekerdev/quickadapt";   # or "git+file:///home/<you>/devel/quickAdapt"

# home-manager modules
imports = [ inputs.quickadapt.homeManagerModules.default ];
programs.quickadapt = {
  enable = true;                    # packages on PATH: quickadaptd, quickadapt, qa, quickadapt-dialog
  # systemd.enable = true;          # default: both user units, restart on crash
  # firefox.nativeMessagingHost = true;   # default: ~/.mozilla/native-messaging-hosts/quickadapt.json
  claude.hooks = true;              # merge the hooks into ~/.claude/settings.json at activation
  niri.bindings = true;             # write ~/.config/niri/quickadapt.kdl (calls the packaged qa)
};
```

The units are the same as `install-units.sh` writes, so switching from the
repo units over to the module needs some cleanup first:

- Run `systemctl --user disable quickadaptd quickadapt-shell` and remove the two
  files from `~/.config/systemd/user/`.
- Remove `~/.mozilla/native-messaging-hosts/quickadapt.json`, and the
  `~/.config/niri/quickadapt.kdl` symlink if `niri.bindings` is on. Home Manager
  won't overwrite files it doesn't own.

`claude.hooks` edits `settings.json` in place with jq. It only replaces hooks
that run `quickadaptd claude-hook`, and leaves other hooks and settings alone.
If Home Manager's `programs.firefox` manages the native-hosts directory, turn
`firefox.nativeMessagingHost` off and add the package to
`programs.firefox.nativeMessagingHosts` instead.

Without Home Manager, on NixOS: use the NixOS module, `nixosModules.default`. For a
config that isn't a flake, copy [`nix/quickadapt.nix`](nix/quickadapt.nix) into
`/etc/nixos` and import it. See [docs/nixos.md](docs/nixos.md#c-the-nixos-module-without-home-manager).

Note: once this directory is a git repo, flakes only see files tracked by git,
so `git add` new files before `nix build`.

Permanent Firefox install: release Firefox only keeps signed add-ons, so
`./scripts/sign-extension.sh` signs the extension as an **unlisted** AMO add-on
(not published). Put AMO API keys in `~/.config/quickadapt/amo.env`, bump
`version` in `extension/manifest.json` before each signing, then open the printed
`.xpi` in Firefox.

Debug: `quickadaptd state` prints the current snapshot;
`quickadaptd send '{"type":"browser-command","command":"toggle-media"}'`.

## Claude Code sessions

Claude Code hooks (in `~/.claude/settings.json`) run `quickadaptd claude-hook` on
`SessionStart`, `UserPromptSubmit`, `PostToolUse`, `Notification`, `Stop` and
`SessionEnd`. The daemon tracks each session as `working`, `waiting` (permission
prompt) or `idle`, and matches it to its niri window by process ancestry. The bar
shows one chip per session; click a chip to jump to that session's window. When a
session you're not looking at needs you, or finishes, a popup appears. These
popups ignore activity holding; only DND silences them. The hook strips prompts and tool
payloads, never blocks Claude, and is a no-op when the daemon isn't running.
An isolated Claude Code, such as with [Calypso](https://github.com/jmeekerdev/calypso),
gets only `claude.sock`: `sockets = [ "quickadapt/claude.sock" ]`. The daemon finds the
window by the process that connects, and takes nothing but texts from the hook.
The chip for the session you're looking at is hidden; the centre of the bar
already shows it.

## System, media, quick settings

Click the status pill (Wi-Fi, volume, brightness, battery) for quick settings:
toggles, sliders, Wi-Fi networks, and media controls. Volume and brightness
changes from any source show an OSD. Any MPRIS player shows a now-playing chip.

    qs -p shell ipc call sys volumeUp|volumeDown|mute|brightnessUp|brightnessDown|togglePanel|status

## Settings

`Mod+Ctrl+S`, or the tune button in quick settings, opens the settings window.
Changes apply as you make them:

- **Layouts**: bar and side dock for each activity, drawn as a small diagram.
  The activity you are editing is shown on screen while the page is open.
- **Notifications**: which activities hold notifications, how many pop up when
  holding ends, and a daily Do Not Disturb schedule. The schedule turns DND on
  at the start and off at the end, so you can still switch it by hand between.
- **Appearance**: the colour pair for each activity; whether other apps are
  light or dark (System, Dark, Light, or Auto on a daily schedule; written to
  dconf, which GTK, Qt 6, Firefox and Electron apps follow); and the wallpaper
  image, colour wash and darkening. Also `qa appTheme set dark|light|auto|system`.

Layouts are saved in `~/.config/quickadapt/layouts.json` (see Layouts below), and
the rest in `~/.config/quickadapt/settings.json`; both are re-read when edited by
hand:

    { "hold": ["video", "claude"], "replayMax": 3,
      "dndSchedule": { "enabled": true, "from": "22:00", "to": "07:00" },
      "accents": { "claude": ["#d97757", "#f0a35e"] } }

    qs -p shell ipc call settings toggle|get
    qs -p shell ipc call settings openPage layouts|notifications|appearance
    qs -p shell ipc call settings set replayMax 5      # any key, as JSON; null resets

## Notifications

The shell is the notification server. Popups appear under the right end of the
bar, except while you watch video, work in Claude Code, are in a call or have
Do Not Disturb on: then they wait quietly in the history, and when that ends
the last three (configurable) pop up with a card summing up the rest by app ("Slack 4 ·
Mail 2"). Critical notifications always pop up.

Notifications are grouped by app. A new popup from an app that already has one
on screen takes its place with a "+N" badge instead of adding to the stack. In
the notification centre (`Mod+N`) and the inbox dock, an app with several
notifications shows a header with a count and the newest card with the rest
stacked beneath; click the stack or the chevron to fan them out, or the header
✕ to dismiss the whole group.

    qs -p shell ipc call notifs toggleCenter|toggleDnd|clear|status
    qs -p shell ipc call notifs toggleGroup <app>

## Privacy indicators and calls

While an app records the microphone, uses the camera or captures the screen, a
pill in the bar shows an amber, green or blue dot for each; hover it to see
which apps. Capture is read from PipeWire, and processes that open
`/dev/video*` directly are also counted as camera users.

When a call app (Zoom, Teams, Discord, Slack, Signal and others) or a browser
captures the mic or camera, you are in a **call**. During a call, notifications
are held and summarised when it ends, the screen stays awake, and the pill
shows the call name and timer. When the call window is focused (or a Meet,
Zoom, Teams, Jitsi or Whereby tab), the bar centre shows the call with a mute
button. Mute acts on the default microphone, so it covers every app, and shows
an OSD. The launcher offers "Mute microphone" during a call.

    qs -p shell ipc call privacy toggleMic|forceMeeting|status

## System tray

Apps that use a StatusNotifierItem tray icon (nm-applet `--indicator`,
Discord, Steam, Syncthing and others) appear in a pill in the bar. Left click
activates the app, right click opens its menu, middle click runs its secondary
action, and scrolling is passed to the app. Menus are drawn in the shell's
style, and submenus open in place with a back row. Passive icons are hidden,
and an icon that needs attention shows a pulsing dot.

    qs -p shell ipc call tray list|close
    qs -p shell ipc call tray menu <id>

### Dialogs for Calypso

`quickadapt-dialog` shows the questions of Calypso, which isolates desktop
applications: the file picker, "open with", permissions, connections and screen sharing
(`shell/dialog.qml` and `shell/dialog/`). Calypso starts it for each question,
and it only passes on the answer. `niri/quickadapt.kdl` lets its window float.

On Arch Linux, `arch/quickadapt-dialog/PKGBUILD` builds `quickadapt-dialog-git` with only the
dialogs (`cd arch/quickadapt-dialog && makepkg -si`). Its niri window rule is in
`/usr/share/quickadapt-dialog/niri/dialog.kdl`, to `include` from niri's config.

## Key bindings

`niri/quickadapt.kdl` holds the niri bindings for quickAdapt: launcher (`Mod+D`),
clipboard history (`Mod+Ctrl+V`), quick settings (`Mod+S`), notifications
(`Mod+N`, `Mod+Shift+N` for Do Not Disturb), settings (`Mod+Ctrl+S`), the side dock (`Mod+\`, see
Layouts), lock, and the volume, brightness and media keys. Link it into niri
and include it:

    ln -s ~/devel/quickAdapt/niri/quickadapt.kdl ~/.config/niri/quickadapt.kdl
    echo 'include "quickadapt.kdl"' >> ~/.config/niri/config.kdl

They call `bin/qa <target> <function>`, a small wrapper around `qs ipc call` for
the running shell; run `bin/qa` alone to list every target and function.

### Focus ring in the activity's colours

Settings › Appearance › Window focus ring › Activity colours makes the shell
write `~/.config/niri/quickadapt-colors.kdl` with a focus-ring gradient from the
current activity's colour pair, red while Claude waits for you. niri reloads it
on each change. Include it last, so it wins over `config.kdl`'s own colours:

    echo 'include "quickadapt-colors.kdl"' >> ~/.config/niri/config.kdl

Turned back off, the file is left holding only a comment, so the include still
loads and `config.kdl`'s colours apply. The ring's width and the inactive
colour stay in `config.kdl`.

### Terminals in their activity's colours

Settings › Appearance › Terminal colours › Activity colours gives each kitty
and Alacritty window its own activity's look: the background tinted toward
the activity's colour at a slight transparency (`termOpacity` in
`settings.json`, default 0.92), and the cursor and selection in that colour.
The cursor turns red while Claude waits for you in that window. The 16 ANSI
colours are left alone. The daemon changes a window only when its activity
changes, and puts the terminal's own colours back when this is turned off.

Alacritty needs nothing more. kitty needs remote control on, in `kitty.conf`
(then open new kitty windows):

    allow_remote_control socket-only
    listen_on unix:@kitty
    dynamic_background_opacity yes

`socket-only` takes commands only from the socket (programs of your own user),
never from text printed in the terminal. kitty adds its PID to the socket
name, which is how the daemon finds the right window. Reloading kitty's config
puts its own colours back, without telling anyone, so the daemon sends kitty
windows their colours again every 5 seconds. Alacritty keeps them across a
reload.

## Launcher

Click the activity badge, or press `Mod+D` (see Key bindings). Apps are ranked by how often and how recently you use them
(`~/.local/state/quickadapt/launcher.json`). Above them are actions for what
you're doing: jump to a Claude session that needs you, a terminal or a new
Claude session in the focused session's project, media controls. System
actions (lock, suspend, Do Not Disturb, keep awake, quick settings) appear when
searched for. `ipc call launcher search <text>` opens it pre-filled.

### Clipboard history

`Mod+Ctrl+V` (or `qa clipboard open`, or searching "clipboard" in the launcher)
opens the launcher on clipboard history. Type to filter (every word must
match), `Enter` copies the entry back, `Ctrl+P` pins it (pinned entries stay
on top and are never pruned), `Shift+Delete` forgets it, and `Backspace` on an
empty search goes back to apps.

The shell runs `wl-paste --watch` (wl-clipboard comes with the packaged
Quickshell) and keeps text and images (PNG, JPEG, WebP, GIF) in
`~/.local/state/quickadapt/clipboard/`, the newest 150 plus anything pinned.
Copies that a password manager marks as secret are never stored. Pause
recording with the launcher's "Pause clipboard history" action or
`qa clipboard pause` / `resume`; `qa clipboard clear` forgets everything but
pinned entries.

## Layouts

The screen layout follows the activity too. Some activities put a side dock on
the side of the screen your focused window is on, so reaching it never crosses
(and focuses) another window. The bar stays up everywhere by default; a fullscreen
window (a fullscreen video, say) covers it, and `autohide` tucks it away
entirely:

| Activity | Bar | Dock |
|---|---|---|
| Claude | full | peek: every session, the ones that need you first |
| coding, terminal | full | peek: CPU and memory graphs, temperature, Claude sessions |
| email, chat | full | peek: date, month calendar, recent notifications |
| video | full | peek: now playing, seek, transport, volume |
| call (the call window focused) | full | rail: call timer, big mute button, mic and output volume, what's being captured, held notifications |
| browsing | full | peek: the current tab (copy its link, or as Markdown) and recent clipboard entries |
| anything else | full | none |

A **peek** is a thin glowing strip on the screen's frame, so it covers
nothing; it breathes while Claude works and pulses red when a session needs
you. A **rail** is a slim column of live icons floating over the window
edge; neither reserves space, so windows never shift when it comes and goes. Hover
either to slide the full panel out over your windows. `Mod+\` (`qa layout
toggle`) opens it from the keyboard, `Mod+Shift+\` (`qa layout pin`, or the
pin in the panel) keeps it open and makes room for it, and `Mod+Ctrl+\`
(`qa layout hide`) tucks the dock away until pressed again.

An auto-hiding bar reserves no space and leaves a small accent lip at the top
edge; touch the top edge to bring it back. It also comes back while Claude
needs you or a shell panel is open.

The layout waits about half a second after the activity changes, so a quick
alt-tab doesn't reshuffle every window. To change it, use the Layouts page in Settings (`Mod+Ctrl+S`), or write
`~/.config/quickadapt/layouts.json`; it is re-read when saved, and each entry
replaces that activity's defaults:

    {
      "coding": { "dock": { "edge": "left", "panel": "dev", "rest": "rail" } },
      "video":  { "bar": "full", "dock": null },
      "browsing": { "dock": { "edge": "right", "panel": "media", "rest": "peek" } }
    }

`bar` is `full` or `autohide`; `panel` is `claude`, `dev`, `inbox`, `media`,
`meeting` or `browse`; the call layout's key is `meeting`;
`edge` is `auto` (beside the focused window, the default), `left` or `right`;
`rest` is `peek` or `rail`. `qa layout preview <activity>` shows an activity's
layout without switching to it (`qa layout preview ""` to stop), and
`qa layout get` prints the current one. `qa layout set <activity> '<json>'` stores one
(`null` for the default).

## Wallpaper

The shell draws the wallpaper itself, on niri's background layer: three soft
pools of light in the current activity's colours (coral for Claude, blue for
coding, red for video, and so on). When the activity changes they ease to a
new arrangement, a different one for each activity, then hold still, so an
idle desktop costs nothing to draw. A darker copy fills the overview backdrop
(the `layer-rule` in `niri/quickadapt.kdl` puts it there). Drop any other
wallpaper program, such as swaybg, from `spawn-at-startup`.

To put the light over a picture:

    qa wallpaper set ~/Pictures/wall.jpg
    qa wallpaper setTint 0.45     # 0..1, how strongly the activity colours show
    qa wallpaper setDim 0.25      # 0..1, how much to darken the picture
    qa wallpaper clear            # back to the generative wallpaper

Settings are kept in `~/.local/state/quickadapt/wallpaper.json`.

## Idle and lock screen

When idle (and no inhibitor applies), the screen dims at 4 min, locks at 5 min,
and the monitors switch off 30 s after locking. Inhibitors: the "Awake" toggle,
playing video, a call, or any app's own idle inhibitor. The lock uses the PAM service
`quickadapt` if `/etc/pam.d/quickadapt` exists (the Arch package installs it), and
else `swaylock` (`security.pam.services.swaylock` on NixOS). The daemon
holds a logind delay inhibitor, so the screen locks before the machine sleeps.

Lock with `loginctl lock-session` (e.g. bind it in niri in place of swaylock) or
`qs -p shell ipc call lock lock`. `qs -p shell ipc call lock preview` shows the
lock screen for 10 s without locking. If the shell ever fails while locked, it
re-locks when systemd restarts it. As a last resort, from a TTY:
`loginctl unlock-sessions`.

## Protocol (newline-delimited JSON over `$XDG_RUNTIME_DIR/quickadapt/`)

| socket        | direction       | message |
|---------------|-----------------|---------|
| `daemon.sock` | daemon → shell  | `{"type":"state","activity":{kind,label,detail},"focused":…,"browser":…,"workspaces":[…]}` sent on connect and on every change |
| `daemon.sock` | daemon → shell  | `{"type":"login","event":"lock"\|"unlock"\|"sleep"\|"wake"}` from the login manager |
| `daemon.sock` | shell → daemon  | `{"type":"browser-command","command":…}` |
| `daemon.sock` | shell → daemon  | `{"type":"suspend"}`, and `{"type":"locked"}` once the screen is locked, which lets the machine sleep |
| `daemon.sock` | hook → daemon   | `{"type":"claude-hook","session_id","hook_event_name","cwd","pids","claude_pid",…}` |
| `claude.sock` | hook → daemon   | the same `claude-hook` messages from isolated programs. Only their texts count, and nothing is sent back |
| `browser.sock`| host → daemon   | `{"type":"tab","url","title","audible","muted"}` |
| `browser.sock`| daemon → host   | browser commands; the host also sends `{"type":"resync"}` to the extension on (re)connect |

## License

MIT. See [LICENSE](LICENSE).
