# Open items (2026-12-08, after v3.1.0)

## Owner (real hardware)

- Tags `v3.0.0` (4dba39e) and `v3.1.0` (5f55b04) on `main`: only with the owner's OK.
- Zoom screen-share test: the notes workspace's `projects/level-up/zoom-test-checklist.md`.
- NVIDIA module on a real NVIDIA card (D-018; tested in the VM with a fake card only).
- Power modes (Level-Up Settings > Power): check that Power saver / Performance change something on a real laptop (the VM only has the placeholder driver).
- D-021: `power-profiles-daemon` requires `/usr/bin/python3` (its `powerprofilesctl` script; Fedora Server already has Python). The owner may veto it.
- M5 defaults (D-022): automatic updates on after install, backups off until turned on. The owner may want other defaults.

## Real hardware only (report as unverified)

Battery alerts, brightness keys, Bluetooth, Wi-Fi, suspend and lid, power profiles, real multi-monitor (kanshi profiles with real connector names, a dock that renames them), HiDPI, NVIDIA/nouveau, Zoom's desktop app.

## Known gaps and bugs

- Theme folders: the Level-Up icon theme's folders stay purple in every theme (see the four-theme screenshot). A per-theme icon color is not started.
- Qt apps (Media Writer) are not themed. A possible fix is `QT_QPA_PLATFORMTHEME` with a Fedora package; not started.
- `tests/installer/run.sh` user-name scan (`t_portable`): it greps with full file paths, so outside the VM, in a folder under `/home/<user>/`, it matches the user name in the path and fails. Fix: grep with paths relative to the repo. It passes in the VM.
- The repo CHANGELOG has no entry for the M0 test VM. Add one only if the owner wants it.
- `blueman` (Bluetooth Manager, in the app launcher) is a Python app. Since v3.1.0 the bar has no Bluetooth button and `blueman-applet` is not started; ask the owner whether the app itself should stay.
- Level-Up Settings matches screens by connector name only (not make, model, serial).

## Don't

- Don't close or comment on the open GitHub issues (#8, #12, #16, #20, #29, #39, #42, #44) without the owner's OK.
