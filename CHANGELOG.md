# Changelog

### Notes:
- All timestamps are in Pacific Standard Time (PST).
- Changes made before 2025-09-02 12:00 were grouped into the initial setup entry.
- Initial development began around July 2025. Early changes from the first couple of months were not consistently documented, as the project was not yet being actively tracked.
- I'm new to GitHub, Linux, scripting and programming, so this changelog format may evolve as I learn.

## 2026-12-08 18:26 - Version 3.2.0: icons in the theme's colors (release)

Level-Up 3.2.0 replaces the Level-Up icon theme with **Papirus** from Fedora's repository, with the folders in each theme's color: violet for Level-Up, orange for Gruvbox, nordic for Nord, and so on. Changing the theme now changes the icons too, live. The entry below has the details.

### Updated:
- Icons: Papirus (`papirus-icon-theme`, `-dark`, `-light`), built per theme by the Theme Manager; palette key `icon_folders`.
- README screenshots show the new icons.

### Removed:
- The Level-Up icon theme (a purple Breeze Dark variant). The installer removes it from your home folder.

### Verified (VM):
- `feature/icon-theme` (same code as this release): upgrade from v3.1.0 for two users; from `clean-install`: `vm-e2e.sh` 20/20, `run-in-vm.sh` 98 passed (2 skipped), `vm-desktop.sh` 39/39 and 12/12, Theme Manager 70 unit checks and the live test 37/37.
- `release/v3.2.0` from `clean-install` with the real one-liner from GitHub (`vm-e2e.sh --github release/v3.2.0`): 20/20 for two users (a re-run changes nothing).


## 2026-12-08 18:25 - Icons follow the theme (Papirus)

The icons are now **Papirus** (Fedora's `papirus-icon-theme`), with the folders in each theme's color, instead of the Level-Up icon theme, whose folders were purple in every theme. Design: `docs/theme-manager.md` (Icons).

### Added:
- An `icons` step in the Theme Manager: it builds the icon theme `Level-Up-A` or `Level-Up-B` in `~/.local/share/icons` (Papirus-Dark or Papirus-Light, folders linked to Papirus's folder icons in the theme's color) and switches GTK to it; running apps such as Thunar update at once. Fuzzel uses it too.
- Palette key `icon_folders` (one of Papirus's 25 folder colors); without it, the color nearest the accent. The nine themes: Level-Up and Catppuccin Mocha violet, Midnight and Solarized Light blue, Daylight teal, Nord nordic, Gruvbox orange, Everforest green, Rose Pine pink.
- Packages: `papirus-icon-theme`, `papirus-icon-theme-dark`, `papirus-icon-theme-light` (Fedora repository).

### Removed:
- `themes/level-up-icon-theme.tar.gz` and its license file. The installer removes the unpacked copy from `~/.local/share/icons` where it put it.

### Verified (VM):
- Upgrade from v3.1.0 (snapshot `v3.1.0-release`): Papirus installed, the old icon theme removed, no errors, for both users.
- From `clean-install` (this branch, bundle): `vm-e2e.sh` 20/20 (a re-run changes nothing); `run-in-vm.sh` 98 passed, 2 skipped; `vm-desktop.sh` 39/39 (`lvtest`, with the new check: a Gruvbox click gives a Level-Up icon slot with orange folders) and 12/12 (`qa-second`); Theme Manager 70 unit checks and the live test 37/37 (Thunar recolors with Papirus).
- The icons step takes about a second when the color changes (it first hit the 15-second reload limit; rewritten), and nothing when it does not.

## 2026-12-08 16:46 - Version 3.1.0: Appearance (release)

Level-Up 3.1.0 adds an **Appearance** page and six more themes, lets you pick your own wallpaper and lock-screen picture, and brings Waybar back to the original Level-Up layout. The two entries below have the details.

### Added:
- **Nine themes** (six new: Nord, Gruvbox Dark, Everforest, Catppuccin Mocha, Rose Pine, Solarized Light), shown as cards in Level-Up Settings > **Appearance**; one click recolors the whole desktop.
- **Your own wallpaper and lock screen**: from the Appearance page, Thunar's right-click **Set as Wallpaper** / **Set as Lock Screen**, or `level-up-theme wallpaper|lockscreen`. Your choice stays when you change the theme.
- The menu (Super+X, or the power icon on the bar) opens **Settings** and **Appearance**.
- README screenshots of the Sway edition, and `tests/vm/readme-shots.sh` to re-take them.

### Updated:
- **Waybar** in the original Level-Up layout: the menu and the clock on the left, the workspaces in the middle, the tray, network, sound and battery on the right.

### Removed:
- The bar's brightness, CPU, memory, keep-awake, Bluetooth and launcher modules (the brightness keys still work; Bluetooth Manager is in the app launcher).

### Verified (VM):
- Upgrade from v3.0.0 (snapshot `m6-release`) with the one-liner from `develop`: 7 changes for each user, no errors; the Appearance checks 8/8.
- `develop` (70ea101, the same code) from `clean-install` with the real one-liner (`vm-e2e.sh --github develop`): 20/20 for two users; `vm-desktop.sh` 38/38 (`lvtest`) and 11/11 (`qa-second`: session, menus, appearance); `run-in-vm.sh` 98 passed, 2 skipped (NVIDIA names; ShellCheck runs on the host, clean).
- `release/v3.1.0` from `clean-install` with the real one-liner from GitHub (`vm-e2e.sh --github release/v3.1.0`): 20/20 for two users.


## 2026-12-08 16:45 - README screenshots of the Sway edition

### Added:
- Six screenshots in the README, taken in the test VM at 2560x1600 like the Hyprland edition's: the desktop, Alacritty with Fastfetch next to Thunar, btop, the Fuzzel launcher, Level-Up Settings > Appearance, and the same two apps in four themes (`project-screenshots/sway-*`).
- `tests/vm/readme-shots.sh`: re-takes them in the VM (one big screen, default theme and wallpaper; btop's network box hidden because in the VM it shows the host's LAN address).


## 2026-12-08 14:32 - Appearance: themes, wallpaper, lock screen and the original bar

An **Appearance** page in Level-Up Settings, six more themes, your own wallpaper and lock-screen picture, and Waybar back in the original Level-Up layout. Design: `docs/theme-manager.md`, `docs/settings-app.md`, `docs/desktop.md`.

### Added:
- **Six themes** from well-known color schemes (MIT, credits in `licenses/themes.txt`): Nord, Gruvbox Dark, Everforest, Catppuccin Mocha, Rose Pine (dark) and Solarized Light. Nine in all.
- Level-Up Settings, **Appearance** (Super+I, or the menu): a card per theme drawn in its colors (click to use it), and pickers for the **wallpaper** and the **lock screen** picture, each with a way back to the default.
- `level-up-theme wallpaper|lockscreen <image|#rrggbb|default>` and `level-up-theme backgrounds`. The image (PNG or JPEG) is copied into `~/.config/level-up/backgrounds/`; your choice stays when you change the theme; the lock screen shows the wallpaper unless you chose one for it.
- Thunar: right-click a PNG or JPEG, **Set as Wallpaper** or **Set as Lock Screen** (`level-up-background`, with a notification). These were in the v2 brief but missing from v3.0.0.
- The menu (Super+X, or the power icon) starts with **Settings** and **Appearance**.

### Updated:
- **Waybar** is back to the original layout: the menu and the clock on the left, the workspaces in the middle, the tray, network, sound and battery on the right; bold text, numbers before icons. The brightness, CPU, memory, keep-awake, Bluetooth and launcher modules are gone (the brightness keys still work; Bluetooth Manager is in the app launcher).
- Docs: README, INSTALL, `desktop.md`, `settings-app.md`, `theme-manager.md`, `keybindings.md`.

### Verified (VM, two screens):
- `vm-e2e.sh` from `clean-install`: 20/20 (both users). `tests/theme-manager/run.sh`: 62 passed (golden files for all nine themes; 12 new checks for wallpaper and lock screen). `run-in-vm.sh`: 98 passed, 0 failed, 2 skipped (NVIDIA names, ShellCheck: run on the host).
- `vm-desktop.sh`: the full run for `lvtest` (all earlier checks still pass), and `--only appearance` for both users: the bar's layout, a theme card clicked in the window turns the bar orange (Gruvbox), a wallpaper picked in the window's file picker, a lock-screen picture from Thunar's action (notification, and the locked screen shows it), back to the defaults.

## 2026-12-08 12:13 - Version 3.0.0: the Sway edition (release, milestone M6)

Level-Up 3.0.0 replaces the Hyprland edition for Fedora KDE Plasma with a Sway desktop on a minimal Fedora Server 45, installed by one command and built only from Fedora's own repositories. The Hyprland edition is kept in the `archive/hyprland` branch and the `v2.3-hyprland-final` tag. The entries below (M1 to M5) have the details.

### Added:
- **One-line install** (`setup.sh`, `install.sh`): Fedora packages only, safe to re-run, keeps your edited configs; greetd + tuigreet login; optional NVIDIA driver from RPM Fusion's NVIDIA repository only (M2).
- **Theme Manager** (`level-up-theme`): three themes that recolor Sway, Waybar, Fuzzel, swaylock, Mako, GTK, Alacritty and btop at once (M1).
- **Desktop**: Waybar, power menu, window switcher, battery alerts, password prompts (mate-polkit), auto-lock, screenshots, and screen sharing with a picker that names each screen (M3).
- **Level-Up Settings** (Super+I): displays (drag to arrange, rotate, duplicate), keyboard shortcuts, power modes, lock times (M4), and automatic updates and daily backups of `/home` and `/etc` (M5).
- Docs: `docs/releasing.md` (how a version reaches `main`); new screenshots in `project-screenshots/`.

### Updated:
- README (status, screenshots, known limits), `docs/branches.md` (current branches), `docs/post-install-resources.md` (Sway wiki, NVIDIA note); the VPN and SSH guides say they were written for the Hyprland edition.

### Removed:
- The Hyprland edition's configs (since M1; kept in `archive/hyprland`).

### Verified (VM):
- `release/v3.0.0` (2e9b0b0) from `clean-install` with the real one-liner from GitHub (`vm-e2e.sh --github release/v3.0.0`): 20/20 for two users; `vm-desktop.sh` 32/32 for each user; `run-in-vm.sh` 93 passed, 1 skipped (NVIDIA names), ShellCheck clean.
- Not yet: the same one-liner from `main` (after the pull request is merged).

## 2026-12-08 12:09 - Maintenance: automatic updates and backups (milestone M5)

Automatic updates with Fedora's dnf5-automatic, and daily restic backups of `/home` and `/etc`, both switched on the new **Maintenance** page of Level-Up Settings. Design: `docs/maintenance.md`.

### Added:
- **Automatic updates** (on after install): `dnf5-plugin-automatic` installs the updates it finds once a day and never restarts the machine (`/etc/dnf/automatic.conf.d/50-level-up.conf`).
- **Backups** (off until you turn them on): `restic` backs up `/home` and `/etc` once a day (`level-up-backup.timer`, `Persistent=true`), encrypted with a random password made on the machine (`/etc/level-up/backup.key`, root only). Caches, the trash and container images are left out; 7 daily, 4 weekly and 12 monthly backups are kept. A missing backup folder (an unplugged drive) is an error, never a new empty backup.
- `level-up-maintenance` (root helper, `/usr/local/bin`): `status`, `updates on|off`, `backup on|off|folder|now|run|snapshots|restore|key`. Level-Up Settings runs it through `pkexec` with its own polkit action (one password prompt covers five minutes).
- Level-Up Settings, **Maintenance**: the two switches, the backup folder (Change…), the last backup and Back up now, a warning when the backup is on the same disk; `level-up-settings updates|backup` on the command line.
- Installer module `maintenance` (between `apps` and `nvidia`). The first install turns automatic updates on; re-runs leave both switches alone.
- Tests: unit tests for the page's text, and a `maintenance` check in `tests/desktop/vm-desktop.sh` (both switches through the password prompt, Back up now, a restore, the timer firing, a check-only dnf5-automatic run).

### Updated:
- Docs: `settings-app.md`, `installer.md`, README; the installer's "Continue?" text mentions automatic updates.

### Verified (VM, two screens):
- From `clean-install`: `vm-e2e.sh` 20/20 (both users); `vm-desktop.sh` 32/32 for `lvtest` and 32/32 for `qa-second` (10 new `maintenance` checks: both switches through the password prompt, Back up now, a restore with the same bytes and owner, the timer firing, a check-only dnf5-automatic run); `run-in-vm.sh` 93 passed, 1 skipped (NVIDIA names), ShellCheck clean.
- Also by hand: a folder with other files gets a `level-up-backup` folder inside it; an unplugged drive fails the backup with "is the drive connected?" and creates nothing; a backup made with another password is refused; system folders such as `/etc` are refused.

## 2026-12-08 11:23 - Level-Up Settings: displays, keys, power (milestone M4)

A settings app for the Sway desktop, in GJS with GTK 4 and libadwaita (D-004), so it follows the theme. Super+I opens it, or "Level-Up Settings" in the app launcher. Design: `docs/settings-app.md`.

### Added:
- **Displays**: drag the screens to arrange them (they snap edge to edge, like Windows); resolution, scale, rotation, on/off; Extend or Duplicate (`wl-mirror`, full screen on the other screen); the workspaces each screen holds. Apply asks "Keep these display settings?" and goes back after 15 seconds without an answer.
- Each layout is saved as a kanshi profile for that set of screens, so it comes back at login, when a screen is plugged in, and after a Sway reload (which resets live screen changes).
- **Keyboard shortcuts**: every Level-Up key with a plain name; click one and press the new keys (Sway lets the app have the keys while it listens); a taken key can be swapped; Reset puts Level-Up's key back.
- **Power**: Power saver / Balanced / Performance through power-profiles-daemon's D-Bus API, and the lock and screen-off times.
- `level-up-settings` command line (displays, workspace, keys, idle, power) using the same code; `level-up-mirror` (start, stop, status of the Duplicate mirror).
- Packages: `gjs`, `gtk4`, `libadwaita`, `kanshi`, `wl-mirror`, `power-profiles-daemon` (D-021: it requires `/usr/bin/python3` for its `powerprofilesctl` script, which Fedora Server already has; Level-Up uses only the D-Bus API).
- Tests: GJS unit tests (`tests/settings-app/unit.js`, run by `tests/installer/run.sh`) and a `settings` check in `tests/desktop/vm-desktop.sh` (a real mouse drag in the window, Apply and Keep, the 15-second way back, rotate, Duplicate and Extend, workspace per screen, a new key pressed in the window, idle times, power mode).

### Updated:
- Sway config: starts kanshi (`exec_always kanshictl reload || kanshi`), reads `~/.config/level-up/settings/sway-*.conf` after `keybindings.conf`, runs swayidle on the app's file, floats the app's window; Super+I opens the app.
- swayidle's config moved to `~/.config/level-up/settings/swayidle.conf` (written once by the installer, then by the app); `~/.config/swayidle/config` is no longer installed.
- Installer: `seed_file` (a first copy only); `~/.config/kanshi/config`; the app's launcher entry; after `keybindings.conf` changes, `level-up-settings keys refresh` drops changed keys whose Level-Up key is gone.
- Docs: `desktop.md` (power, lock and idle), `keybindings.md` (Super+I, changing a key), `installer.md`, README.

### Verified (VM, two screens):
- From `clean-install`: `vm-e2e.sh` 20/20 (both users); `vm-desktop.sh` 24/24 for `lvtest`, and for `qa-second` 21 + the 11 `settings` checks after a test fix (per-user temporary files); `run-in-vm.sh` 88 passed, 1 skipped (NVIDIA names), ShellCheck clean.
- Power modes: switching works with the placeholder driver only; the effect on real hardware is unverified.

## 2026-12-08 09:00 - Desktop: bar, menus, alerts, lock and screen sharing (milestone M3)

The Sway desktop gets the everyday pieces: a full Waybar, Fuzzel menus, low-battery alerts, password prompts, lock and idle, Thunar actions, screenshots, and screen sharing of one chosen screen for Zoom, web calls and OBS. Design and reference: `docs/desktop.md`; how to share: `docs/screen-sharing.md`.

### Added:
- Waybar modules: app launcher, idle inhibitor (keep the screen awake), volume, network, Bluetooth, CPU, memory, brightness, battery and a power button. Battery, brightness and Bluetooth hide on computers that lack them.
- Fuzzel menus in `bin/`: `level-up-power-menu` (Super+X), `level-up-windows` (Super+Tab), and `level-up-screen-chooser`, the picker that opens when an app asks to share a screen (screens numbered left to right, then windows).
- `level-up-battery-watch`: Mako alerts at 20, 10 and 5 % while the battery discharges.
- `level-up-screenshot`: Print (the focused screen) and Super+Shift+S (an area) save to Pictures/Screenshots and copy to the clipboard.
- Lock and idle with swayidle (`~/.config/swayidle/config`): lock after 5 minutes, screens off after 10, lock before sleep. Full-screen windows keep the screen awake.
- Password prompts with `mate-polkit` (GTK, so it follows the theme), for example when Fedora Media Writer writes a USB stick.
- Screen sharing: `xdg-desktop-portal-wlr` and `xdg-desktop-portal-gtk`, with Level-Up's picker; `level-up-session.target` starts systemd's `graphical-session.target`, which the portals need.
- Thunar: "Open Terminal Here" and "Edit as Text" actions, archives (`thunar-archive-plugin`, File Roller), video thumbnails, phones (`gvfs-mtp`).
- Super+N and Super+Shift+N close and bring back notifications.
- Tests: unit tests for the new scripts and configs in `tests/installer/run.sh`; `tests/desktop/vm-desktop.sh`, a live test in the VM with two screens (Firefox and OBS each capture the chosen screen; Media Writer asks for the password through polkit and writes a virtual USB stick); `tests/vm/session.sh` to drive a desktop session in the VM.

### Updated:
- `level-up-session` stops the systemd side of the session when Sway ends.
- The brightness keys refresh Waybar. The volume control (`pavucontrol`), Blueman, Media Writer and the portal's file dialog open floating.
- `README.md`, `docs/installer.md`, `docs/keybindings.md`, `docs/logging-locations-and-troubleshooting.md` and the test READMEs.

### Removed:
- `docs/hyprland-wayland-screen-capture.md` (Hyprland only); `docs/screen-sharing.md` replaces it.

## 2026-12-07 23:45 - Optional NVIDIA driver (milestone M2)

When the installer finds an NVIDIA graphics card, it asks whether to install NVIDIA's own driver. Not tested on real hardware yet.

### Added:
- `installer/modules/nvidia.sh`: only with an NVIDIA card and your yes (or `LEVEL_UP_NVIDIA=yes`). Turns on RPM Fusion's `rpmfusion-nonfree-nvidia-driver` repository, and only that one, using Fedora's own definition of it (`fedora-workstation-repositories`). The repository stays on so normal system updates keep the driver matched to new kernels. The first time, it updates the whole system (as RPM Fusion advises), then installs `akmod-nvidia` and `xorg-x11-drv-nvidia-cuda`, builds the driver for the newest kernel, and checks that the computer starts that kernel. With Secure Boot on, it makes the driver's signing key before the build and explains the one-time key enrollment.
- NVIDIA tests in `tests/installer/run.sh` (a fake PCI bus and fake Secure Boot state). In the test VM, a fake NVIDIA card was used to check that the repository is turned on, the driver installs and builds, a re-run changes nothing, and the VM still starts to the desktop.

### Updated:
- `install.sh`: modules can ask their questions before anything is installed, so the rest runs unattended.
- `docs/installer.md`, `INSTALL.md`, `README.md` and `docs/compatibility-and-security-disclaimer.md`: the NVIDIA option and its one extra repository.

## 2026-12-07 23:00 - One-line installer and Sway desktop (milestone M2)

One command now turns a fresh Fedora Server 45 install into the themed Level-Up Sway desktop, using only Fedora's own repositories. Running it again changes nothing. Design: `docs/installer.md`.

### Added:
- `setup.sh`: the one-line install (`curl ... | bash`). Clones Level-Up into `~/.local/share/level-up` and starts the installer. `LEVEL_UP_REF` picks a branch, tag or commit.
- `install.sh` and `installer/`: the installer, in modules (packages, fonts, login, desktop, theme, apps). Each step checks first and only changes what is missing. Configs you edited are kept (the new version is saved next to them as `.level-up-new`); other replaced files are backed up to `~/.local/state/level-up/backup/`.
- Login screen: greetd with tuigreet, starting Sway through `system/level-up-session`.
- Fonts: Noto, Font Awesome, and the Nerd Fonts "Symbols Only" font (v3.5.1, checksum checked).
- Base configs in `configs/` for Sway, Waybar, Fuzzel, Mako, Alacritty, GTK 4, Fastfetch, tmux and Zsh. Each one includes its Theme Manager file and sets no colors or fonts of its own.
- `bin/level-up-fastfetch`: Fastfetch in the theme's colors, shown when a terminal opens.
- LazyVim as the Neovim setup.
- `tests/installer/`: unit tests, a package-name check, a test that no home paths or user names are hard-coded, ShellCheck, and an end-to-end test that installs in the test VM and logs in through tuigreet as two different users.

### Updated:
- `README.md`, `INSTALL.md`, `docs/keybindings.md`, `docs/logging-locations-and-troubleshooting.md`, `docs/acknowledgments.md` and `docs/compatibility-and-security-disclaimer.md` now describe the Sway edition.
- `theme-manager/bin/level-up-theme`: its Sway config check now runs in a private runtime folder, so it no longer leaves a stray Wayland socket behind.

### Removed:
- The Hyprland edition files that the Sway configs replace: `configs/hypr/`, `configs/wofi/`, `configs/waybar/config` and its power-menu script, `configs/alacritty/alacritty-colors.toml`, `configs/fastfetch/config.toml`, `scripts/`, the Hyprland, hyprlock and Wofi license notes, and `.gitignore` (it only ignored Hyprland lock files). (These removals landed in the commit that added `setup.sh`.)

## 2026-12-07 21:45 - Theme Manager (Sway Edition, milestone M1)

One command, `level-up-theme apply <name>`, now changes the colors and fonts of Sway, Waybar, Fuzzel, swaylock, Mako, GTK (Thunar), Alacritty and btop, live, with no logout. Design and contract: `docs/theme-manager.md`.

### Added:
- `themes/level-up/palette.conf` (the original look, from the old Alacritty, Waybar and Wofi colors), `themes/midnight/palette.conf` (dark) and `themes/daylight/palette.conf` (light).
- `theme-manager/bin/level-up-theme`: the `apply`, `list` and `current` commands. Bash and sed only.
- `theme-manager/adapters/`: one template and one reload hook per app (8 apps).
- `tests/theme-manager/`: unit tests, golden files, a live test in a headless Sway session, test configs, and `run-in-vm.sh` to run them all in the test VM.
- `docs/theme-manager.md`: how it works, the palette keys, how each app includes its theme file, and how to add an app.

### 2026-02-06

| Type        | Issue / Description                                  | Changes Summary                                  |
|------------|------------------------------------------------------|-------------------------------------------------|
| Feature    | [#1](https://github.com/tech-drew/level-up/issues/1) Network Widget | Added nm-applet to Waybar and removed the network widget.|

## 2025-12-17 22:30 - nm-applet added to autostart. Removed "network" from waybar tray.

### Updated:
- `configs/waybar/config` Removed network from the tray.
- Added nm-applet to `configs/hypr/autostart.conf`.


## 2025-12-04 21:30 - Merged Branch 2.3 and 2.2 together

### Updated:
- `docs/compatibility-and-security-disclaimer.md` now correctly lists both Fedora 42 KDE Plasma Desktop Edition and Fedora 43 KDE Plasma Desktop Edition.
- Renamed branch `v2.2.0-fedora-kde-hyprland-and-waybar-logs` to `v2.3.0-fedora-kde-refactor-hyprland-conf` after merging the branches together.

### Removed:
- Deleted branch `v2.3.0-fedora-kde-refactor-hyprland-conf`

## 2025-12-01 21:00 - Added configurations in keybindings.conf and looknfeel.conf 

### Updated:
- `level-up/configs/hypr/hyprland.conf` Added the screencopy section for screen capture recording.
- `level-up/configs/hypr/hyprland.conf` Moved the variables above the source files.
- `level-up/configs/hypr/hyprland.conf` `level-up/configs/hypr/keybindings.conf` as a source file.
- `level-up/configs/hypr/hyprland.conf` `level-up/configs/hypr/looknfeel` as a source file.
- `level-up/configs/hypr/keybindings.conf` Added the `level-up` keybindings to the file.
- `level-up/configs/hypr/looknfeel.conf` Added the `level-up` theming to the file.


## 2025-11-30 23:00 - Added configurations in input.conf and monitors.conf 

### Updated:
- `level-up/configs/hypr/hyprland.conf` with an update note on source files included 
- `level-up/configs/hypr/hyprland.conf` `level-up/configs/hypr/monitors.conf` as a source file.
- `level-up/configs/hypr/hyprland.conf` `level-up/configs/hypr/input.conf` as a source file.
- `level-up/configs/hypr/monitors.conf` Added some common resolutions information along with helpful comments on usage for end-users.
- `level-up/configs/hypr/inputs.conf` Added keyboard input information

## 2025-11-24 23:00 - Created separate config files for the hyprland.conf. Files are empty and need to be filled in later.

### Added:
- `level-up/configs/hypr/autostart.conf`
- `level-up/configs/hypr/input.conf`
- `level-up/configs/hypr/keybindings.conf`
- `level-up/configs/hypr/looknfeel.conf`
- `level-up/configs/hypr/monitors.conf`    

## 2025-11-23 14:00 - Merged v2.0.0-beta-fedora-kde and v2.1.0-fedora-kde-installer-logs into the main branch, preserving history.

### Added:
- `level-up/install.sh` btop was added to the installed packages
- Added a btop keybinding `$mainmod + ESC` to `level-up/configs/hypr/hyprland.conf`

### Removed:
- Deprecated `v2.0.0-beta-fedora-kde` and `v2.1.0-fedora-kde-installer-logs` branches. The deprecated branches were removed after successful integration into `v2.2.0-fedora-kde-hyprland-and-waybar-logs`.

### Added:
- Added `level-up/docs/keybindings` as a resource.

## 2025-11-17 19:00 - Created Keybindings documentation. Updated level-up-icon-theme.tar.gz

### Added:
- Added `level-up/docs/keybindings` as a resource.

### Changed:
- Updated `level-up/themes/level-up-icon-theme` to contain the correct folder structure


## 2025-11-14 23:30 - Updated CHANGELOG.md formatting and Project Screenshots

### Changed:
- Renamed `level-up/documentation` folder to `level-up/docs` to match best practices


## 2025-11-14 13:30 - Updated CHANGELOG.md formatting and Project Screenshots

### Changed:
- Updated `level-up/CHANGELOG.md` with updated formatting to match best practices
- Updated `level-up/install.sh` to use the `level-up/wallpapers/level-up.png`
- Updated `level-up/configs/hypr/hyprland.conf` exec-once swww line to use the `level-up/wallpapers/level-up.png` wallpaper.
- Updated `level-up/configs/hypr/hyprlock.conf` to use the `level-up/wallpapers/level-up.png` wallpaper.
- Updated `level-up/project-screenshots/screenshot1.png` to use the `level-up/wallpapers/level-up.png` wallpaper
- Updated `level-up/project-screenshots/screenshot3.png` to use the `level-up/wallpapers/level-up.png` wallpaper.
- Updated `level-up/project-screenshots/screenshot4.png` to use the `level-up-icon-theme`. 

### Removed
- `level-up/wallpapers/end_4HyprlandWallpaper.png`

## 2025-11-12 07:00 - Updated logging and level-up-icon-theme 

### Added:
- Added the Arch wiki to `level-up/documentation/post-install-resources` as a resource.

### Changed:
- Updated `level-up/configs/hyprland.conf` with better logging support and added two environmental variables to help with theme import (dbus, systemctl line). Additionally a comment was left on hyprland-qtutils line as it prevents the installer from successfully completing on Fedora 43
- Updated `level-up/documentation/logging-locations-and-troubleshooting` with more details regarding hyprland logs
- Updated `level-up/documentation/compatibility-and-security-disclaimer` with notes on why this project is not compatible with Fedora 43 and added some information on a known issue with using `Alacritty` within a virtual machines.

### Removed:
- Removed the Noble resource  from the `level-up/documentation/post-install-resources` as it is not needed now that the project is on Fedora 42 KDE Plasma


## 2025-11-11 12:00 - Updated logging and level-up-icon-theme 

### Added:
- level-up/themes/.gitkeep

### Changed:
- Updated `level-up/README.md` to fix typos
- Updated `level-up/scripts/logging.sh` to be consistent with log formatting in the install.sh
- Updated `level-up/documentation/lessons-learned.md` to fix typos
- Updated `level-up/themes/level-up-icon-theme` to fix errors and improve hyprland compatibility


## 2025-11-10 00:00 - Updated documentation 

### Added:
- `level-up/scripts/logging.sh`
- `level-up/themes/level-up-icon-theme.tar.gz`
- `level-up/themes/level-up-icon-theme-old-backup.tar.gz`
- `level-up/licenses/level-up-icon-theme.txt`

### Changed:
- Updated `level-up/README.md` to include a note about the `level-up-icon-theme` licensing.
- Adjusted `level-up/scripts/launch-hyprland-with-logging` to include a more robust logging solution
- Adjusted `level-up/scripts/launch-waybar-with-logging` to include a more robust logging solution
- Adjusted `level-up/install.sh` to include a more robust logging solution, Section 11 Install Level-Up Icon Theme, Echo Output for each section


## 2025-11-05 22:00 - Updated documentation 

### Changed:
- updated `level-up/README.md` for consistent writting.
- updated `level-up/documentation/compatibility-and-security-disclaimer` for consistent writting.
- updated `level-up/documentation/lessons-learned.md` with updated future plans
- updated `level-up/documentation/branches.md` added a new issue to `v2.2.0-beta-fedora-kde-hyprland-and-waybar-with-logging`


## 2025-11-02 22:30 - Updated documentation and fixed launch-hyprland-wth-logging.sh

### Added:
- `level-up/scripts`
- `level-up/scripts/launch-hyprland-wth-logging.sh`
- `level-up/scripts/launch-waybar-wth-logging.sh`

### Changed:
- updated `level-up/README.md` to fix a broken link
- updated `level-up/install.sh` to create `level-up.desktop` which is used as an SDDM login option to start the project with logging.
- updated `level-up/documentation/logging-locations-and-troubleshooting.md` with updated logging informatino.
- updated `level-up/documentation/lessons-learned.md` with updated future plans
- updated `level-up/documentation/awknowledgements.md` to fix broken links


## 2025-10-28 22:30 - Created branches.md documentation for branch changes.

### Added:
- Created `level-up/documentation/branches.md`

### Changed:
- updated `level-up/README.md` to include a link to the `level-up/documentation/branches.md`. 


## 2025-10-28 21:30 - Added Logging for Hyprland, Waybar, and Documentation Update

### Added:
- Logging enabled for Hyprland: Configured logging in `level-up/hypr/hyprland.conf` to capture detailed logs.
- Logging enabled for Waybar: Configured Waybar’s built-in logging functionality to capture logs.
- Created `level-up/documentation/logging-and-troubleshooting.md`: for explaining where to find logs for the installation process, hyprland.conf, and waybar for easier debugging and troubleshooting.

### Changed:
- Logging configuration: Updated `level-up/install.sh` , `levelup/configs/hypr/hyprland.conf`, and `level-up/configs/waybar/waybar.conf` to ensure logs are correctly captured for key system components.


## 2025-10-28 21:00 - Move CHANGELOG.md to Root & Create Separate install.sh

### Added:
- Created `level-up/INSTALL.md` as a separate file the installation process.

### Changed:
- `level-up/documentation/CHANGELOG.md` moved to `level-up/CHANGELOG.md`  for better visibility and alignment with best practices.


## 2025-10-28 20:30 - Added logging, dry-run support, and security disclaimer to install.sh

### Added:
- Added logging of `level-up/install.sh` actions to `$HOME/.local/share/level-up/level-up-install.log` following best practices.
- Added Dry-run mode for `level-up/install.sh` using the --dry-run flag, allowing users to preview actions without making changes.
- Added Security Disclaimer and explicit user confirmation before installation requiring sudo to `level-up/install.sh`.

### Changed:
- Updated `level-up/install.sh` to support logging, dry-run mode, and security confirmation.


## 2025-10-27 23:00 - Renamed all files and directories to lowercase to follow programming best practices and replaced spaces with hyphens in file and folder names.

### Changed:
- `/Level-Up/` was renamed to `/level-up/`


## 2025-10-27 19:30 - Adjusted the formatting of documentation to use consistent formatting.

### Changed:
- `level-Up/fedora-kde-plasma-ssh-Setup.md`
- `level-up/github-private-repo-access-setup.md`
- `level-up/linux-boot-time-ptimizations.md`
- `level-up/vpn-private-internet-access-setup.md`

### Removed:
- Fedora Server Install documentation
  

## 2025-10-22 22:30 - Added a Project Screenshots folder with some example screenshots of the project

### Added:
- `level-up\project-screenshots`


## 2025-10-22 12:30 - Renamed named branches to use Semantic Versioning for the naming.

### Changed:
- Renamed main branch to `v1.0.0-alpha-fedora-server-deprecated`
- Renamed `fedora-kde-plasma-rebuild branch` to `v2.0.0-beta-fedora-kde`
- Changed the main branch from `v1.0.0-alpha-fedora-server-deprecated` to `v2.0.0-beta-fedora-kde`


## 2025-10-21 21:30 - Added the floating keybinding from main to this branch to enable floating on some windows. Added virtual machine manager to install.sh

### Added:
- Keybinding to `level-up/configs/hypr/hyprland.conf` to enable floating on windows
- Added virt-manager package to `level-up/install.sh`
- Added virt-manager section to `level-up/install.sh` to enable the correct service.

### Changed:
- `level-up/configs/hypr/hyprland.conf`


## 2025-10-21 21:00 - Fixed broken install.sh for Fedora KDE Plasma

### Changed:
- `level-up/install.sh`


## 2025-10-12 21:30 - Adjusted Waybar Widget Tray Background Color

### Changed:
- Changed the waybar tray backgrounbd color to purple to match the waybar in`level-up/config/waybar/style.css`.


## 2025-10-11 21:30 - Removed a bunch of stuff from install.sh not needed on Fedora KDE Plasma. 

### Added:
- The Pavucontrol package was added back in to `level-up/install.sh` to use with hyprland

### Changed:
- Removed a bunch of stuff from `level-up/install.sh` that does not work with Fedora KDE Plasma

### Removed:
- Removed cabextract package from `level-up/install.sh`. Cabextract is needed for ms fonts but the rebuild is using the KDE Plasma fonts


## 2025-10-05 21:30 - Removed a bunch of stuff from install.sh not needed on Fedora KDE Plasma

### Changed:
- `level-up/install.sh`


## 2025-09-29 22:30 - Added a keybinding to enable floating on some windows

### Changed:
- `level-up/install.sh`

### Removed:
- Pipewire configuration in `level-up/install.sh`. I believe it breaks installing this config ontop of Fedora KDE Plasma.


## 2025-09-28 14:30 - Added a Licenses folder and created Licensing information for this project. The licensing information in this project is best effort. If anything is missing or incorrect please message me and I will work to fix the errors.

### Added:
- `level-Up/licenses` folder
- `level-up/level-up-license.txt`

### Changed:
- `level-up/README.md`
  

## 2025-09-19 23:00 - Updated install.sh to create user wofi directory and copy over the wofi configurations

### Changed:
- `level-up/install.sh`
  

## 2025-09-19 22:30 - Updated Waybar and Power Menu.sh. Power menu now attached to waybar button.

### Changed:
- `level-up/configs/waybar/config`
- `level-up/configs/waybar/style.css`
- `level-up/configs/waybar/scripts/power_menu.sh`
  

## 2025-09-18 22:00 - Added Wofi folder and style.css

### Added:
- `level-up/configs/wofi`
- `level-up/configs/wofi/style.css`

### Changed:
- Added a keybinding for kate in `level-up/configs/hypr/hyprland.conf`
  

## 2025-09-17 23:00 - Main Branch - Modified README to fix technical inaccuracies and to add an explicit warning to only install this configuration on a fresh Fedora Server install. 

### Changed:
- Modified `level-up/README.md` to have a more clear and technically accurate reason for why you should avoid running this configuration in a virtual machine.
- Modified `level-up/README.md` to have an explicit warning do not install this on anything other than a fresh install of Fedora Server
  

## 2025-09-16 22:30 - Main Branch - Modified Level-Up/configs/waybar/conf removing bad icons.

### Changed:
- Modified `level-up/configs/waybar/config`. Removed two bad icons. Changed sound percentage to remain while the device is muted.


## 2025-09-16 22:00 - Main Branch - Added wayland-utils wl-clipboard to install.sh

### Changed:
- Modified `level-up/install.sh` to add wayland-utils wl-clipboard. This package is needed to save clip art when you select some of the screen top copy for screenshots.


## 2025-09-16 07:00 - Main Branch - Modified install.sh to fix a typo

### Changed:
- Modified `level-up/install.sh` to add a missing backslash after the kde packages.


## 2025-09-15 12:30 - Fixed inconsistent syntax in hyprland.conf

### Changed:
- `level-up/configs/hypr/hyprland.conf` fixed inconsistent variable declarations.
- Created a hyprlock.conf keybinding in `level-up/configs/hypr/hyprland.conf` 


## 2025-09-14 23:30 - Main Branch - Added Documentation folder to repo

### Added:
- `level-up/Documentation/` folder containing VPN setup, GitHub SSH access, and boot optimization guides
  

## 2025-09-14 23:00 - Test Branch - Merged hyprlock_test with hyprlock

### Added:
- Added installation packages to `level-up/install.sh` to install.sh fix Dolphin issues: kde-cli-tools kde-runtime


## 2025-09-14 21:00 - Test Branch - Worked on broken fonts install.sh.

### Changed:
- `level-up/install.sh` 
- `level-up/configs/hypr/hyprland.conf` added hyprlock keybinding


## 2025-09-14 15:00 - Test Branch - Enhanced install.sh with Pipewire audio setup and improved dolphin file associations

### Added:
- Added installation packages to `level-up/install.sh` pipewire, pipewire-pulse, pipewire-alsa, wireplumber.

### Changed:
- Improved messages and flow in `level-up/install.sh`.
- Added a check in `level-up/install.sh` to see if xdg-mime is available before setting file associations.
- Added copying of `level-up/configs/hypr/hyprlock.conf` to the config directory.
- Added file associations for basic file types to dolphin
- Updated `level-up/README.md` to give a more accurate description of the project.


## 2025-09-13 20:00 - Fixed install.sh hyprland.conf installation issue.

### Changed:
- Updated `level-up/install.sh` to correctly copy over `level-up/configs/hypr/hyprland.conf`. 
- Updated `level-up/README.md` to indicate testing was done with Fedora 42 Server.

### Removed:
- Removed some of LibreOffice files. The intention was to only install LibreOffice Writer.


## 2025-09-13 17:00 - Merged feature/installed-apps into main

### Changed:
- Refactored `level-up/install.sh` script with improved package installation and setup.
- `level-up/CHANGELOG.md`
- `level-up/configs/hypr/hyprland.conf`
- `level-up/configs/waybar/scripts/power_menu.sh`


### Removed:
- Deleted `feature/installed-apps` branch after successful merge.


## 2025-09-13 13:30 - Install Script Fixes and Improvements 

### Added:
- Added fallback check in `level-up/install.sh` to skip power_menu.sh setup if the script is missing.
- Added logic to `level-up/install.sh` for rebuilding font cache after installing Microsoft Fonts.

### Changed:
- Replaced RPM-based Microsoft Fonts install in `level-up/install.sh` with a reliable tar.gz-based method.
- Fixed .bashrc prompt customization in `level-up/install.sh` to prevent grep warnings and ensure correct escaping.
- Improved output messages in `level-up/install.sh` for clarity during installation.
- Ensured config directories and wallpaper paths in `level-up/install.sh` are handled more robustly.

### Removed:
- Removed broken msttcore-fonts-installer RPM installation method.


## 2025-09-13 12:00 - Added missing software to the installation

### Added:
- Installed Firefox, GNOME Calendar, Galculator, GIMP, Virt-Manager, NetworkManager Connection Editor, LibreOffice, and Microsoft Fonts in `level-up/install.sh`.

### Changed:
- Updated `level-up/install.sh` to group all package installations together for better readability.
- Improved `level-up/install.sh` completion messages for clarity.
- Added Firefox, GNOME Calendar, Galculator, GIMP, Virt-Manager, NetworkManager Connection Editor, LibreOffice, and Microsoft Fonts packages to the `level-up/install.sh`


## 2025-09-02 20:30 - Power Menu Integration 

### Added:
- Added `level-up/install.sh`  to include power menu setup.
- Added `level-up/configs/waybar/scripts/power_menu.sh` to ~/.config/hypr/waybar/scripts/
- Updated `level-up/install.sh`  to make `level-up/configs/waybar/scripts/power_menu.sh` executable.
- Created `level-up/CHANGELOG.md` to track changes
- Added Post Install Resources to the `level-up\documentation\README.md`
- Added Security and Compatibility Disclaimer to the `level-up\documentation\README.md`
- Added Acknowledgments to the `level-up\documentation\README.md`


## 2025-09-02 12:00 - Fedora 42 Hyprland Setup

### Added
- Updated `level-up/install.sh` to install Hyprland via the COPR repository.
- Updated `level-up/install.sh` to install additional packages: Alacritty, Fastfetch, Waybar, etc.
- Added a configuration section in `level-up/install.sh` for Alacritty, Fastfetch, Waybar, and Hyprland.
- Updated `.bashrc` to set up a custom bash prompt.
- Added default wallpaper and created required directories.



### Note: Initial development began around July 2025. Early changes from the first couple of months were not consistently documented, as the project was not yet being actively tracked.
