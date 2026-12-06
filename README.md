# qt6-hifps-nix

Unlock high-refresh-rate (144 Hz / 240 Hz+) Qt 6 animations on NixOS **without rebuilding KDE Plasma or any Qt 6 applications**.

## Why?

Qt 6's `QUnifiedTimer` (`src/corelib/animation/qabstractanimation.cpp`) still hardcodes:

```cpp
#define DEFAULT_TIMER_INTERVAL 16
```

That caps `QAbstractAnimation` / `QPropertyAnimation` / `QVariantAnimation` (used by QtWidgets, Breeze, Dolphin smooth scrolling, etc.) to **~62.5 FPS**, even on 144 Hz+ monitors.

This flake patches only `qt6.qtbase` and substitutes it into your NixOS runtime closure via `system.replaceDependencies.replacements` (ABI-safe — only an integer constant in a `.cpp` file changes). Because the patch uses a pure `substituteInPlace` with no local file path references, your derivation hash matches the pre-built binary cache whenever your `nixpkgs` has the same `qt6.qtbase` inputs.

## Pre-built Binary Cache

GitHub Actions automatically tracks **`nixos-unstable`** and **`nixos-26.11`** (`x86_64-linux` and `aarch64-linux`) every 6 hours and pushes newly updated `qtbase` builds to Cachix for three presets:

| `intervalMs` | Effective Tick Rate | Recommended For |
| --- | --- | --- |
| `6` *(default)* | ~166.7 Hz | 144 Hz / 165 Hz displays (avoids 7ms vs 6.94ms beat stutter) |
| `4` | 250 Hz | 240 Hz displays |
| `1` | 1000 Hz | Universal (any refresh rate; matches AUR `qt6-base-hifps`) |

If your `nixpkgs` revision is not yet cached, Nix gracefully falls back to compiling only `qt6.qtbase` locally with matching ABI.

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
            # threadedRenderLoop = true; # optional: sets QSG_RENDER_LOOP=threaded
          };

          # Enable the binary cache (replace the public key once your Cachix cache is created)
          nix.settings = {
            substituters = [ "https://qt6-hifps-nix.cachix.org" ];
            trusted-public-keys = [ "qt6-hifps-nix.cachix.org-1:<PUBLIC_KEY>" ];
          };
        }
      ];
    };
  };
}
```

> **Note:** `system.replaceDependencies` uses IFD (Import From Derivation), which is enabled by default on NixOS (`allow-import-from-derivation = true`). After `nixos-rebuild switch`, log out and log back in (or reboot) so running Qt/Plasma processes load the new `libQt6Core.so.6`.

## Cachix Setup (Repo Maintainer)

1. Create a public cache named **`qt6-hifps-nix`** at <https://app.cachix.org/>.
2. Add a write auth token as repository secret `CACHIX_AUTH_TOKEN` under **Settings → Secrets and variables → Actions**.
3. Copy the cache's public key (`qt6-hifps-nix.cachix.org-1:...`) into this `README.md`.
4. Trigger the **Update Binary Cache** workflow manually once (or wait for the next 6-hour cron run).
