# Milestones

Done criteria come from the notes workspace's `projects/level-up/PLAN.md` (`grep -n '^| M' PLAN.md`). Evidence for each is in `projects/level-up/evidence/m<N>/` there (README per folder).

## Done

| # | What | Main files | Reference doc |
|---|---|---|---|
| M0 (2026-12-07) | Hyprland backup, `develop` synced, test VM | `tests/vm/vm.sh` | `tests/vm/README.md` |
| M1 (2026-12-07) | Theme Manager: 3 themes, `level-up-theme apply\|list\|current`, adapters for Sway, Waybar, Fuzzel, swaylock, Mako, GTK, Alacritty, btop | `theme-manager/`, `themes/`, `tests/theme-manager/` | `docs/theme-manager.md` ("Adding an app") |
| M2 (2026-12-07) | One-line installer, greetd + tuigreet, themed base configs, Nerd Font, optional NVIDIA module (D-018) | `setup.sh`, `install.sh`, `installer/lib.sh`, `installer/modules/*.sh`, `configs/`, `system/level-up-session` | `docs/installer.md` |
| M3 (2026-12-08) | Waybar modules, power menu, window switcher, low-battery alerts, mate-polkit, swaylock + swayidle, Thunar actions, screenshots, screen sharing with a picker | `bin/level-up-*`, `configs/{waybar,swayidle,xdg-desktop-portal-wlr,Thunar,systemd}`, `tests/desktop/`, `tests/vm/session.sh` | `docs/desktop.md`, `docs/screen-sharing.md` |
| M4 (2026-12-08) | Level-Up Settings (GJS, GTK 4, libadwaita): displays (drag-to-arrange, resolution, scale, rotation, Extend/Duplicate with wl-mirror, workspace per screen; saved as kanshi profiles), keyboard shortcuts (capture with the shortcuts inhibitor, clash and swap), power modes (power-profiles-daemon D-Bus, D-021), lock and screen-off times. Command line for tests | `settings-app/`, `bin/level-up-settings`, `bin/level-up-mirror`, `configs/level-up-settings/`, `configs/kanshi/`, `tests/settings-app/unit.js`, `settings` check in `tests/desktop/vm-desktop.sh` | `docs/settings-app.md` |
| M5 (2026-12-08) | Maintenance: automatic updates (dnf5-automatic, on after install) and daily restic backups of `/home` and `/etc` (off until turned on), Maintenance page in Level-Up Settings, root helper through pkexec (D-022) | `system/maintenance/` (helper `level-up-maintenance`, units, dnf drop-in, polkit action), `installer/modules/maintenance.sh`, `settings-app/lib/maintenance.js`, `settings-app/ui/maintenance.js` | `docs/maintenance.md` |
| Appearance (2026-12-08, after v3.0.0) | Six more themes, your own wallpaper and lock screen (`level-up-theme wallpaper|lockscreen`, D-024), Appearance page in Level-Up Settings, Thunar Set as Wallpaper / Lock Screen, Waybar back to the original layout (D-023), menu with Settings and Appearance | `themes/`, `licenses/themes.txt`, `theme-manager/bin/level-up-theme`, `settings-app/{lib,ui}/appearance.js`, `bin/level-up-background`, `configs/{waybar,Thunar}`, `bin/level-up-power-menu` | `docs/theme-manager.md`, `docs/settings-app.md`, `docs/desktop.md` |

Last VM results (M5, from `clean-install`): `vm-e2e.sh` 20/20; `vm-desktop.sh` 32/32 for each user; `run-in-vm.sh` 93 passed, 1 skipped (NVIDIA names).

## To do

| # | Milestone | Done when |
|---|---|---|
| M6 | Docs, `release/v3.0.0`, pull request to `main` | A clean VM install from the `main` one-liner. Open the pull request only with the owner's OK; never push or merge to `main` |

Each milestone: design note first, feature branch, VM tests, docs + repo CHANGELOG entry, `--no-ff` merge into `develop`, push, VM shutdown + snapshot, filing in the notes workspace (`conventions.md`), then update the handoff.
