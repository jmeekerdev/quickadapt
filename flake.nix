{
  description = "quickAdapt: an activity-adaptive Quickshell shell for niri, with a Firefox bridge";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" ];
      forAll = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
    in
    {
      packages = forAll (pkgs: let
        # The QML config, copied to the store under a fixed name. Quickshell
        # identifies a running instance by its config path, so `quickadapt` and
        # `qa` must both use this same path.
        shell-config = pkgs.lib.cleanSourceWith {
          name = "quickadapt-shell";
          src = ./shell;
          filter = path: _: !(pkgs.lib.hasPrefix "_" (baseNameOf path));
        };
      in rec {
        # Daemon + Firefox native-messaging host. The manifest lands in
        # lib/mozilla/native-messaging-hosts, so on NixOS it can be enabled with
        #   programs.firefox.nativeMessagingHosts.packages = [ quickadaptd ];
        quickadaptd = pkgs.rustPlatform.buildRustPackage {
          pname = "quickadaptd";
          version = "0.1.0";
          src = ./daemon;
          cargoLock.lockFile = ./daemon/Cargo.lock;
          postInstall = ''
            mkdir -p $out/lib/mozilla/native-messaging-hosts
            cat > $out/lib/mozilla/native-messaging-hosts/quickadapt.json <<EOF
            {
              "name": "quickadapt",
              "description": "quickAdapt activity bridge",
              "path": "$out/bin/quickadaptd",
              "type": "stdio",
              "allowed_extensions": ["quickadapt@local"]
            }
            EOF
          '';
          meta = { mainProgram = "quickadaptd"; license = pkgs.lib.licenses.mit; };
        };

        # Fonts the shell styles with (Inter + Material Symbols icons), layered
        # on top of the system fontconfig so emoji/CJK fallbacks still work.
        fontsConf = pkgs.writeText "quickadapt-fonts.conf" ''
          <?xml version="1.0"?>
          <!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
          <fontconfig>
            <include ignore_missing="yes">/etc/fonts/fonts.conf</include>
            <dir>${pkgs.inter}/share/fonts</dir>
            <dir>${pkgs.material-symbols}/share/fonts</dir>
          </fontconfig>
        '';

        # Quickshell wrapped with the bundled fonts, the Papirus icon theme, and
        # the tools the shell runs itself (wl-clipboard for clipboard history).
        quickshell = pkgs.symlinkJoin {
          name = "quickshell-quickadapt";
          paths = [ pkgs.quickshell ];
          nativeBuildInputs = [ pkgs.makeWrapper ];
          postBuild = ''
            for b in $out/bin/*; do
              wrapProgram "$b" --set-default FONTCONFIG_FILE ${fontsConf} \
                --suffix XDG_DATA_DIRS : ${pkgs.papirus-icon-theme}/share \
                --suffix PATH : ${pkgs.lib.makeBinPath [ pkgs.wl-clipboard pkgs.coreutils pkgs.gnugrep ]}
            done
          '';
        };

        # `quickadapt` runs the shell from the store.
        quickadapt = pkgs.writeShellApplication {
          name = "quickadapt";
          runtimeInputs = [ quickshell pkgs.brightnessctl ];
          text = ''exec qs -p ${shell-config} "$@"'';
        };

        # `qa <target> <function> [args]` calls into the running shell;
        # `qa` alone lists every target and function.
        qa = pkgs.writeShellApplication {
          name = "qa";
          runtimeInputs = [ quickshell ];
          text = ''
            if [ $# -eq 0 ]; then exec qs -p ${shell-config} ipc show; fi
            exec qs -p ${shell-config} ipc call "$@"
          '';
        };

        default = pkgs.symlinkJoin {
          name = "quickadapt-full";
          paths = [ quickadaptd quickadapt qa ];
        };
      });

      # Home Manager: `imports = [ quickadapt.homeManagerModules.default ];`
      # then `programs.quickadapt.enable = true;`. See README "Installing".
      homeManagerModules.default = import ./nix/hm-module.nix self;
      homeModules.default = self.homeManagerModules.default;

      devShells = forAll (pkgs: {
        default = pkgs.mkShell {
          inputsFrom = [ self.packages.${pkgs.stdenv.hostPlatform.system}.quickadaptd ];
          packages = with pkgs; [ self.packages.${pkgs.stdenv.hostPlatform.system}.quickshell rustfmt clippy rust-analyzer web-ext qt6.qtshadertools ];
        };
      });
    };
}
