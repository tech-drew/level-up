# Desktop tests

A live test of the Level-Up desktop in the test VM, never on your own machine (see `tests/vm/README.md`). The VM must have Level-Up installed (run `tests/installer/vm-e2e.sh` first, or revert to a snapshot that has it).

```bash
tests/desktop/vm-desktop.sh                       # all checks, as the VM user
tests/desktop/vm-desktop.sh --only firefox,obs    # some checks
tests/desktop/vm-desktop.sh --user qa-second --out /tmp/desk
```

| File | What it is |
|---|---|
| `vm-desktop.sh` | Logs the user in at the login screen, sets up two screens (left 1024x768 green, right 1280x800), and checks: session services and `graphical-session.target`, the power menu and window switcher, battery alerts with a fake battery, lock and unlock, Print, screen sharing from Firefox and from OBS (the chosen screen's size and picture), Fedora Media Writer's polkit password prompt and write to a virtual USB stick, and Level-Up Settings (drag-to-arrange in the window with Apply, Keep and the 15-second way back; rotate; Duplicate and Extend; a workspace per screen; a new key pressed in the window; idle times; power mode). Screenshots and logs go to `--out` (default `~/.local/state/level-up-test-vm/desktop`). |
| `share-test.html` | The page Firefox opens: a click asks to share a screen, then the page writes the shared picture's size and middle color in its title |
| `obs/` | An OBS profile and scene with one "Screen Capture (PipeWire)" source |

Notes:

- The VM's second virtual screen only lights up with no viewer attached when the kernel is told to (`video=Virtual-2:...e`). The test adds that setting and restarts the VM once if it is missing. Level-Up itself does not need it.
- Firefox's own "Allow ... to see your screen?" question is turned off in the test's Firefox profile; people see it before the picker.
- The test gives the user new random passwords to type (lock screen, polkit). They are never printed or saved.
- Clicks go through Sway (`swaymsg seat seat0 cursor ...`) at fixed places in Media Writer's window, and keys through `virsh send-key`. If Media Writer's layout changes, update the offsets in `click_mw` calls.
