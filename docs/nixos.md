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

### c. The system configuration, without Home Manager

Install the package and declare the user services in your NixOS configuration.
With a flake-based configuration, add the input first:

```nix
# flake.nix
inputs.quickadapt.url = "github:jmeekerdev/quickadapt";
# ...and pass it to your modules:
nixosConfigurations.<host> = nixpkgs.lib.nixosSystem {
  specialArgs = { inherit inputs; };
  modules = [ ./configuration.nix ];
};
```

If your configuration isn't a flake, drop the `inputs` argument and fetch the
flake directly in `configuration.nix`. This needs `nix-command` and `flakes`
in `nix.settings.experimental-features`:

```nix
let quickadapt = builtins.getFlake "github:jmeekerdev/quickadapt"; in
```

Then add the module itself. With a non-flake configuration, write
`quickadapt.packages` in place of `inputs.quickadapt.packages`:

```nix
{ config, pkgs, inputs, ... }:
let
  qa = inputs.quickadapt.packages.${pkgs.stdenv.hostPlatform.system}.default;

  # Same settings as scripts/install-units.sh and the Home Manager module.
  sessionUnit = {
    partOf = [ "graphical-session.target" ];
    requisite = [ "graphical-session.target" ];
    wantedBy = [ "graphical-session.target" ];
    # NixOS units get a minimal PATH by default. Keep the one niri-session
    # imported, so apps the launcher starts find their programs.
    enableDefaultPath = false;
    serviceConfig = { Restart = "on-failure"; RestartSec = 1; };
  };
in
{
  environment.systemPackages = [ qa ];   # quickadaptd, quickadapt, qa

  # The Firefox extension's native-messaging host. This needs Firefox to be
  # installed through programs.firefox; otherwise run
  # scripts/install-native-host.sh once as your user.
  programs.firefox.enable = true;
  programs.firefox.nativeMessagingHosts.packages = [ qa ];

  systemd.user.services.quickadaptd = sessionUnit // {
    description = "quickAdapt activity daemon";
    after = [ "graphical-session.target" ];
    serviceConfig = sessionUnit.serviceConfig // { ExecStart = "${qa}/bin/quickadaptd"; };
  };
  systemd.user.services.quickadapt-shell = sessionUnit // {
    description = "quickAdapt Quickshell shell";
    after = [ "graphical-session.target" "quickadaptd.service" ];
    wants = [ "quickadaptd.service" ];
    serviceConfig = sessionUnit.serviceConfig // { ExecStart = "${qa}/bin/quickadapt"; };
  };
}
```

Units in `systemd.user.services` exist for every user on the machine. Because
they require `graphical-session.target`, they only run in a graphical session.
If someone else on the machine uses a different desktop, use options (a) or (b)
for your own account instead.

For key bindings, include `niri/quickadapt.kdl` from your niri config and
change its `~/devel/quickAdapt/bin/qa` paths to `qa`, which is now on PATH.

## 3. Checking it

After a reboot and a login:

```sh
systemctl --user is-active graphical-session.target   # active: niri-session ran
systemctl --user status quickadaptd quickadapt-shell
journalctl --user -b -u quickadaptd -u quickadapt-shell
```

| What you see | Likely cause |
| --- | --- |
| No bar; `graphical-session.target` is inactive | niri was started as `niri` rather than `niri-session`. Check the greeter's `--cmd`. |
| Units are `inactive (dead)`; the target is active | Units aren't enabled: rerun `install-units.sh`, or check the `wantedBy` lines. |
| Two bars, or a different bar | Another bar (often waybar) starts from `spawn-at-startup` in `~/.config/niri/config.kdl`; remove it. Or both (a) and (b)/(c) are installed. |
| Apps from the launcher fail with "not found" | Option (c) without `enableDefaultPath = false`. |
| Lock screen never accepts the password | `/etc/pam.d/swaylock` is missing. `programs.niri.enable` provides it; or set `security.pam.services.swaylock = {};`. |
| Boot messages drawn over the greeter | Set `services.greetd.useTextGreeter = true`. |

`nixos-rebuild switch` never restarts niri: doing so would end your session.
After a rebuild that changes the quickAdapt package, restart only its services:
`systemctl --user restart quickadaptd quickadapt-shell`.
