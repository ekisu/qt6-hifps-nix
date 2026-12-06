{
  description = "High-FPS Qt 6 animations on NixOS via system.replaceDependencies with pre-built binary caches";

  nixConfig = {
    extra-substituters = [ "https://qt6-hifps-nix.cachix.org" ];
    extra-trusted-public-keys = [
      "qt6-hifps-nix.cachix.org-1:7rsxf+XdEbHxOlJgaArJiHSjn3RNSUqZVYUNxUo038E="
    ];
  };

  inputs = {
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";
    nixpkgs-stable.url = "github:NixOS/nixpkgs/nixos-26.11";
  };

  outputs =
    {
      self,
      nixpkgs-unstable,
      nixpkgs-stable,
    }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems = f: builtins.listToAttrs (map (system: { name = system; value = f system; }) systems);

      patchQtbase = import ./lib/patch-qtbase.nix;

      presets = [
        6
        4
        1
      ];

      mkChannelPackages =
        channelName: pkgs:
        builtins.listToAttrs (
          map (ms: {
            name = "qtbase-${channelName}-${toString ms}ms";
            value = patchQtbase {
              qtbase = pkgs.qt6.qtbase;
              intervalMs = ms;
            };
          }) presets
        );
    in
    {
      lib = {
        inherit patchQtbase;
      };

      nixosModules = {
        qt6-hifps = import ./modules/nixos.nix { inherit patchQtbase; };
        default = self.nixosModules.qt6-hifps;
      };

      packages = forAllSystems (
        system:
        let
          pkgsUnstable = nixpkgs-unstable.legacyPackages.${system};
          pkgsStable = nixpkgs-stable.legacyPackages.${system};
          unstablePkgs = mkChannelPackages "unstable" pkgsUnstable;
          stablePkgs = mkChannelPackages "stable" pkgsStable;
        in
        unstablePkgs
        // stablePkgs
        // {
          default = unstablePkgs.qtbase-unstable-6ms;
        }
      );

      checks = forAllSystems (
        system:
        let
          pkgsUnstable = nixpkgs-unstable.legacyPackages.${system};
          pkgsStable = nixpkgs-stable.legacyPackages.${system};
          checkNameMatch =
            label: orig: patched:
            assert orig.name == patched.name;
            pkgsUnstable.runCommand "check-qtbase-${label}-meta" { } ''
              echo "orig=${orig.name} patched=${patched.name}" > "$out"
            '';
        in
        {
          meta-unstable-6ms = checkNameMatch "unstable-6ms" pkgsUnstable.qt6.qtbase self.packages.${system}.qtbase-unstable-6ms;
          meta-stable-6ms = checkNameMatch "stable-6ms" pkgsStable.qt6.qtbase self.packages.${system}.qtbase-stable-6ms;
        }
      );
    };
}
