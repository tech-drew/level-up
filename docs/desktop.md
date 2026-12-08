# Desktop

What the Level-Up desktop has on top of Sway itself: the bar, menus, notifications and low-battery alerts, password prompts, lock and idle, Thunar actions, screenshots and screen sharing. Everything is a Fedora package or a small bash script in `bin/`, follows the theme, and is installed by the `packages`, `desktop` and `apps` modules ([installer.md](installer.md)). Keys: [keybindings.md](keybindings.md).

## Waybar

```text
[apps][1 2 3][mode][scratchpad]      [ clock ]      [eye][volume][network][Bluetooth][CPU][memory][brightness][battery][tray][power]
```

| Module | Shows | Click |
|---|---|---|
| Apps (grid icon) | | Fuzzel (apps) |
| Workspaces, mode, scratchpad | as before | |
| Clock | day, date, time; calendar tooltip | GNOME Calendar |
| Eye (idle inhibitor) | open eye: the screen never locks by itself | toggle |
| Volume | volume, or "muted" | Volume Control (`pavucontrol`); right-click mutes; scroll changes the volume |
| Network | Wi-Fi name, "wired", or "offline" | `nmtui` in Alacritty (connect to Wi-Fi, edit connections) |
| Bluetooth | on, off or the connected device. Hidden when the computer has no Bluetooth | Blueman |
| CPU, memory | percent used | btop |
| Brightness | screen brightness. Hidden without a backlight (desktops, the test VM) | scroll changes it |
| Battery | charge; warning color at 20 %, critical at 10 %. Hidden without a battery | |
| Tray | app icons (OBS, Blueman, ...) | |
| Power | | power menu |

- Colors come from the theme only (`waybar.css`): the bar, the open eye, and the warning and critical states. The base `style.css` adds padding and dims muted or offline modules.
- Brightness is a small custom module (`brightnessctl`) because Waybar's own one shows "0 %" on computers without a backlight. The brightness keys refresh it at once.
- Power modes (Power saver, Balanced, Performance) are in Level-Up Settings, Super+I > Power ([settings-app.md](settings-app.md)).

## Fuzzel menus

| Command | Key | What |
|---|---|---|
| Fuzzel | Super+S, Waybar's grid | apps |
| `level-up-power-menu` | Super+X, Waybar's power icon | Lock, Log out, Suspend, Restart, Shut down |
| `level-up-windows` | Super+Tab | every open window on every workspace (and the scratchpad); pick one to go to it |
| `level-up-screen-chooser` | (asked by apps) | which screen to share; see below |

## Notifications and low battery

- Mako shows notifications at the top right. Critical ones stay until you close them. Super+N closes the newest, Super+Shift+N brings the last one back.
- `level-up-battery-watch` (started by Sway) checks the battery every minute while it discharges: "Battery low" at 20 %, "Battery very low" at 10 % and "Battery almost empty" at 5 % (both critical). Each one shows once per discharge and replaces the one before; plugging in closes it. Batteries of mice and keyboards are left out. No battery, no alerts.

## Password prompts (polkit)

`mate-polkit` asks for your password when an app needs admin rights: Fedora Media Writer writing a USB stick, Thunar mounting some drives, Blueman, `pkexec`. It is GTK 3, so it follows the theme (D-019; Fedora 45 no longer has `polkit-gnome`, and `lxqt-policykit` is Qt).

## Lock and idle

`swayidle` reads `~/.config/level-up/settings/swayidle.conf`, which Level-Up Settings writes (Super+I > Power, "Lock and screen"). The defaults:

| When | What |
|---|---|
| 5 minutes idle | lock (swaylock, themed, as Super+L) |
| 10 minutes idle | screens off; on again at the first key or mouse move |
| before the computer sleeps (lid, Suspend) and on `loginctl lock-session` | lock |

A full-screen window (a video, slides, a call) keeps the screen awake, and so does the eye in Waybar. Change the times in the settings app: it rewrites the file and restarts swayidle at once.

## Thunar

- Right-click: **Open Terminal Here** (Alacritty in that folder) and **Edit as Text** (Mousepad). Change or add actions in Thunar: Edit > Configure custom actions (they are in `~/.config/Thunar/uca.xml`).
- Archives: right-click **Extract Here** or **Create Archive** (`thunar-archive-plugin` with File Roller).
- Thumbnails for pictures and videos (`tumbler`, `ffmpegthumbnailer`); phones and cameras (`gvfs-mtp`).

## Screenshots

| Key | What |
|---|---|
| Print | the screen that has focus |
| Super+Shift+S | an area you drag (Esc cancels) |

`level-up-screenshot` saves `Screenshot_<date>_<time>.png` in `Screenshots` in your Pictures folder, copies it to the clipboard and shows a notification.

## Screen sharing

How to share a screen in Zoom, a web call or OBS: [screen-sharing.md](screen-sharing.md). How it works:

```text
app (Firefox, OBS, Zoom) --D-Bus--> xdg-desktop-portal --> xdg-desktop-portal-wlr --> PipeWire video
                                                                   |
                                                                   v
                                                   level-up-screen-chooser (Fuzzel)
```

- Packages: `xdg-desktop-portal`, `xdg-desktop-portal-wlr` (screens), `xdg-desktop-portal-gtk` (file dialogs and the rest), PipeWire and WirePlumber.
- Which portal does what: Fedora's `sway` package ships `/usr/share/xdg-desktop-portal/sway-portals.conf` (wlr for screen sharing and screenshots, gtk for the rest). Level-Up uses it as it is; `level-up-session` sets `XDG_CURRENT_DESKTOP=sway` so it is the one read.
- The portals only start inside systemd's `graphical-session.target`. Sway shares its environment with systemd and D-Bus, then starts `~/.config/systemd/user/level-up-session.target`, which holds that target up; `level-up-session` stops both when Sway ends (D-020). Fedora's `sway-systemd` package does the same, but adds four Python packages and a background service.
- `~/.config/xdg-desktop-portal-wlr/config` makes the portal ask `level-up-screen-chooser`. It lists the screens first, numbered from left to right with their place, size and make ("Screen 1 (left): eDP-1, 1920x1200"), then single windows. Esc cancels the share. Sharing is limited to 30 frames a second, which is what video calls use.

## Tested

In the test VM with two screens (`tests/desktop/vm-desktop.sh`, see [tests/desktop/README.md](../tests/desktop/README.md)): the session services run, both menus open, a fake battery gives both alerts, the screen locks and unlocks, Print saves and copies, Firefox and OBS each capture the chosen screen of two (right size and picture), and Fedora Media Writer asks for the password through polkit and then writes a virtual USB stick. Unit tests for the scripts and configs are in `tests/installer/run.sh`.

Not checked in the VM (needs real hardware): a real battery, brightness keys and the brightness module, Bluetooth devices, Wi-Fi, suspend and the lid, and Zoom's desktop app.
