# Facts learned in the VM (Fedora 45)

One fact per line; grep by package or tool. Full version list: the notes workspace's `INVENTORY.md`.

## Versions

- sway 1.12, wlroots 0.20.2, waybar 0.16.0, fuzzel 1.15.0, mako 1.11.0, swaylock 1.8.6, swayidle 1.9.1, alacritty 0.17.0, Thunar 4.20.10, firefox 161.0.
- greetd 0.10.3, tuigreet 0.9.1, mate-polkit 1.28.1, xdg-desktop-portal 1.22.1, xdg-desktop-portal-wlr 0.9.0, pipewire 1.6.12, wireplumber 0.5.19, obs-studio 32.2.2, mediawriter 5.3.2, ShellCheck 0.11.0.

## Login and session

- greetd needs `greetd-selinux` for sessions to get `unconfined_t`.
- tuigreet `--remember` keeps the last user in `/var/cache/tuigreet` (owned by `greetd`); the installer makes that folder.
- `level-up-session` sets `XDG_CURRENT_DESKTOP=sway`, starts Sway (log `~/.local/state/level-up/sway.log`), and stops `level-up-session.target` and `graphical-session.target` when Sway ends.
- `level-up-theme apply` needs a session bus to reload running apps; the installer uses the user's bus if Sway runs, else `dbus-run-session`.

## Desktop (M3)

- xdg-desktop-portal 1.22 starts only inside `graphical-session.target` ("Dependency failed" otherwise). Fedora's `sway-systemd` 0.4.1 would provide it but pulls Python (D-020).
- Fedora's `sway` ships `/usr/share/xdg-desktop-portal/sway-portals.conf` (wlr for ScreenCast/Screenshot, gtk for the rest).
- xdpw 0.9 picker lines: `Monitor: <name> <make model> (<name>)`, `Window: <title> (<id>)`.
- Fedora 45 has no `polkit-gnome`; `lxqt-policykit` is Qt; `mate-polkit` agent is `/usr/libexec/polkit-mate-authentication-agent-1`.
- Waybar 0.16's backlight module shows "0%" without a backlight; Level-Up uses a custom module with `exec-if`.
- swayidle reads `~/.config/swayidle/config` by default.
- Qt apps (Media Writer) are not themed; they stay light.
- App ids: Firefox `org.mozilla.firefox`, Media Writer `org.fedoraproject.MediaWriter`, portal file dialog `xdg-desktop-portal-gtk`, polkit window `polkit-mate-authentication-agent-1`.

## Packages and updates

- The VM snapshots are behind Fedora's updates (install kernel 7.2.11; updates 7.3.8). A partial update can break dracut (libzstd 1.6.0 without the `zstd` tool). If a feature pulls in a kernel or core libraries, update the whole system first and check `sudo grubby --default-kernel`.
- RPM Fusion's NVIDIA repo is defined in Fedora's `fedora-workstation-repositories` (off by default).

## Settings app (M4)

- gjs 1.90.2, gtk4 4.24.2, libadwaita 1.10.0, kanshi 1.9.0, wl-mirror 0.18.5, power-profiles-daemon 0.30 (Fedora preset enables it).
- `swaymsg reload` resets screen changes made live (swaymsg or kanshi); `kanshictl reload` puts kanshi's back. The Sway config runs `exec_always kanshictl reload || kanshi`.
- kanshi counts rotation the other way: kanshi `transform 90` shows as Sway `270`.
- kanshi `include` expands `~`; a missing include file stops kanshi; a comment-only file is fine ("no profile matched").
- A second `bindsym` for the same key, and `unbindsym` of a key that isn't bound, are Sway config errors (swaynag bar).
- The VM's two screens have the same make and model and serial "Unknown": match them by connector name.
- Without a viewer, the VM's Virtual-2 prefers 5120x2160 at scale 2; a Sway reload brings that back unless a kanshi profile sets the mode.
- GTK 4's keyboard-shortcuts inhibitor works in Sway 1.12: the app gets Super+keys while it listens.
- power-profiles-daemon in the VM: placeholder driver, power-saver and balanced only. Switching is allowed only from the active local session (polkit): from SSH it is refused, so tests run it with `swaymsg exec`.
- `power-profiles-daemon` requires `/usr/bin/python3` (its `powerprofilesctl`); `blueman` is Python; Fedora Server's base install has Python 3 (firewalld, cockpit).

## Maintenance (M5)

- dnf5-plugin-automatic 5.4.9 (updates repo; pulls dnf5 5.4.9; `python3-libdnf5` is already in the base install, so no new Python). restic 0.19.1 (fedora repo, Go). pkexec 127 comes with `polkit`.
- dnf5-automatic reads `/usr/share/dnf5/dnf5-plugins/automatic.conf`, then `/etc/dnf/automatic.conf`, then drop-ins in `/etc/dnf/automatic.conf.d/` (alphabetical). Its timer is `dnf5-automatic.timer` (06:00 + up to 60 min, `Persistent=true`), off by default. Fedora's default: download only, `reboot = never`.
- `dnf5 automatic --no-downloadupdates --no-installupdates` is a check-only run (the live test uses it).
- `systemctl show --timestamp=unix -P NextElapseUSecRealtime <timer>` prints `@<seconds>`; an empty value means never.
- pkexec exits 126 when the password window is closed and 127 when polkit refuses. Its polkit subject is the calling process, so `auth_admin_keep` covers later calls from the same window.
- restic `backup --json` ends with a `message_type: "summary"` line; exit 3 means a snapshot was made but some files could not be read. Restore keeps owners and modes.
- The VM's `/home` and `/var/lib` are on the same disk (LVM root): the Maintenance page shows its same-disk warning there.

## Appearance and screenshots (v3.1.0)

- GTK4 `Gtk.FileDialog` without a sandbox opens GTK's own file chooser inside the app (same app_id), not the portal; only a sandbox or `GDK_DEBUG=portals` uses xdg-desktop-portal-gtk.
- `swaymsg seat seat0 cursor press button5` scrolls a GTK page only about 12 pixels; a wheel click from the VM's PS/2 mouse (`mouse_set`, `mouse_move 0 0 -1` over QEMU's monitor) scrolls about 74 (`mouse_wheel` in `vm-desktop.sh`).
- swaymsg reads `--custom` as its own option: pass the command as one argument (`swaymsg "output X mode --custom 2560x1600@60Hz"`). virtio-gpu takes 2560x1600.
- `level-up-theme apply` reloads Sway, which drops output changes made with swaymsg: set them again afterwards.
- With passt (the VM's user networking) the guest gets the host's LAN address; btop's network box shows it, so keep it out of public screenshots.
- btop's fastest `update_ms` is 100; `XDG_CONFIG_HOME=<dir> btop` runs it with another config.
- Waybar 0.16 icons: the installer test refuses raw Private Use Area characters in `configs/`; write them as `\uXXXX` in `config.jsonc`.
- GitHub shows lossless WebP in a README; the four-theme collage is a quarter of the PNG's size.

## Icons (v3.2.0)

- Papirus 20250501 in Fedora 45: `papirus-icon-theme` (Papirus, 217 MB), `-dark` (Papirus-Dark), `-light` (Papirus-Light); repo `fedora`; only requires `/bin/sh`. Papirus-Dark's index.theme inherits `breeze-dark,hicolor`, so Level-Up's icon theme inherits `Papirus-Dark,Papirus,hicolor`.
- Papirus's places folders hold about 26,000 entries; `folder.svg` -> `folder-blue.svg`, and some go through a second link (`folder-videos.svg` -> `folder-video.svg` -> `folder-blue-video.svg`). 25 colors: `folder-<color>*.svg`, `user-<color>-*.svg`.
- About 1,440 links make a full folder recolor (all sizes). `ln` once per link is most of the step's second; a `readlink` per icon took over 15 s.
- A bash `[[ =~ ]]` pattern with quoted parts matches those parts literally (`'Level-Up-[AB]'` never matched): put the pattern in a variable.
