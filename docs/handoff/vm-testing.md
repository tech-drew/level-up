# VM testing

VM `level-up-test` (libvirt session, Fedora Server 45). Never test on the developer's laptop.

## Snapshots (VM is shut off)

| Snapshot | State |
|---|---|
| `clean-install` | Fresh Fedora Server 45, user `lvtest` |
| `m1-apps` | + M1 packages |
| `m2-desktop` | + real M2 one-liner for `lvtest` and `qa-second` |
| `m3-desktop` | + M3 for both users, second-screen kernel arg, ShellCheck, Firefox/OBS test profiles. |
| `m4-settings` | + M4 (`feature/settings-app` from the e2e bundle) for both users, after the full test run. |
| `m5-maintenance` | + M5 (`feature/maintenance` from the e2e bundle) for both users, after the full test run; automatic updates on, backups off, ShellCheck installed. |
| `m6-release-candidate` | + the real one-liner from `release/v3.0.0` (4817837's parent 2e9b0b0) for both users, after the full test run. |
| `m6-release` | clean-install + the real one-liner from `main` after the v3.0.0 merge (4dba39e), both users, login checked. |
| `v3.1.0-release` | clean-install + the real one-liner from `main` after the v3.1.0 merge (5f55b04), both users, login checked. **Latest** (v3.2.0 tests revert to it for the upgrade check) |

`vm.sh revert` loses anything installed after the snapshot.

## Commands

```bash
tests/vm/vm.sh revert <snap> | start | stop | ssh 'cmd' | snap <name> | snaps | view
tests/installer/vm-e2e.sh                 # full install of the current branch (bundle) from clean-install, both users, login
tests/installer/vm-e2e.sh --github develop  # the real one-liner
tests/installer/run-in-vm.sh              # unit tests (needs ShellCheck in the VM)
tests/desktop/vm-desktop.sh [--user U] [--only CHECK] --out DIR   # live desktop test, two screens
tests/vm/session.sh login|run|shot|vmshot|logout|password|unlock|keys|type ...
tests/vm/readme-shots.sh [--user U]       # re-take the README screenshots (project-screenshots/sway-*)
```

Long tests (e2e about 10 minutes, desktop about 5): run them in the background, write output to the evidence folder, and grep the result lines (`grep -E '^(ok|FAIL)|passed'`) instead of reading the whole log.

## Users and screens

- `lvtest` (SSH key, passwordless sudo) and `qa-second` (made by `vm-e2e.sh`, same key and sudo). Passwords are random and never printed; `session.sh login` sets one each time and logs other users out first.
- Two screens need the kernel arg `video=Virtual-2:1280x800@60e` (`vm-desktop.sh` adds it and reboots). `Virtual-2` is left (1024x768), `Virtual-1` right (1280x800).

## Automation tricks

- Keys: `virsh send-key --codeset linux`, one key per call. Clicks: `swaymsg seat seat0 cursor set X Y` then `cursor press/release button1`.
- Screenshots: `grim` inside the session; `virsh screenshot` for the login and lock screens.
- The remote login shell is zsh: `$var` is not word-split (`read -r a b <<< "$v"`), and unmatched globs are errors.
- `pkill -f` must use a bracket pattern (`[f]irefox`) or it kills the SSH shell running it.
- `wl-copy` keeps stdout open: start such commands with `swaymsg exec`.
- A check that runs as one user cannot read another user's `/run/user/<uid>`: use `sudo`.
- tuigreet pre-fills the last user; Esc resets it.
- swayidle's 5-minute lock can fire during a long test; `vm-desktop.sh` stops it after the lock check and restarts it at the end.
- Mouse drags: Sway sends no motion to apps for `seat cursor` moves while a button is held. `vm-desktop.sh`'s `mouse_drag` presses and moves the VM's PS/2 mouse through QEMU's monitor (`virsh qemu-monitor-command --hmp 'mouse_set N' / 'mouse_button 1' / 'mouse_move dx dy'`) with flat pointer acceleration.
- Widget positions in Level-Up Settings: start it with `LEVEL_UP_SETTINGS_DEBUG=<file>`; it writes each marked widget's bounds inside the window (add Sway's window `rect`).
- A key chord: `virsh send-key --codeset linux KEY_LEFTMETA KEY_Y` (one call presses both).
- `vm-desktop.sh --only settings` saves its own screen layout through the app (a reload would undo hand-set screens) and stops swayidle while it runs.
- `vm-desktop.sh --only maintenance` resets the backup state first and at the end (no backup, timer off, updates on), so it runs the same for each user. It makes the backup timer fire with a runtime drop-in in `/run/systemd/system/level-up-backup.timer.d/`.
- Polkit `auth_admin_keep` is per calling process: the settings window asks once for several changes; each `level-up-settings` command asks again.
