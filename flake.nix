{
  description = "quickAdapt: an activity-adaptive Quickshell shell for niri, with a Firefox bridge";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" ];
      forAll = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
    in
    {
      packages = forAll (pkgs: rec {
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
          meta.mainProgram = "quickadaptd";
        };

        # `quickadapt` launches the shell config from the store.
        quickadapt = pkgs.writeShellApplication {
          name = "quickadapt";
          runtimeInputs = [ pkgs.quickshell ];
          text = ''exec qs -p ${./shell} "$@"'';
        };

        # Pinned Quickshell, used by scripts/session.sh in development.
        quickshell = pkgs.quickshell;

        default = pkgs.symlinkJoin {
          name = "quickadapt-full";
          paths = [ quickadaptd quickadapt ];
        };
      });

      devShells = forAll (pkgs: {
        default = pkgs.mkShell {
          inputsFrom = [ self.packages.${pkgs.stdenv.hostPlatform.system}.quickadaptd ];
          packages = with pkgs; [ quickshell rustfmt clippy rust-analyzer web-ext ];
        };
      });
    };
}
