{
  description = "CLI and TUI for the MAI student schedule";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  # 26.05 is the last nixpkgs release supporting Intel Macs.
  inputs.nixpkgs-intel.url = "github:NixOS/nixpkgs/nixpkgs-26.05-darwin";

  outputs = { self, nixpkgs, nixpkgs-intel }:
    let
      systems = [
        "aarch64-darwin"
        "aarch64-linux"
        "x86_64-darwin"
        "x86_64-linux"
      ];
      forAllSystems = f: builtins.listToAttrs (map (system: {
        name = system;
        value = f system;
      }) systems);
    in
    {
      packages = forAllSystems (system:
        let
          packages = if system == "x86_64-darwin" then nixpkgs-intel else nixpkgs;
          pkgs = packages.legacyPackages.${system};
          fromSource = pkgs.rustPlatform.buildRustPackage {
            pname = "mai-schedule";
            version = (builtins.fromTOML (builtins.readFile ./Cargo.toml)).package.version;
            src = pkgs.lib.fileset.toSource {
              root = ./.;
              fileset = pkgs.lib.fileset.unions [ ./Cargo.toml ./Cargo.lock ./src ];
            };
            cargoLock = {
              lockFile = ./Cargo.lock;
              outputHashes."terminalib-0.1.0" =
                "sha256-CTHQiSxSgi32gGMeuYtkqerMAbjypoHVGcAyw/8wUU8=";
            };
            meta.mainProgram = "mai-schedule";
          };
          # A fixed-output fetch would fail the entire build on a missing asset.
          # Defer the choice to launch time so Rust stays out of the fast path.
          # Only the launcher's own tools are needed to install this script.
          launcher = builtins.derivation {
            inherit system;
            name = "mai-schedule";
            builder = pkgs.runtimeShell;
            args = [ "-ec" ''
              ${pkgs.coreutils}/bin/mkdir -p "$out/bin"
              printf '%s' "$script" > "$out/bin/mai-schedule"
              ${pkgs.coreutils}/bin/chmod +x "$out/bin/mai-schedule"
            '' ];
            script = ''
              #!${pkgs.runtimeShell}
              revision=${self.rev}
              system=${system}
              sourceFlake=path:${self.outPath}
              tools=${pkgs.lib.makeBinPath [ pkgs.coreutils pkgs.curlMinimal pkgs.gzip ]}
              caBundle=${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt
              ${builtins.readFile ./nix/launch.sh}
            '';
            preferLocalBuild = true;
            allowSubstitutes = false;
          };
          package = if self ? rev then launcher // { meta.mainProgram = "mai-schedule"; } else fromSource;
        in
        {
          default = package;
          mai-schedule = package;
          from-source = fromSource;
        });

      apps = forAllSystems (system: {
        default = {
          type = "app";
          meta.description = "MAI student schedule";
          program = "${self.packages.${system}.default}/bin/mai-schedule";
        };
      });
    };
}
