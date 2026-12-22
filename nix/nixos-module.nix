# NixOS module for quickAdapt. The flake passes itself in as `self`.
#
# Flake configs:     imports = [ inputs.quickadapt.nixosModules.default ];
# Non-flake configs: copy nix/quickadapt.nix next to configuration.nix and
#                    add ./quickadapt.nix to imports.
self:
{ config, lib, pkgs, ... }:

let
  cfg = config.programs.quickadapt;
  inherit (lib) mkEnableOption mkOption mkIf mkMerge mkDefault types;
  target = "graphical-session.target";

  # The same unit settings as scripts/install-units.sh and the Home Manager module.
  unit = description: exec: extra: lib.recursiveUpdate {
    inherit description;
    partOf = [ target ];
    requisite = [ target ];
    after = [ target ];
    wantedBy = [ target ];
    # NixOS gives units a minimal PATH. Keep the one niri-session imported,
    # so apps started from the launcher can find their programs.
    enableDefaultPath = false;
    serviceConfig = {
      ExecStart = exec;
      Restart = "on-failure";
      RestartSec = 1;
    };
  } extra;
in
{
  options.programs.quickadapt = {
    enable = mkEnableOption "quickAdapt, the activity-adaptive Quickshell shell for niri";

    package = mkOption {
      type = types.package;
      default = self.packages.${pkgs.stdenv.hostPlatform.system}.default;
      defaultText = lib.literalExpression "quickadapt.packages.\${system}.default";
      description = "The quickAdapt package: the daemon, the `quickadapt` shell launcher and `qa`.";
    };

    systemd.enable = mkOption {
      type = types.bool;
      default = true;
      description = ''
        Run the daemon and the shell as systemd user services that start with
        graphical-session.target (which niri-session starts) and restart on
        crash. The units exist for every user, but they only run in a session
        that starts graphical-session.target.
      '';
    };

    firefox.nativeMessagingHost = mkOption {
      type = types.bool;
      default = true;
      description = ''
        Install Firefox through programs.firefox with the "quickadapt"
        native-messaging host, so the extension can reach the daemon. Remove
        any other Firefox from your user packages, since the one earlier on
        PATH is the one that runs.
      '';
    };

    darkApps = mkOption {
      type = types.bool;
      default = true;
      description = ''
        Make GTK and Qt apps dark by default, to match the shell: dconf
        defaults of color-scheme 'prefer-dark' and gtk-theme 'Adwaita-dark',
        and QT_QPA_PLATFORMTHEME=gtk3 so Qt 6 apps take their palette from
        GTK. Each user can still pick Light, Dark or Auto in the shell's
        settings (Appearance → Apps), which switches running apps live.
        Qt 5 apps stay light.
      '';
    };

    greeter = {
      enable = mkOption {
        type = types.bool;
        default = false;
        description = ''
          Boot to a greetd + tuigreet login screen on tty1 that starts
          niri-session, which brings up niri together with the shell.
        '';
      };
      autologinUser = mkOption {
        type = types.nullOr types.str;
        default = null;
        example = "alice";
        description = ''
          Log this user straight in on the first login after boot, skipping
          the greeter (the greeter comes back after you log out). Only
          sensible on an encrypted disk. gnome-keyring stays locked, because
          no password was typed.
        '';
      };
    };
  };

  config = mkIf cfg.enable (mkMerge [
    {
      # niri, niri-session, portals, and the "swaylock" PAM service that the
      # lock screen authenticates with.
      programs.niri.enable = mkDefault true;

      environment.systemPackages = [ cfg.package ];
      # /run/current-system/sw/share/quickadapt/niri/quickadapt.kdl: key bindings
      # that call `qa` from PATH.
      environment.pathsToLink = [ "/share/quickadapt" ];
    }

    (mkIf cfg.systemd.enable {
      systemd.user.services.quickadaptd =
        unit "quickAdapt activity daemon" "${cfg.package}/bin/quickadaptd" { };
      systemd.user.services.quickadapt-shell =
        unit "quickAdapt Quickshell shell" "${cfg.package}/bin/quickadapt" {
          after = [ target "quickadaptd.service" ];
          wants = [ "quickadaptd.service" ];
        };
    })

    (mkIf cfg.firefox.nativeMessagingHost {
      programs.firefox.enable = mkDefault true;
      programs.firefox.nativeMessagingHosts.packages = [ cfg.package ];
    })

    (mkIf cfg.darkApps {
      # System defaults under the user's own dconf database, so the shell's
      # Light/Dark/Auto setting (and gsettings) still win.
      programs.dconf.enable = true;
      programs.dconf.profiles.user.databases = [{
        settings."org/gnome/desktop/interface" = {
          color-scheme = "prefer-dark";
          gtk-theme = "Adwaita-dark";
        };
      }];
      environment.sessionVariables.QT_QPA_PLATFORMTHEME = mkDefault "gtk3";
    })

    (mkIf cfg.greeter.enable {
      services.greetd = {
        enable = true;
        useTextGreeter = true;   # keep boot messages from drawing over tuigreet
        settings.default_session.command = mkDefault
          "${pkgs.tuigreet}/bin/tuigreet --time --remember --asterisks --cmd niri-session";
        settings.initial_session = mkIf (cfg.greeter.autologinUser != null) {
          command = "niri-session";
          user = cfg.greeter.autologinUser;
        };
      };
      # Unlock gnome-keyring (enabled by programs.niri) with the login password.
      security.pam.services.greetd.enableGnomeKeyring = mkDefault true;
    })
  ]);
}
