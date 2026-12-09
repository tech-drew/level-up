# Releasing (design note, milestone M6)

How a Level-Up version reaches `main`, the branch the one-line install uses.

1. **Branch:** `release/vX.Y.Z` from `develop`. Only docs, the CHANGELOG and fixes go on it.
2. **Docs:** README (status, screenshots: `tests/vm/readme-shots.sh` re-takes them in the VM, known limits), INSTALL.md, the CHANGELOG entry for the version (what changed since the last release, in plain words).
3. **Test in the VM** from `clean-install` (`tests/vm/vm.sh`; never on a real machine):
   - `tests/installer/vm-e2e.sh --github release/vX.Y.Z`: the real one-liner, fetching `setup.sh` and the code from GitHub, for two users.
   - `tests/desktop/vm-desktop.sh` for both users, and `tests/installer/run-in-vm.sh`.
4. **Pull request** `release/vX.Y.Z` → `main`, opened only with the owner's OK. The owner merges it, or tells Claude to merge it once the VM tests pass (v3.1.0, pull request #47).
5. **After the merge:** `tests/installer/vm-e2e.sh --github main` from `clean-install` (the one-liner everyone uses). Then the tag `vX.Y.Z` on `main`, and `main` merged back into `develop`, both with the owner's OK.

`main` is never pushed to directly. The Hyprland edition stays in the `archive/hyprland` branch and the `v2.3-hyprland-final` tag.
