# Installer

One command turns a fresh Fedora Server 45 into the Level-Up Sway desktop:

```bash
curl -fsSL https://raw.githubusercontent.com/tech-drew/level-up/main/setup.sh | bash
```

Safer form: download, read, then run.

```bash
curl -fsSLO https://raw.githubusercontent.com/tech-drew/level-up/main/setup.sh
less setup.sh
bash setup.sh
```

Run it as your normal user (not root). It asks for your sudo password once.

## What runs

```text
setup.sh   (small; safe to pipe into bash)
  checks the system, asks once, installs git,
  clones or updates Level-Up in ~/.local/share/level-up
        |
        v
install.sh (in the clone)
  runs the modules in order; each one is safe to re-run
        |
        v
packages -> fonts -> login -> desktop -> theme -> apps -> nvidia (only with an NVIDIA card)
```

### `setup.sh`

1. Checks `/etc/os-release`: Fedora 45, Server edition, x86_64. Anything else stops here.
2. Refuses to run as root.
3. Shows what it will change and asks to continue (read from the terminal, so it works through a pipe). With no terminal, set `LEVEL_UP_YES=1`.
4. Asks for sudo once and keeps it alive until the end.
5. Installs `git-core` if it is missing.
6. Clones Level-Up to `${XDG_DATA_HOME:-$HOME/.local/share}/level-up`, or updates the clone if it is already there. A clone with local edits is never overwritten: it stops and says so.
7. Runs `install.sh` from the clone.

The whole script is inside one function that is called on the last line, so a download cut short runs nothing.

### `install.sh` and its modules

`install.sh` does the same checks, then runs the modules in `installer/modules/`. You can re-run it at any time from the clone:

```bash
~/.local/share/level-up/install.sh            # everything
~/.local/share/level-up/install.sh --only theme,desktop
~/.local/share/level-up/install.sh --list     # the modules, in order
```

| Module | Installs or changes |
|---|---|
| `packages` | The desktop's Fedora packages: Sway, Waybar, Fuzzel, Mako, swaylock and swayidle, Alacritty, Fastfetch, Zsh and its two plugins, Tmux, Neovim and LazyVim's tools, btop, audio (PipeWire), screenshots (grim, slurp), Xwayland, what the Theme Manager needs (`dconf`, `gsettings-desktop-schemas`, `swaybg`, `mesa-dri-drivers`), the password prompt (`mate-polkit`), screen sharing (`xdg-desktop-portal`, `-wlr`, `-gtk`), what Waybar's buttons open (`pavucontrol`, `NetworkManager-tui`, `blueman`), and Level-Up Settings (`gjs`, `gtk4`, `libadwaita`, `kanshi`, `wl-mirror`, `power-profiles-daemon`; [settings-app.md](settings-app.md)). |
| `fonts` | Noto Sans Mono, Noto Sans, Font Awesome 7 (Fedora packages). The Nerd Font *Symbols Only* font from its GitHub release, checked against a pinned SHA-256, into `~/.local/share/fonts/level-up/`. It is a fallback for icons only. |
| `login` | greetd + tuigreet as the login screen (`/etc/greetd/config.toml`), the session starter `/usr/local/bin/level-up-session`, greetd enabled, and boot to `graphical.target`. |
| `desktop` | The base configs (table below), Zsh as your login shell, LazyVim, and the Level-Up commands in `~/.local/bin`: `level-up-fastfetch`, `level-up-power-menu`, `level-up-windows`, `level-up-screen-chooser`, `level-up-battery-watch`, `level-up-screenshot` ([desktop.md](desktop.md)). |
| `theme` | Links `~/.local/bin/level-up-theme`, wires btop, removes the old Level-Up icon theme of versions before 3.2.0, and applies the theme (which also builds the icons: Papirus in the theme's folder color) (the current one on a re-run, `level-up` the first time). |
| `apps` | Firefox, Thunar (with archives, video thumbnails and phones: `thunar-archive-plugin`, `file-roller`, `ffmpegthumbnailer`, `gvfs-mtp`), Mousepad, GNOME Calculator, GNOME Calendar, Fedora Media Writer, VLC, GIMP, OBS Studio, LibreOffice (Writer, Calc, Impress). |
| `maintenance` | Automatic updates and backups ([maintenance.md](maintenance.md)): `dnf5-plugin-automatic` and `restic`; the helper `/usr/local/bin/level-up-maintenance` and its polkit action; `/etc/dnf/automatic.conf.d/50-level-up.conf` (install updates, never restart); `level-up-backup.service` and `.timer` in `/etc/systemd/system`. The first install turns automatic updates on; backups stay off until you turn them on in Level-Up Settings. Later runs leave both switches as you set them. |
| `nvidia` | Only with an NVIDIA graphics card, and only if you say yes: NVIDIA's own driver from RPM Fusion's NVIDIA driver repository, which stays on for updates. Not tested on real hardware yet. See "NVIDIA" below. |

### Base configs

Every config sets layout only (sizes, gaps, padding, positions, keys). Colors and fonts come from the Theme Manager through one wiring line ([theme-manager.md](theme-manager.md), "Wiring an app").

| File | Wiring line |
|---|---|
| `~/.config/sway/config` (+ `keybindings.conf`) | `include ../level-up/theme/sway.conf` |
| `~/.config/waybar/config.jsonc`, `style.css` | `@import "../level-up/theme/waybar.css";` |
| `~/.config/fuzzel/fuzzel.ini` | `include=~/.config/level-up/theme/fuzzel.ini` |
| `~/.config/mako/config` | `include=~/.config/level-up/theme/mako.conf` |
| `~/.config/alacritty/alacritty.toml` | `import = ["~/.config/level-up/theme/alacritty.toml"]` |
| `~/.config/gtk-4.0/gtk.css` | `@import url("../level-up/theme/gtk4.css");` |
| `~/.config/btop/btop.conf` | `color_theme = "level-up"` (one line kept in your file) and the theme link |
| swaylock (lock key in `keybindings.conf`) | `swaylock -f -C ~/.config/level-up/theme/swaylock.conf` |
| `~/.config/level-up/settings/swayidle.conf` (lock and idle; first copy only, then the settings app's) | the same swaylock command |
| `~/.config/kanshi/config` | none: `include`s the settings app's screen layouts |
| `~/.local/share/applications/org.levelup.Settings.desktop` | none: Level-Up Settings in the app launcher |
| `~/.config/fastfetch/config.jsonc` | none: `level-up-fastfetch` reads the colors from `~/.config/level-up/theme/palette.conf` |
| `~/.zshrc`, `~/.config/tmux/tmux.conf` | none: they use the terminal's 16 colors, which the theme sets |
| `~/.config/nvim` | LazyVim starter (cloned). Its plugins download on first launch. |
| `~/.config/xdg-desktop-portal-wlr/config` | none: it names the screen-share picker |
| `~/.config/Thunar/uca.xml` | none: Thunar's right-click actions |
| `~/.config/systemd/user/level-up-session.target` | none: tells systemd the desktop runs (the portals need it) |

Your own additions go where an update never touches them:

- Sway: any file in `~/.config/sway/config.d/` (read last).
- Zsh: `~/.zshrc.local` (read last).

## Re-running is safe

Each step checks first and only changes what is different. The last line says how many changes were made; a second run says `0 changes`.

How config files are kept, per file:

| The file in your home is... | A run does... |
|---|---|
| missing | writes Level-Up's file |
| the same as Level-Up's | nothing |
| exactly what Level-Up wrote last time (you did not edit it) | updates it to the new Level-Up version |
| edited by you after Level-Up wrote it | keeps yours, saves the new version next to it as `<file>.level-up-new`, and says so |
| a file Level-Up never wrote (from before Level-Up) | moves yours to the backup folder, then writes Level-Up's |

What Level-Up last wrote is recorded (SHA-256 per file) in `~/.local/state/level-up/manifest`. Backups go to `~/.local/state/level-up/backup/<date-time>/`, with the same folder layout as your home.

System files (`/etc/greetd/config.toml`, `/usr/local/bin/level-up-session`) are compared and only replaced when different. The first time, Fedora's original `config.toml` is kept as `config.toml.fedora`.

## Packages

- Fedora's own repositories only (`fedora`, `updates`, and Fedora's default `fedora-cisco-openh264`). No COPR or other repositories. The one exception: if you choose the NVIDIA driver, RPM Fusion's `rpmfusion-nonfree-nvidia-driver` repository is turned on and stays on (see "NVIDIA").
- Weak dependencies are off for Level-Up's installs (`--setopt=install_weak_deps=False`), and every package is listed by name. This keeps the system small and the same on every machine. The few recommended packages that matter are listed explicitly (for example `vlc-plugin-ffmpeg`, `obs-studio-plugin-pwvideo`, `pipewire-pulseaudio`). Your own later `dnf install` commands keep Fedora's default.
- Packages already installed are skipped without calling dnf.

## Login

- greetd runs tuigreet on tty1. tuigreet shows the time, remembers the last user name, and starts `level-up-session`.
- `level-up-session` sets `XDG_CURRENT_DESKTOP=sway`, `XDG_SESSION_TYPE=wayland` and adds `~/.local/bin` to `PATH`, keeps the previous Sway log, then starts Sway with its log in `~/.local/state/level-up/sway.log`. When the NVIDIA driver is loaded it adds Sway's `--unsupported-gpu`. When Sway ends, it stops the systemd side of the session (`graphical-session.target`, which Sway started), so the next login starts clean.
- Fedora's `greetd-selinux` policy is installed so sessions get the normal SELinux user context.
- Any user on the machine can log in. Users who have not run the installer get Sway's default config.

## Logs

Each run writes `~/.local/state/level-up/install-<date-time>.log` (the last 10 are kept). The screen shows one line per step; the log has every command's full output. On an error the last lines of the log are shown with its path.

## Settings (environment variables)

| Variable | Default | What it does |
|---|---|---|
| `LEVEL_UP_REF` | `main` | Branch, tag or commit to install, for testing: `LEVEL_UP_REF=develop` |
| `LEVEL_UP_REPO` | `https://github.com/tech-drew/level-up.git` | Where to clone from. Tests point it at a git bundle. |
| `LEVEL_UP_YES` | unset | `1` answers the "continue?" question with yes (needed when there is no terminal) |
| `LEVEL_UP_NVIDIA` | ask | `yes` or `no` answers the NVIDIA question (only asked when an NVIDIA card is found) |

Example, installing the `develop` branch:

```bash
curl -fsSL https://raw.githubusercontent.com/tech-drew/level-up/develop/setup.sh | LEVEL_UP_REF=develop bash
```

## NVIDIA

Not tested on real hardware yet. The test VM has no NVIDIA card, so only the parts that don't need one are tested (see Testing).

- **Default:** the open `nouveau` driver, which is part of Fedora and needs nothing extra.
- **The question:** when the installer finds an NVIDIA graphics card (PCI vendor `10de`, a display device), it asks once, before anything is installed, whether to install NVIDIA's own driver. The answer is saved in `~/.local/state/level-up/nvidia-choice`, so a re-run doesn't ask again. `LEVEL_UP_NVIDIA=yes` or `no` answers it ahead of time; with no terminal and no answer, nothing is installed and the installer says how to add it later. With no NVIDIA card the module does nothing.
- **What "yes" does:**
  1. Installs `fedora-workstation-repositories` (Fedora's package with the RPM Fusion NVIDIA repository's definition, turned off). The signing key comes from Fedora's `distribution-gpg-keys`.
  2. Turns on one repository, `rpmfusion-nonfree-nvidia-driver`, with `dnf config-manager setopt` (written to `/etc/dnf/repos.override.d/`). No other RPM Fusion repository is turned on.
  3. The first time only: updates the whole system (`dnf upgrade`), as RPM Fusion advises, so the driver is built for the newest kernel and no half-updated libraries break the new kernel's boot image.
  4. Installs `akmod-nvidia` (builds the driver for each kernel) and `xorg-x11-drv-nvidia-cuda` (`nvidia-smi`, and video encoding for OBS). These pull in `kernel-devel` and the Wayland EGL libraries.
  5. With Secure Boot on (before step 4): installs `akmods` and `mokutil` (Fedora) and makes the driver's signing key (`kmodgenca`) before the first build, so the driver is signed.
  6. Builds the driver for the newest installed kernel (`akmods`), so the first restart already has it, and checks that the computer starts that kernel by default.
  7. With Secure Boot on, until the key is enrolled, says how to do that once: `sudo mokutil --import /etc/pki/akmods/certs/public_key.der`, pick a one-time password, restart, choose "Enroll MOK" on the blue screen. Until then the open driver is used.
- **Updates:** the NVIDIA repository stays on, so normal system updates (`sudo dnf upgrade`) keep the driver matched to new kernels, and `akmods` rebuilds it at boot after a kernel update. This is the one extra repository Level-Up keeps on, and only on machines where you chose the NVIDIA driver.
- **Sway:** `level-up-session` adds `--unsupported-gpu` when the NVIDIA driver is loaded. RPM Fusion's package keeps `nouveau` from loading (kernel arguments), and the driver's display mode (`nvidia-drm.modeset`) is on by default.
- **If the screen stays black** after the restart: press Ctrl+Alt+F3 for a text console (or use SSH), log in, and check `journalctl -b -u akmods` and `sudo dmesg | grep -i nvidia`. To use the open driver again, go back as below.
- **To go back:** `sudo dnf remove '*nvidia*'`, `sudo dnf config-manager setopt rpmfusion-nonfree-nvidia-driver.enabled=0`, `echo no > ~/.local/state/level-up/nvidia-choice`, and restart.

## Testing

Tests run in the test VM only, never on the developer's machine (see `tests/installer/README.md`):

- `tests/installer/run.sh`: unit tests for the helpers (config file rules, line edits, OS checks), the NVIDIA module with a fake PCI bus (finds the card, the yes/no answer, no terminal), config checks (wiring lines present, no colors or fonts in base configs, `sway -C`, `fuzzel --check-config`, `zsh -n`, Tmux), the scan for home paths and user names, and ShellCheck.
- `tests/installer/vm-e2e.sh`: from snapshot `clean-install`, runs the one-liner through a git bundle as the VM user, checks `dnf repolist`, runs it again and checks nothing changed, reboots to tuigreet, logs in, and takes screenshots. Then the same for a second user with a different name.
- `tests/desktop/vm-desktop.sh`: the desktop in a logged-in session with two screens (menus, battery alerts, lock, screenshots, screen sharing from Firefox and OBS, the polkit prompt from Media Writer). See [desktop.md](desktop.md), "Tested".
- NVIDIA "yes" path, by hand in the VM (no NVIDIA card there): a fake PCI bus (`LU_PCI_ROOT`) and `LEVEL_UP_NVIDIA=yes` make the installer turn on the repository, install and build the driver, and a re-run change nothing. Whether the driver then works on a real NVIDIA card is not tested yet.
