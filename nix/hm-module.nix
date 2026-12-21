# Home Manager module for quickAdapt. The flake passes itself in as `self`.
self:
{ config, lib, pkgs, ... }:

let
  cfg = config.programs.quickadapt;
  inherit (lib) mkEnableOption mkOption mkIf mkMerge types;

  unitFor = description: extra: lib.recursiveUpdate {
    Unit = {
      Description = description;
      PartOf = [ cfg.systemd.target ];
      After = [ cfg.systemd.target ];
      Requisite = [ cfg.systemd.target ];
    };
    Service = {
      Restart = "on-failure";
      RestartSec = 1;
    };
    Install.WantedBy = [ cfg.systemd.target ];
  } extra;

  # Points every quickAdapt hook in ~/.claude/settings.json at this package's
  # daemon. Only hooks whose command runs `quickadaptd claude-hook` are touched;
  # everything else in the file is kept as it is.
  claudeHooks = pkgs.writeShellScript "quickadapt-claude-hooks" ''
    set -eu
    f="''${CLAUDE_CONFIG_DIR:-$HOME/.claude}/settings.json"
    if [ -L "$f" ]; then
      echo "quickadapt: $f is a symlink (managed elsewhere?); not adding hooks" >&2
      exit 0
    fi
    mkdir -p "$(dirname "$f")"
    [ -s "$f" ] || echo '{}' > "$f"
    ${pkgs.jq}/bin/jq --arg cmd "${cfg.package}/bin/quickadaptd claude-hook 2>/dev/null || true" '
      def strip: map(.hooks |= map(select((.command // "") | test("quickadaptd claude-hook") | not)))
                 | map(select(.hooks | length > 0));
      def ours($m): (if $m then { matcher: $m } else {} end)
                    + { hooks: [ { type: "command", command: $cmd, timeout: 2 } ] };
      .hooks = (.hooks // {})
      | reduce (["SessionStart", null], ["UserPromptSubmit", null], ["PostToolUse", "*"],
                ["Notification", null], ["Stop", null], ["SessionEnd", null]) as [$e, $m]
          (.; .hooks[$e] = (((.hooks[$e] // []) | strip) + [ ours($m) ]))
    ' "$f" > "$f.quickadapt-tmp"
    if cmp -s "$f" "$f.quickadapt-tmp"; then rm "$f.quickadapt-tmp"; else mv "$f.quickadapt-tmp" "$f"; fi
  '';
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

    systemd = {
      enable = mkOption {
        type = types.bool;
        default = true;
        description = "Run the daemon and the shell as systemd user services that restart on crash.";
      };
      target = mkOption {
        type = types.str;
        default = "graphical-session.target";
        description = "The user target the services start with. niri-session starts graphical-session.target.";
      };
    };

    firefox.nativeMessagingHost = mkOption {
      type = types.bool;
      default = true;
      description = ''
        Link the "quickadapt" native-messaging host manifest into
        ~/.mozilla/native-messaging-hosts so the Firefox extension can reach the
        daemon. If Home Manager's programs.firefox manages that directory, turn
        this off and add the package to programs.firefox.nativeMessagingHosts.
      '';
    };

    claude.hooks = mkOption {
      type = types.bool;
      default = false;
      description = ''
        On activation, add quickAdapt's Claude Code hooks to
        ~/.claude/settings.json (or $CLAUDE_CONFIG_DIR/settings.json), pointing
        at this package. Other settings and hooks in the file are left alone.
      '';
    };

    niri.bindings = mkOption {
      type = types.bool;
      default = false;
      description = ''
        Write ~/.config/niri/quickadapt.kdl with quickAdapt's key bindings. Add
        `include "quickadapt.kdl"` to ~/.config/niri/config.kdl to use them.
      '';
    };
  };

  config = mkIf cfg.enable (mkMerge [
    { home.packages = [ cfg.package ]; }

    (mkIf cfg.systemd.enable {
      systemd.user.services.quickadaptd = unitFor "quickAdapt activity daemon" {
        Service.ExecStart = "${cfg.package}/bin/quickadaptd";
      };
      systemd.user.services.quickadapt-shell = unitFor "quickAdapt Quickshell shell" {
        Unit.After = [ cfg.systemd.target "quickadaptd.service" ];
        Unit.Wants = [ "quickadaptd.service" ];
        Service.ExecStart = "${cfg.package}/bin/quickadapt";
      };
    })

    (mkIf cfg.firefox.nativeMessagingHost {
      home.file.".mozilla/native-messaging-hosts/quickadapt.json".source =
        "${cfg.package}/lib/mozilla/native-messaging-hosts/quickadapt.json";
    })

    (mkIf cfg.claude.hooks {
      home.activation.quickadaptClaudeHooks =
        lib.hm.dag.entryAfter [ "writeBoundary" ] "run ${claudeHooks}";
    })

    (mkIf cfg.niri.bindings {
      xdg.configFile."niri/quickadapt.kdl".text =
        builtins.replaceStrings [ "\"~/devel/quickAdapt/bin/qa\"" ] [ "\"${cfg.package}/bin/qa\"" ]
          (builtins.readFile ../niri/quickadapt.kdl);
    })
  ]);
}
