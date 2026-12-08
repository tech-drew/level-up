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
packages -> fonts -> login -> desktop -> theme -> apps -> nvidia (optional, not built yet)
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
| `packages` | The desktop's Fedora packages: Sway, Waybar, Fuzzel, Mako, swaylock, Alacritty, Fastfetch, Zsh and its two plugins, Tmux, Neovim and LazyVim's tools, btop, audio (PipeWire), screenshots (grim, slurp), Xwayland, and what the Theme Manager needs (`dconf`, `gsettings-desktop-schemas`, `swaybg`, `mesa-dri-drivers`). |
| `fonts` | Noto Sans Mono, Noto Sans, Font Awesome 7 (Fedora packages). The Nerd Font *Symbols Only* font from its GitHub release, checked against a pinned SHA-256, into `~/.local/share/fonts/level-up/`. It is a fallback for icons only. |
| `login` | greetd + tuigreet as the login screen (`/etc/greetd/config.toml`), the session starter `/usr/local/bin/level-up-session`, greetd enabled, and boot to `graphical.target`. |
| `desktop` | The base configs (table below), Zsh as your login shell, LazyVim, and `level-up-fastfetch` in `~/.local/bin`. |
| `theme` | Links `~/.local/bin/level-up-theme`, wires btop, unpacks the Level-Up icon theme, and applies the theme (the current one on a re-run, `level-up` the first time). |
| `apps` | Firefox, Thunar, Mousepad, GNOME Calculator, GNOME Calendar, Fedora Media Writer, VLC, GIMP, OBS Studio, LibreOffice (Writer, Calc, Impress). |
| `nvidia` | Not built yet. Planned: optional, only runs when an NVIDIA GPU is found and you say yes. See "NVIDIA" below. |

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
| `~/.config/fastfetch/config.jsonc` | none: `level-up-fastfetch` reads the colors from `~/.config/level-up/theme/palette.conf` |
| `~/.zshrc`, `~/.config/tmux/tmux.conf` | none: they use the terminal's 16 colors, which the theme sets |
| `~/.config/nvim` | LazyVim starter (cloned). Its plugins download on first launch. |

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

- Fedora's own repositories only (`fedora`, `updates`, and Fedora's default `fedora-cisco-openh264`). No COPR, RPM Fusion (unless you choose NVIDIA) or other repositories.
- Weak dependencies are off for Level-Up's installs (`--setopt=install_weak_deps=False`), and every package is listed by name. This keeps the system small and the same on every machine. The few recommended packages that matter are listed explicitly (for example `vlc-plugin-ffmpeg`, `obs-studio-plugin-pwvideo`, `pipewire-pulseaudio`). Your own later `dnf install` commands keep Fedora's default.
- Packages already installed are skipped without calling dnf.

## Login

- greetd runs tuigreet on tty1. tuigreet shows the time, remembers the last user name, and starts `level-up-session`.
- `level-up-session` sets `XDG_CURRENT_DESKTOP=sway`, `XDG_SESSION_TYPE=wayland` and adds `~/.local/bin` to `PATH`, keeps the previous Sway log, then starts Sway with its log in `~/.local/state/level-up/sway.log`. When the NVIDIA driver is loaded it adds Sway's `--unsupported-gpu`.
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
| `LEVEL_UP_NVIDIA` | ask | Planned with the `nvidia` module: `yes` or `no` answers the NVIDIA question |

Example, installing the `develop` branch:

```bash
curl -fsSL https://raw.githubusercontent.com/tech-drew/level-up/develop/setup.sh | LEVEL_UP_REF=develop bash
```

## NVIDIA

Default: the open `nouveau` driver (in Fedora), which needs nothing extra.

Planned, not built yet: when an NVIDIA GPU is found, the installer asks whether to install NVIDIA's own driver from RPM Fusion. The `nvidia` module waits on one choice: how the driver keeps getting updates (keep only the narrow RPM Fusion NVIDIA repo enabled, or enable it just for each Level-Up update run).

## Testing

Tests run in the test VM only, never on the developer's machine (see `tests/installer/README.md`):

- `tests/installer/run.sh`: unit tests for the helpers (config file rules, line edits, OS checks), config checks (wiring lines present, no colors or fonts in base configs, `sway -C`, `fuzzel --check-config`, `zsh -n`, Tmux), the scan for home paths and user names, and ShellCheck.
- `tests/installer/vm-e2e.sh`: from snapshot `clean-install`, runs the one-liner through a git bundle as the VM user, checks `dnf repolist`, runs it again and checks nothing changed, reboots to tuigreet, logs in, and takes screenshots. Then the same for a second user with a different name.
