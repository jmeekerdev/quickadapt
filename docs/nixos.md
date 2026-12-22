# NixOS: from boot to niri with quickAdapt

This guide sets up a NixOS machine to boot to a login screen and, when you log
in, start niri with the quickAdapt daemon and shell already running.

## How the pieces start

```
boot ─► greetd (tuigreet on tty1) ─► you log in ─► niri-session
                                                      │
                     niri.service + graphical-session.target
                                                      │
                     ┌────────────────────────────────┴───────────┐
               quickadaptd.service                  quickadapt-shell.service
```

quickAdapt runs as two systemd user services, the daemon and the Quickshell
shell. Both are `WantedBy=graphical-session.target`, so they start when the
graphical session starts. They restart if they crash and stop when you log out.

What starts that target is **`niri-session`**, not plain `niri`. `niri-session`
copies your login environment into the systemd user manager, starts niri as a
service, and activates `graphical-session.target`. Run `niri` by itself and you
get a working compositor with no bar or dock.

You need two things, set up separately:

1. **A login manager that runs `niri-session`.** This goes in your system
   configuration (`configuration.nix`); see step 1.
2. **The two quickAdapt user services.** Install them one of three ways; see
   step 2.

## 1. System configuration

Add the following to `/etc/nixos/configuration.nix`, or to whichever NixOS
module holds your system settings. [greetd](https://sr.ht/~kennylevinsen/greetd/)
is a small login daemon, and tuigreet is its text-mode greeter. It's the usual
choice for a compositor-only system like this one:

If you use the NixOS module (step 2, option c), `greeter.enable = true` does all
of this for you. Skip ahead.

```nix
{ config, pkgs, ... }:
{
  # niri, the `niri-session` script, xdg portals, gnome-keyring, and the
  # "swaylock" PAM service that quickAdapt's lock screen authenticates with.
  programs.niri.enable = true;

  # Login screen on tty1. Log in and it runs niri-session.
  services.greetd = {
    enable = true;
    useTextGreeter = true;   # keep boot messages from drawing over tuigreet
    settings.default_session.command =
      "${pkgs.tuigreet}/bin/tuigreet --time --remember --asterisks --cmd niri-session";
  };

  # Unlock gnome-keyring with your login password (niri enables the keyring;
  # greetd's PAM service doesn't unlock it by default).
  security.pam.services.greetd.enableGnomeKeyring = true;

  # What the shell's panels talk to.
  networking.networkmanager.enable = true;   # Wi-Fi panel
  services.pipewire = {                      # volume, mic/camera indicators
    enable = true;
    pulse.enable = true;
    wireplumber.enable = true;
  };
  users.users.<you>.extraGroups = [ "networkmanager" "video" ];  # "video": brightness keys
}
```

`niri-session` needs no full path in `--cmd`. greetd loads `/etc/profile`
before running the command, and `programs.niri.enable` puts `niri-session` on
the system PATH.

### Other ways to log in

- **Autologin.** If the disk is LUKS-encrypted, the boot passphrase already
  protects the machine. You can then skip the greeter on the first login after
  boot:

  ```nix
  services.greetd.settings.initial_session = {
    command = "niri-session";
    user = "<you>";
  };
  ```

  When you log out, the normal greeter comes back. gnome-keyring stays locked
  under autologin, because no password was typed for it to unlock with.
  Anything that stores secrets in it will ask for the password the first time.

- **GDM or SDDM.** `programs.niri.enable` registers a "Niri" session (which runs
  `niri-session`) and makes it the default. A graphical login manager works with
  no other changes. Use `services.displayManager.gdm.enable = true;` or
  `services.displayManager.sddm = { enable = true; wayland.enable = true; };`
  in place of the greetd block.

- **Plain TTY login.** No login manager: log in on a console and type
  `niri-session`. This also works, but nothing starts by itself.

### Applying it

Switching to a new login manager restarts tty1, which can take down a session
already running there. Apply the change for the next boot rather than live:

```sh
sudo nixos-rebuild boot
systemctl reboot
```

## 2. The quickAdapt services

Pick one of these three. Using more than one starts two daemons and two shells.

### a. From a checkout (development)

The QML runs straight from your clone, so edits hot-reload, and the daemon is
whatever you last built with cargo. This setup is per-user and needs no
change to the system configuration:

```sh
git clone https://github.com/jmeekerdev/quickadapt.git ~/devel/quickAdapt && cd ~/devel/quickAdapt
(cd daemon && nix develop .. -c cargo build --release)
./scripts/install-units.sh          # writes and enables both units in ~/.config/systemd/user
./scripts/install-native-host.sh    # lets the Firefox extension reach the daemon
```

### b. Home Manager

Use the `programs.quickadapt` module. It installs the packages and the two
units, and can also write the Claude Code hooks and niri key bindings. See
[Installing with Home Manager](../README.md#installing-with-home-manager).

### c. The NixOS module, without Home Manager

The flake exports a NixOS module, `programs.quickadapt`. It does the following:

- Installs `quickadaptd`, `quickadapt`, `qa` and `quickadapt-claude-hooks`.
- Declares the two user services.
- Installs Firefox through `programs.firefox`, with the native-messaging host.
- Turns on `programs.niri`.
- With `greeter.enable`, also does all of step 1's greetd setup.

**Configs without flakes:** copy [`nix/quickadapt.nix`](../nix/quickadapt.nix)
next to `configuration.nix` and import it:

```sh
sudo cp nix/quickadapt.nix /etc/nixos/    # or: sudo curl -o /etc/nixos/quickadapt.nix https://raw.githubusercontent.com/jmeekerdev/quickadapt/main/nix/quickadapt.nix
```

```nix
# configuration.nix
imports = [ ./hardware-configuration.nix ./quickadapt.nix ];
nix.settings.experimental-features = [ "nix-command" "flakes" ];
```

The file fetches the flake with `builtins.getFlake` and imports its module. Its
comments list each setting, so edit it there.

It follows the main branch, but Nix caches what it fetched, so a plain
rebuild can quietly keep an old commit. To update:

```sh
sudo nixos-rebuild switch --option tarball-ttl 0   # `--refresh` is ignored by configs that aren't flakes
systemctl --user restart quickadaptd quickadapt-shell
```

To pin a version instead, add a commit hash: `github:jmeekerdev/quickadapt/<commit>`.
Updating then means changing the hash, so a plain rebuild is enough.

**Flake configs:** add the input and import the module:

```nix
# flake.nix
inputs.quickadapt.url = "github:jmeekerdev/quickadapt";

# outputs = { nixpkgs, quickadapt, ... }:
nixosConfigurations.<host> = nixpkgs.lib.nixosSystem {
  modules = [
    ./configuration.nix
    quickadapt.nixosModules.default
    { programs.quickadapt = { enable = true; greeter.enable = true; }; }
  ];
};
```

| Option | Default | |
| --- | --- | --- |
| `enable` | `false` | Everything below. Also sets `programs.niri.enable` (`mkDefault`). |
| `package` | the flake's | The quickAdapt package. |
| `systemd.enable` | `true` | The daemon and shell as user services on `graphical-session.target`. |
| `firefox.nativeMessagingHost` | `true` | `programs.firefox` with the native-messaging host. |
| `darkApps` | `true` | GTK and Qt apps default to dark: dconf `color-scheme`/`gtk-theme` defaults, and `QT_QPA_PLATFORMTHEME=gtk3`. The shell's Appearance → Apps setting overrides it per user, live. Qt 5 apps stay light. |
| `greeter.enable` | `false` | greetd + tuigreet on tty1, running `niri-session`, with gnome-keyring unlocked at login. |
| `greeter.autologinUser` | `null` | Log this user in at boot without the greeter. |

A system configuration can't write files in your home directory, so these
steps are once per user:

```sh
quickadapt-claude-hooks          # add the Claude Code hooks, pointing at /run/current-system/sw/bin/quickadaptd
ln -s /run/current-system/sw/share/quickadapt/niri/quickadapt.kdl ~/.config/niri/
#   then add `include "quickadapt.kdl"` to ~/.config/niri/config.kdl
```

Remove any `firefox` from your user packages: the Firefox earlier on PATH is
the one that runs, and only the `programs.firefox` one can reach the daemon.

The user services exist for every user on the machine, but they only run in a
session that starts `graphical-session.target`. If someone else uses a
different desktop that also starts it, use (a) or (b) for your own account
instead.

**Coming from option (a).** Some leftovers in your home directory take priority
over the system's copies. Remove them:

```sh
systemctl --user disable quickadaptd quickadapt-shell
rm ~/.config/systemd/user/quickadaptd.service ~/.config/systemd/user/quickadapt-shell.service
rm ~/.mozilla/native-messaging-hosts/quickadapt.json
rm ~/.config/niri/quickadapt.kdl                    # then link the packaged one as above
systemctl --user daemon-reload && systemctl --user restart quickadaptd quickadapt-shell
quickadapt-claude-hooks                             # repoint the hooks off the cargo build
```

## 3. Checking it

After a reboot and a login:

```sh
systemctl --user is-active graphical-session.target   # active: niri-session ran
systemctl --user status quickadaptd quickadapt-shell  # "Loaded:" shows which unit file is in use
systemctl --user cat quickadapt-shell | grep ExecStart # which build: a /nix/store path, or your checkout
journalctl --user -b -u quickadaptd -u quickadapt-shell
```

| What you see | Likely cause |
| --- | --- |
| No bar; `graphical-session.target` is inactive | niri was started as `niri` rather than `niri-session`. Check the greeter's `--cmd`. |
| Units are `inactive (dead)`; the target is active | Units aren't enabled: rerun `install-units.sh`, or check the `wantedBy` lines. |
| Two bars, or a different bar | Another bar (often waybar) starts from `spawn-at-startup` in `~/.config/niri/config.kdl`; remove it. Or both (a) and (b)/(c) are installed. |
| Apps from the launcher fail with "not found" | A hand-written NixOS unit for the shell is missing `enableDefaultPath = false` (the module sets it). |
| Lock screen never accepts the password | `/etc/pam.d/swaylock` is missing. `programs.niri.enable` provides it; or set `security.pam.services.swaylock = {};`. |
| Boot messages drawn over the greeter | Set `services.greetd.useTextGreeter = true`. |

`nixos-rebuild switch` never restarts niri: doing so would end your session.
After a rebuild that changes the quickAdapt package, restart only its services:
`systemctl --user restart quickadaptd quickadapt-shell`. To check you got the
new build, compare the store path in `systemctl --user cat quickadapt-shell | grep ExecStart`
before and after.
