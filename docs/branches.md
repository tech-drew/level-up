# Branches Overview

## Current branches (Sway edition, v3.0.0)

- **`main`**: the released version; the one-line install uses it. Changes only through a `release/*` pull request ([releasing.md](releasing.md)).
- **`develop`**: the next version. Work happens on `feature/*` branches merged into it.
- **`release/v3.0.0`**: the Sway edition release (Theme Manager, installer, desktop and screen sharing, Level-Up Settings, automatic updates and backups).
- **`archive/hyprland`**, tag **`v2.3-hyprland-final`**: the Hyprland edition for Fedora KDE Plasma, kept as it was. **`archive/hyprland-develop`**: its last `develop`.

## Older branches (Hyprland edition)

## v2.2.0-beta-fedora-kde-hyprland-and-waybar-logs
- **Purpose**: Adds logging for `hyprland.conf` and `waybar` to improve troubleshooting.
- **Status**: Active Beta Branch
- **Notable Changes**:
  - Enables verbose logging for Hyprland and Waybar configurations.
  - Provides log files for easier debugging and troubleshooting.
- **Related Issues**:
  - [#24](https://github.com/Always-Growing/level-up/issues/24) (Logging setup for Hyprland/Waybar)
  - [#30](https://github.com/Always-Growing/level-up/issues/30) (Improved Logging setup for Hyprland/Waybar)

## v2.1.0-beta-fedora-kde-installer-logs
- **Purpose**: Adds logging support to the Fedora KDE installer script (`install.sh`).
- **Status**: Stable
- **Notable Changes**:
  - Implements logging for installation steps.
  - Captures dry-run logs for debugging.
- **Related Issues**:
  - [#23](https://github.com/Always-Growing/level-up/issues/23) (install.sh logging)
  - [#18](https://github.com/Always-Growing/level-up/issues/18) (Add Security Measures to the Project)

## v2.0.0-beta-fedora-kde
- **Purpose**: Adds logging for `hyprland.conf` and `waybar` to improve troubleshooting.
- **Status**: Stable
- **Notable Changes**:
  - Rebuilt the project on Fedora 42 KDE Plasma Desktop instead of Fedora Server to resolve theming and font issues.
- **Related Issues**:
  - [#10](https://github.com/Always-Growing/level-up/issues/10) (Theme Manager)
  - [#11](https://github.com/Always-Growing/level-up/issues/11) (Display Manager)
  - [#2](https://github.com/Always-Growing/level-up/issues/2) (Fonts)

## v1.0.0-alpha-fedora-server-deprecated
- **Purpose**: Started this project based on Fedora Server.
- **Status**: Deprecated
- **Notable Changes**:
  - Implements logging for installation steps.
  - Captures dry-run logs for debugging.
