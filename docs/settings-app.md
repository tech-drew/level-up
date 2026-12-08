# Level-Up Settings (design, milestones M4 and M5)

A small settings app for the Level-Up desktop: **Displays**, **Appearance** (theme, wallpaper, lock screen), **Keyboard shortcuts**, **Power** (power profiles, lock and screen-off times) and **Maintenance** (automatic updates and backups, M5: [maintenance.md](maintenance.md)). GTK 4 + libadwaita in GJS (D-004), so it follows the Level-Up theme through `gtk.css` with no adapter.

Open it with **Super+I**, from the app launcher (Super+S, "Level-Up Settings"), or `level-up-settings` in a terminal.

## What it changes, and where

The app writes only into its own folder, `~/.config/level-up/settings/`. It never edits a file the installer owns or a file you wrote. Two pages hand their work to a command instead: Appearance runs `level-up-theme` (its files are in `~/.config/level-up/theme/` and `backgrounds/`, [theme-manager.md](theme-manager.md)), and the Maintenance page's switches change system settings through `level-up-maintenance` and a password prompt ([maintenance.md](maintenance.md)).

| File | Read by | Holds |
|---|---|---|
| `settings.json` | the app | your choices (the files below are made from it) |
| `kanshi.conf` | kanshi, through `~/.config/kanshi/config` | one display profile per set of connected screens |
| `sway-workspaces.conf` | Sway (`include`) | workspace N on screen X |
| `sway-keys.conf` | Sway (`include`) | your changed keys (`unbindsym` the old key, `bindsym` the new one) |
| `swayidle.conf` | swayidle (`swayidle -w -C ...`) | lock and screen-off times, lock before sleep |

Each generated file starts with a line saying it is written by the app and that edits there are replaced. Your own changes still go where they always did: `~/.config/sway/config.d/` for Sway (read after the app's files, so yours win) and `~/.config/kanshi/config` below the `include` line for kanshi.

What the installer adds for the app:

- Sway config: `include ../level-up/settings/sway-*.conf` after `keybindings.conf` and before Fedora's and your `config.d`; `exec_always kanshictl reload || kanshi`; `exec swayidle -w -C ~/.config/level-up/settings/swayidle.conf`; `bindsym $mod+i exec level-up-settings`; the app's window floats.
- `~/.config/kanshi/config` (installed like the other configs, D-014): `include ~/.config/level-up/settings/kanshi.conf`.
- `swayidle.conf` with the defaults (lock 5 min, screens off 10 min), only when it is missing. `~/.config/swayidle/config` is no longer installed or read.
- `level-up-settings` and `level-up-mirror` in `~/.local/bin`, and `org.levelup.Settings.desktop` in `~/.local/share/applications`.

## Displays

- The page shows the screens as boxes you drag (like Windows): drop one near another and it snaps edge to edge, with no gaps or overlaps. Under the boxes, for the selected screen: on/off, resolution, scale, rotation, and the workspaces it holds.
- With two or more screens, a "Screens" choice: **Extend** or **Duplicate A on B**.
- **Apply** sets the layout at once with `swaymsg output ...`, then asks "Keep these display settings?" for 15 seconds; no answer puts the old layout back (a wrong rotation or resolution can't leave you stuck).
- **Keep** saves a kanshi profile for this set of screens. kanshi applies it at login, when a screen is plugged in or out, and after every Sway reload (`swaymsg reload` resets live output changes, so the Sway config runs `kanshictl reload` each time; checked in the VM).
- Screens are matched by connector name (`eDP-1`, `HDMI-A-1`). The VM's two screens have the same make and model and no serial, so names are the only match that works there.
- Rotation is clockwise, as Sway reports it. kanshi counts the other way (kanshi `90` shows as Sway `270`; checked in the VM), so the app writes 90 as `270` and 270 as `90`.
- **Duplicate** uses `wl-mirror`: a full-screen window on B that shows A. `level-up-mirror start A B | stop` starts or stops it (one copy only); each kanshi profile runs it with `exec`, so the choice survives reloads and replugging.
- **Workspace per screen** writes `workspace N output X` lines and moves workspaces that already exist to their screen.

## Appearance

- **Theme**: a card per theme (the shipped ones and your own in `~/.config/level-up/themes/`), drawn in its colors: the bar, a focused window with text, an unfocused one. Click a card and the whole desktop changes at once (`level-up-theme apply`); the current one has a check mark. Level-Up comes first, then the dark themes, then the light ones.
- **Wallpaper**: a preview and what it is (the theme's, or your image). **Choose Image…** opens a file picker (PNG or JPEG, starting in Pictures); **Use the theme's** goes back. Your image stays when you change the theme.
- **Lock screen**: the same, with **Same as wallpaper** to go back.
- The images are copied into `~/.config/level-up/backgrounds/`, so moving or deleting the original does not break them. The file manager's right-click **Set as Wallpaper** and **Set as Lock Screen** do the same.

## Keyboard shortcuts

- Lists the keyboard bindings of `~/.config/sway/keybindings.conf` (normal mode, not mouse buttons), grouped by its `###` headings, with plain names ("Terminal", "Close window"); unknown commands are shown as they are.
- Click a row, press the new keys. While it listens, the app asks Sway not to act on shortcuts (GTK's keyboard-shortcuts inhibitor, which Sway allows by default), so Super+T reaches the app instead of opening a terminal.
- A key that another binding uses is refused, with an offer to **swap** the two keys. Keys bound in your own Sway files are refused (a second `bindsym` for the same key is a Sway config error; checked in the VM).
- **Reset** puts one key, or all of them, back to Level-Up's default.
- Saving writes `sway-keys.conf` and runs `swaymsg reload`. A changed key whose original no longer exists (Level-Up changed its default) is dropped from the file, because `unbindsym` of a missing key is also a config error; the installer runs `level-up-settings keys refresh` after it updates `keybindings.conf`.

## Power

- **Power mode**: Power saver / Balanced / Performance, from `power-profiles-daemon` over D-Bus (`org.freedesktop.UPower.PowerProfiles`). Only the modes the computer offers can be chosen. Without a platform driver (the VM, some desktops) the daemon offers Power saver and Balanced only, and the page says so. Real effect needs real hardware: reported as unverified until the owner checks it.
- **Lock and screen**: lock after (1 to 30 minutes, or never) and screens off after (2 minutes to 1 hour, or never). Saving rewrites `swayidle.conf` and restarts swayidle in the session.

## Maintenance (M5)

- **Install updates automatically**: turns `dnf5-automatic.timer` on or off; shows the last and next check.
- **Back up every day**, **Backup folder** (Change…), **Last backup** (Back up now): restic backups of `/home` and `/etc`. A warning row shows when the backup is on the same disk as `/home`.
- The page reads `level-up-maintenance status` (no password). Each change runs `pkexec level-up-maintenance ...`; polkit asks for the password once per five minutes. Closing the password window leaves everything as it was ("Cancelled").
- Details, the files and restoring: [maintenance.md](maintenance.md).

## Command line (tests and scripts)

The same code, without the window:

```bash
level-up-settings displays                       # screens, positions, rotation, mirror
level-up-settings displays set NAME [x=N] [y=N] [rotate=0|90|180|270] [scale=S] [mode=WxH@Hz] [enable=0|1]
level-up-settings displays duplicate SRC DST     # or: displays extend
level-up-settings workspace N NAME               # or NAME "none"
level-up-settings keys | keys set OLD NEW | keys reset [OLD] | keys refresh
level-up-settings idle LOCK_SECONDS OFF_SECONDS  # 0 = never
level-up-settings power [power-saver|balanced|performance]
level-up-settings updates [on|off]                # automatic updates (password prompt to change)
level-up-settings backup [on|off|now|folder DIR]  # backups (password prompt to change)
level-up-settings --page displays|keys|power|maintenance  # open the window on a page
```

`displays set` saves the profile at once (no keep-or-revert question).

## Packages (all from Fedora 45, checked with `dnf info` in the VM)

`gjs` 1.90.2, `gtk4` 4.24.2, `libadwaita` 1.10.0, `kanshi` 1.9.0, `wl-mirror` 0.18.5, `power-profiles-daemon` 0.30 (enabled by Fedora's preset). kanshi brings `aml`, `libscfg` and `vali`.

`power-profiles-daemon` is a C daemon, but its package also has `powerprofilesctl`, a Python script, and so requires `/usr/bin/python3`. Python 3 is already part of every Fedora Server install (firewalld, cockpit), so this adds no packages; the app talks to the daemon over D-Bus and never runs `powerprofilesctl` (D-021). `tuned-ppd`, the other provider of the same D-Bus API, is Python itself.

## Code layout

```
bin/level-up-settings     bash: runs gjs -m on settings-app/main.js
bin/level-up-mirror       bash: wl-mirror start/stop for Duplicate
settings-app/main.js      command line or window
settings-app/lib/         no GTK: sway.js (swaymsg), store.js (settings folder),
                          displays.js, appearance.js, keys.js, idle.js, power.js, maintenance.js
settings-app/ui/          window.js, displays.js, appearance.js, keys.js, power.js, maintenance.js
tests/settings-app/unit.js  gjs unit tests of lib/ (run by tests/installer/run.sh)
```

## Tests

- Unit (`tests/installer/run.sh`, needs gjs, so in the VM): the theme list and what is in use (Appearance), snapping and layout, kanshi and Sway text, rotation mapping, key parsing and clashes, swayidle text (the defaults equal the seed file), the Maintenance page's text (times, results, pkexec's "cancelled").
- Live, two screens (`tests/desktop/vm-desktop.sh`): Appearance (`--only appearance`): a theme card clicked in the window changes the bar, a wallpaper and a lock-screen image set from the command line and from Thunar's action; arrange (drag in the window and from the command line), rotate, duplicate and extend, workspace per screen, a changed key that opens a terminal while the old one no longer does, idle times, power mode switch (placeholder driver); Maintenance (`--only maintenance`): both switches through the password prompt, Back up now, a restore, the timer firing.

## Not in M4 or M5

Brightness, input devices (mouse, touchpad, keyboard layout), night light, matching screens by make, model and serial, more than one Duplicate pair. Restoring backups from the window (use the command line).
