{ patchQtbase }:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.qt.hifps;
in
{
  options.qt.hifps = {
    enable = lib.mkEnableOption "high-FPS Qt 6 animation timer via system.replaceDependencies";

    intervalMs = lib.mkOption {
      type = lib.types.ints.between 1 16;
      default = 6;
      description = ''
        Value (in milliseconds) to replace Qt 6's hardcoded DEFAULT_TIMER_INTERVAL (16ms / ~60 FPS)
        in QUnifiedTimer (src/corelib/animation/qabstractanimation.cpp).

        Pre-built binary cache presets on qt6-hifps-nix.cachix.org:
          - 6 (default): ~166.7 Hz — recommended for 144 Hz / 165 Hz displays
          - 4: 250 Hz — recommended for 240 Hz displays
          - 1: 1000 Hz — universal high-FPS preset (matches AUR qt6-base-hifps)
      '';
    };

    package = lib.mkOption {
      type = lib.types.package;
      default = patchQtbase {
        qtbase = pkgs.qt6.qtbase;
        inherit (cfg) intervalMs;
      };
      defaultText = lib.literalExpression ''
        patchQtbase { qtbase = pkgs.qt6.qtbase; inherit (config.qt.hifps) intervalMs; }
      '';
      description = "The patched qt6.qtbase derivation substituted into the system closure.";
    };

    threadedRenderLoop = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Set QSG_RENDER_LOOP=threaded in environment.sessionVariables so QtQuick/QML
        scenes always prefer the vsync-synchronized threaded render loop.
      '';
    };

    binaryCache.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Automatically add https://qt6-hifps-nix.cachix.org and its signing public key
        to nix.settings so pre-built qtbase packages are fetched instead of compiled locally.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    system.replaceDependencies.replacements = [
      {
        oldDependency = pkgs.qt6.qtbase;
        newDependency = cfg.package;
      }
    ];

    environment.sessionVariables = lib.mkIf cfg.threadedRenderLoop {
      QSG_RENDER_LOOP = "threaded";
    };

    nix.settings = lib.mkIf cfg.binaryCache.enable {
      substituters = [ "https://qt6-hifps-nix.cachix.org" ];
      trusted-public-keys = [
        "qt6-hifps-nix.cachix.org-1:7rsxf+XdEbHxOlJgaArJiHSjn3RNSUqZVYUNxUo038E="
      ];
    };
  };
}
