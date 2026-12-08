# Open items (2026-12-08)

## Owner (real hardware)

- Zoom screen-share test: the notes workspace's `projects/level-up/zoom-test-checklist.md`.
- NVIDIA module on a real NVIDIA card (D-018; tested in the VM with a fake card only).

## Real hardware only (report as unverified)

Battery alerts, brightness keys and module, Bluetooth, Wi-Fi, suspend and lid, power profiles, real multi-monitor, HiDPI, NVIDIA/nouveau, Zoom's desktop app.

## Known gaps and bugs

- Qt apps (Media Writer) are not themed. A possible fix is `QT_QPA_PLATFORMTHEME` with a Fedora package; not started.
- `tests/installer/run.sh` user-name scan (`t_portable`): it greps with full file paths, so outside the VM, in a folder under `/home/<user>/`, it matches the user name in the path and fails. Fix: grep with paths relative to the repo. It passes in the VM.
- The repo CHANGELOG has no entry for the M0 test VM. Add one only if the owner wants it.

## Don't

- Don't close or comment on the open GitHub issues (#8, #12, #16, #20, #29, #39, #42, #44) without the owner's OK.
