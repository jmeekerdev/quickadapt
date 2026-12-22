# quickAdapt for a NixOS configuration that isn't a flake.
#
#   1. Copy this file next to configuration.nix (e.g. /etc/nixos/quickadapt.nix).
#   2. Add it to imports in configuration.nix:
#        imports = [ ./hardware-configuration.nix ./quickadapt.nix ];
#      and make sure flakes are on there:
#        nix.settings.experimental-features = [ "nix-command" "flakes" ];
#   3. sudo nixos-rebuild boot && systemctl reboot
#      (or `switch`, if you aren't turning the greeter on)
#
# Flake-based configs don't need this file: add the input
# `quickadapt.url = "github:jmeekerdev/quickadapt";` and import
# `inputs.quickadapt.nixosModules.default` instead.
#
# Setup steps that live in your home directory, which a system config can't do:
#   - Claude Code hooks:  quickadapt-claude-hooks
#   - niri key bindings:  ln -s /run/current-system/sw/share/quickadapt/niri/quickadapt.kdl ~/.config/niri/
#                         then add `include "quickadapt.kdl"` to ~/.config/niri/config.kdl
#   - Firefox extension:  see "Permanent Firefox install" in the README
{ ... }:

let
  # Follows the main branch, but Nix caches what it fetched, so a plain rebuild
  # can keep an old commit. To pick up new commits:
  #   sudo nixos-rebuild switch --option tarball-ttl 0
  #   systemctl --user restart quickadaptd quickadapt-shell
  # (`--refresh` does nothing here; it only applies to flake configs.)
  # To pin a version instead, add a commit hash:
  #   "github:jmeekerdev/quickadapt/<commit>"
  quickadapt = builtins.getFlake "github:jmeekerdev/quickadapt";
in
{
  imports = [ quickadapt.nixosModules.default ];

  programs.quickadapt = {
    enable = true;

    # Daemon + shell as systemd user services that start with niri-session.
    # systemd.enable = true;

    # Firefox via programs.firefox, with the native-messaging host the
    # extension needs. Remove firefox from your user packages if it's there.
    # firefox.nativeMessagingHost = true;

    # Dark GTK and Qt apps by default, to match the shell (Settings → Appearance
    # → Apps switches them live, per user).
    # darkApps = true;

    # Boot to a login screen (greetd + tuigreet) that starts niri and the shell.
    # Leave this off if you already use GDM/SDDM or log in on a console.
    greeter.enable = true;

    # Skip the login screen on the first login after boot (encrypted disks only).
    # greeter.autologinUser = "your-user-name";
  };
}
