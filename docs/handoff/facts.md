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
