# qt6-hifps-nix

By default, Qt 6 caps animations (smooth scrolling, KDE Breeze / QtWidgets transitions, Dolphin, etc.) to **~60 FPS**, even on 144 Hz / 240 Hz+ monitors.

This NixOS module unlocks high-FPS Qt 6 animations **without rebuilding KDE Plasma or any Qt 6 applications**, backed by an automatically updated Cachix binary cache.

## Usage

Add this flake to your `flake.nix`:

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    qt6-hifps-nix.url = "github:ekisu/qt6-hifps-nix";
  };

  outputs = { nixpkgs, qt6-hifps-nix, ... }: {
    nixosConfigurations.myhost = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        qt6-hifps-nix.nixosModules.default
        {
          qt.hifps = {
            enable = true;
            intervalMs = 6; # 6 (144Hz), 4 (240Hz), or 1 (universal)
            # binaryCache.enable = true; # enabled by default (adds qt6-hifps-nix.cachix.org)
            # threadedRenderLoop = true; # optional: sets QSG_RENDER_LOOP=threaded
          };
        }
      ];
    };
  };
}
```

On your **first** switch, pass the binary cache flags so Nix downloads the pre-built `qtbase` immediately instead of compiling it before `/etc/nix/nix.conf` is updated:

```bash
sudo nixos-rebuild switch --flake .#myhost \
  --option extra-substituters https://qt6-hifps-nix.cachix.org \
  --option extra-trusted-public-keys qt6-hifps-nix.cachix.org-1:7rsxf+XdEbHxOlJgaArJiHSjn3RNSUqZVYUNxUo038E=
```

Subsequent `nixos-rebuild switch` runs use the cache automatically (configured by `qt.hifps.binaryCache.enable = true`). After switching, log out and log back in (or reboot) so running Plasma/Qt processes load the new `libQt6Core.so.6`.

## Pre-built Binary Cache

GitHub Actions tracks **`nixos-unstable`** and **`nixos-26.11`** (`x86_64-linux` and `aarch64-linux`) every 6 hours and pushes updated `qtbase` builds to Cachix for three presets:

| `intervalMs` | Effective Tick Rate | Recommended For |
| --- | --- | --- |
| `6` *(default)* | ~166.7 Hz | 144 Hz / 165 Hz displays (avoids 7ms vs 6.94ms beat stutter) |
| `4` | 250 Hz | 240 Hz displays |
| `1` | 1000 Hz | Universal (any refresh rate; matches AUR `qt6-base-hifps`) |

If your `nixpkgs` revision is not yet cached, Nix falls back to compiling only `qt6.qtbase` locally with matching ABI.

If you prefer configuring the Cachix substituter manually (with `qt.hifps.binaryCache.enable = false;`):

```nix
nix.settings = {
  substituters = [ "https://qt6-hifps-nix.cachix.org" ];
  trusted-public-keys = [
    "qt6-hifps-nix.cachix.org-1:7rsxf+XdEbHxOlJgaArJiHSjn3RNSUqZVYUNxUo038E="
  ];
};
```

## How It Works

Qt 6's `QUnifiedTimer` (`src/corelib/animation/qabstractanimation.cpp`) hardcodes:

```cpp
#define DEFAULT_TIMER_INTERVAL 16
```

This limits `QAbstractAnimation` / `QPropertyAnimation` / `QVariantAnimation` to roughly 62.5 ticks per second.

1. **Minimal, ABI-safe patch:** Only `qt6.qtbase` is patched via `substituteInPlace`, replacing `16` with your chosen `intervalMs`. No headers, structs, or exported symbols change.
2. **No mass rebuilds:** The module uses `system.replaceDependencies.replacements` to swap `qt6.qtbase` inside your NixOS runtime closure, preserving binary cache hits for all KDE/Qt packages.
3. **Deterministic cache hits:** Because the override is pure Nix with no local `.patch` file references, your `qtbase` derivation hash matches the Cachix build whenever your `nixpkgs` has the same `qt6.qtbase` inputs.

> **Note:** `system.replaceDependencies` uses IFD (Import From Derivation), which is enabled by default on NixOS (`allow-import-from-derivation = true`).
