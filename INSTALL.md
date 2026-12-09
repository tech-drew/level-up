# Installing Level-Up

Level-Up turns a fresh **Fedora Server 45** (x86_64) into a themed Sway desktop. It uses only Fedora's own repositories (plus RPM Fusion's NVIDIA driver repository, only if you have an NVIDIA card and choose its driver).

Before you start, read the [Compatibility and Security Disclaimer](docs/compatibility-and-security-disclaimer.md).

## 1. Install Fedora Server 45

- Download Fedora Server 45 from [fedoraproject.org/server](https://fedoraproject.org/server/download) and write it to a USB stick with Fedora Media Writer.
- During the install, create your user and tick **Make this user administrator** (so it can use `sudo`).
- No desktop is needed: Level-Up brings its own.

## 2. Run the one-line install

Log in as your user (on the console or over SSH) and run:

```bash
curl -fsSL https://raw.githubusercontent.com/tech-drew/level-up/main/setup.sh | bash
```

Prefer to read it first? Download, read, then run:

```bash
curl -fsSLO https://raw.githubusercontent.com/tech-drew/level-up/main/setup.sh
less setup.sh
bash setup.sh
```

- Run it as your normal user, **not** with `sudo` or as root. It asks for your password once.
- It shows what it will change and asks before it starts.
- If it finds an NVIDIA graphics card, it asks whether to install NVIDIA's own driver. Say no to keep the built-in open driver. Yes turns on RPM Fusion's NVIDIA driver repository (that one only) and keeps it on, so the driver updates with your system. This option is not tested on real hardware yet; details in [docs/installer.md](docs/installer.md#nvidia).
- It takes a while the first time (about 700 MB of packages).

## 3. Restart

```bash
sudo systemctl reboot
```

You get the Level-Up login screen. Log in, and Sway starts with the Level-Up theme.

- `Super + T` opens a terminal, `Super + S` the app launcher. All keys: [docs/keybindings.md](docs/keybindings.md).
- Change the theme: Level-Up Settings (Super+I) > Appearance, or `level-up-theme list`, then `level-up-theme apply nord` (also `gruvbox`, `everforest`, `catppuccin-mocha`, `rose-pine`, `midnight`, `daylight`, `solarized-light`, `level-up`).
- Your own wallpaper or lock screen: Super+I > Appearance, right-click an image in Thunar (Set as Wallpaper, Set as Lock Screen), or `level-up-theme wallpaper ~/Pictures/photo.jpg`.

## Running it again

Safe at any time, for example after an update of Level-Up:

```bash
~/.local/share/level-up/install.sh
```

It only changes what is different. A run with nothing to do ends with `Done: 0 changes`.

- If you edited a Level-Up config file, your file is kept and the new version is saved next to it as `<file>.level-up-new`.
- Files of yours that Level-Up replaces the first time are moved to `~/.local/state/level-up/backup/`.
- Your own Sway additions go in `~/.config/sway/config.d/`, your own Zsh additions in `~/.zshrc.local`. Updates never touch those.

## More users

Every user who wants the Level-Up desktop runs the same one-line install while logged in as themselves. The system part (packages, login screen) is already done, so it only sets up their own files.

## Options

| Setting | What it does |
|---|---|
| `LEVEL_UP_REF=develop` | Install another branch or tag (for testing). Use it with that branch's `setup.sh`: `curl -fsSL https://raw.githubusercontent.com/tech-drew/level-up/develop/setup.sh \| LEVEL_UP_REF=develop bash` |
| `LEVEL_UP_YES=1` | Don't ask before starting |

How the installer works, its modules and its logs: [docs/installer.md](docs/installer.md).
