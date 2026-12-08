# Desktop (M3 design note)

What M3 adds on top of the M2 base desktop: a fuller Waybar, Fuzzel menus, notifications with low-battery alerts, a polkit agent, lock and idle, Thunar actions, and screen sharing. Everything is a native Fedora package, follows the theme, and is installed by the `desktop` and `packages` modules with the usual rules (re-run safe, user edits kept).

## Waybar

```text
[launcher][1 2 3][mode][scratchpad]      [ clock ]      [idle][audio][network][bluetooth][cpu][memory][brightness][battery][tray][power]
```

| Module | Shows | Click |
|---|---|---|
| `custom/launcher` | grid icon | Fuzzel (apps) |
| `sway/workspaces`, `sway/mode`, `sway/scratchpad` | as in M2 | |
| `clock` | day, date, time; calendar tooltip | GNOME Calendar |
| `idle_inhibitor` | eye icon: on = the screen never locks by itself | toggle |
| `pulseaudio` | volume, muted state | PulseAudio Volume Control (`pavucontrol`); right-click mutes; scroll changes the volume |
| `network` | Wi-Fi name and strength, or wired, or offline | `nmtui` in Alacritty |
| `bluetooth` | on/off, connected device. Hidden when the machine has no Bluetooth | Blueman |
| `cpu`, `memory` | percent used | btop |
| `backlight` | brightness. Hidden without a backlight (desktops, the VM) | scroll changes it |
| `battery` | charge and state; turns warning at 20 %, critical at 10 %. Hidden without a battery | |
| `tray` | app icons (Blueman, OBS, ...) | |
| `custom/power` | power icon | power menu |

Colors come from the theme only. New theme rules (in `waybar.css.tmpl`): the idle inhibitor when on, and the warning and critical states. The base `style.css` only adds padding and dims muted or offline modules with `opacity`.

Power profiles go in the bar with the settings app (M4), which brings `power-profiles-daemon`.

## Fuzzel menus

All themed through the Fuzzel config (`fuzzel --dmenu`). Small bash scripts in `bin/`, linked into `~/.local/bin`:

| Script | Key | What |
|---|---|---|
| Fuzzel itself | Super+S | apps (as in M2) |
| `level-up-power-menu` | Super+X, Waybar power icon | Lock, Log out, Suspend, Restart, Shut down. Restart and Shut down use `systemctl` (no password for the user at the machine) |
| `level-up-windows` | Super+Tab | every open window on every workspace; pick one to jump to it |
| `level-up-screen-chooser` | (the screen-share picker) | see Screen sharing |

## Notifications and low battery

- Mako as in M2. Critical notifications stay until dismissed. Super+N dismisses the newest, Super+Shift+N brings the last one back.
- `level-up-battery-watch`, started by Sway, checks every 60 seconds while the battery discharges: a notice at 20 %, a critical notice at 10 %, and "plug in now" at 5 %. Each one once per discharge; plugging in resets them. No battery, no notices. It reads `/sys/class/power_supply` only (no extra package) and stops when Sway stops. `LU_POWER_SUPPLY_ROOT` points it at a fake folder for tests.

## Polkit (password prompts for admin actions)

- `mate-polkit`, started by Sway. **Changed from the plan's `lxqt-policykit` (D-019):** mate-polkit is GTK 3, so its prompt follows the Level-Up GTK theme like Thunar; lxqt-policykit is Qt and would look different. It also needs 2 packages instead of 6. `polkit-gnome` is no longer in Fedora 45.
- Used by: Fedora Media Writer (writing a USB drive), Thunar (mounting some drives), Blueman, `pkexec`.

## Lock and idle

- `swayidle` with `~/.config/swayidle/config` (the settings app will edit the times in M4):
  - 5 minutes idle: lock (themed swaylock, as Super+L).
  - 10 minutes idle: screens off, back on at the first key or mouse move.
  - Before suspend (and on `loginctl lock-session`): lock.
- A full-screen window (a video, a presentation, a call) keeps the screen awake (`inhibit_idle fullscreen`). The Waybar eye does the same by hand.

## Thunar

- Custom actions (`~/.config/Thunar/uca.xml`): **Open Terminal Here** (Alacritty in that folder) and **Edit as Text** (Mousepad).
- Archives: `thunar-archive-plugin` + `file-roller` (right-click: Extract here, Compress).
- Thumbnails: `tumbler` (already there) + `ffmpegthumbnailer` for videos.
- Phones and cameras: `gvfs-mtp`.

## Screenshots

| Key | What |
|---|---|
| Print | the screen under the mouse, saved and copied |
| Super+Shift+S | an area you drag, saved and copied (M2 only copied it) |

`level-up-screenshot` saves to `~/Pictures/Screenshots/` (the user's Pictures folder from `xdg-user-dirs`) and shows a notification.

## Screen sharing (Zoom, Firefox, OBS)

```text
app (Firefox, OBS, Zoom) --D-Bus--> xdg-desktop-portal --> xdg-desktop-portal-wlr --> PipeWire stream
                                                                  |
                                                                  v
                                                  level-up-screen-chooser (Fuzzel: which screen?)
```

- Packages: `xdg-desktop-portal` (already there), `xdg-desktop-portal-wlr`, `xdg-desktop-portal-gtk` (file dialogs and the rest), PipeWire and WirePlumber (M2).
- Which portal does what: Fedora's `sway` package already ships `/usr/share/xdg-desktop-portal/sway-portals.conf` (wlr for ScreenCast and Screenshot, gtk for the rest). Level-Up uses it as is; `level-up-session` sets `XDG_CURRENT_DESKTOP=sway` so it is picked, and Sway already exports the session's environment to D-Bus and systemd (M2).
- `~/.config/xdg-desktop-portal-wlr/config`: `chooser_type=dmenu`, `chooser_cmd=~/.local/bin/level-up-screen-chooser`. xdpw sends the list of screens (and windows); the script shows each screen as "Screen 1 (left): Virtual-1, 1920x1080" in Fuzzel and prints the original line of the one picked. Esc cancels the share.
- The full-screen rule above also keeps the screen awake during a full-screen call.

## Tests

- `tests/installer/run.sh` (unit, in the VM): new scripts pass ShellCheck; the battery watcher against a fake battery (thresholds, once each, reset on charge); the screen chooser's labels and its answer with a fake `swaymsg`; the power menu's commands (dry run); the Waybar config is valid JSON and every module in a `modules-*` list has its settings; `uca.xml` is well-formed; the swayidle config locks with the theme; package names.
- `tests/desktop/vm-desktop.sh` (live, in the VM with two screens): logs in through tuigreet, then checks:
  - Waybar runs with the new modules; screenshots.
  - The power menu and window switcher open in Fuzzel.
  - A fake battery at 15 % gives a Mako notice; at 8 % a critical one.
  - swayidle runs; `loginctl lock-session` starts swaylock; typing the password unlocks.
  - The polkit agent runs, and Fedora Media Writer writing to a virtual USB stick shows its password prompt.
  - Firefox: a test page calls `getDisplayMedia()`, the chooser picks the **second** screen, and the page reads the shared picture: size and color match that screen, not the first.
  - OBS: a "Screen Capture (PipeWire)" source on the second screen records; a frame from the recording matches the second screen.
- The test VM's second virtual screen only lights up with no viewer attached when the kernel is told to (`video=Virtual-2:e`); the live test sets that in the VM. It changes nothing Level-Up ships.

## Not checkable in the VM (real hardware, reported as unverified)

Battery alerts on a real battery, brightness keys and the backlight module, Bluetooth devices, Wi-Fi, suspend and lid close, Zoom's desktop app.
