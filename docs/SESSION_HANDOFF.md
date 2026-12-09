# Session Handoff - Level-Up (Sway Edition)

**Saved:** 2026-12-08, v3.2.0 pull request open (Papirus icons with folders in each theme's color). **Next:** the owner merges it; then `vm-e2e.sh --github main` from `clean-install`, `main` merged back into `develop`, VM snapshot. No tags: the owner said they are not needed.
**Resume with:** "Read `docs/SESSION_HANDOFF.md` and resume."

## How to use this handoff (keep context small)

- Read **only this file** at the start. It is short on purpose.
- The details are in `docs/handoff/`. Open one only when the task needs it, and **grep it by keyword first** (`grep -n -i 'kanshi' docs/handoff/*.md`). Read a whole file only when most of it matters.
- The same goes for everything else: `grep -n` a doc, script or log for the part you need, then read that range (`sed -n 'A,Bp'`, or Read with offset and limit). Don't read a whole design doc, test script or log to find one fact.
- Don't open the original brief PDF (`projects/level-up/level-up-v2.pdf` in the notes workspace). `PLAN.md` holds everything from it that is still needed.
- Look at screenshots only to check a result a test could not check itself.

| File | What | Grep for |
|---|---|---|
| `docs/handoff/git-state.md` | Branches, worktrees, backups, protection | `develop`, `main`, `worktree`, `archive` |
| `docs/handoff/milestones.md` | What M0 to M6, v3.1.0 and v3.2.0 built (with file paths), last VM results | `M4`, `M5`, `v3.1.0`, a feature name |
| `docs/handoff/conventions.md` | Git, commits, CHANGELOG, installer rules, filing in the notes workspace | `install_file`, `LU_PKGS`, `CHANGELOG`, `journal` |
| `docs/handoff/vm-testing.md` | VM snapshots, test commands, test-automation tricks | `snapshot`, `vm-e2e`, `session.sh`, `send-key`, `zsh` |
| `docs/handoff/facts.md` | Fedora 45 facts and versions learned in the VM | a package or tool name |
| `docs/handoff/open-items.md` | Open items, owner tasks, known bugs | `owner`, `real hardware`, `bug` |

In the notes workspace (the "Second Brain" folder, outside this repo), grep these too: `projects/level-up/PLAN.md` (`grep -n 'M4'`), `DECISIONS.md` (`grep -n 'D-0'` for the list, then the one you need), `INVENTORY.md` (versions).

## Hard rules

- Native Fedora packages only (`fedora`, `updates`, `fedora-cisco-openh264`). Only exception: RPM Fusion's `rpmfusion-nonfree-nvidia-driver`, when the user picks NVIDIA (D-018). No COPR, Flatpak or third-party RPMs.
- No Python, and no packages that pull it in. Bash scripts; the settings app is GJS.
- No user names or `/home/...` paths in shipped files.
- Test in the VM only (`tests/vm/vm.sh`). Never install or test on the developer's laptop. Check every package with `dnf info` in the VM.
- Conventional Commits, 72 characters or fewer, with the trailer `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- `feature/*` from `develop`, merged back with `git merge --no-ff -F <file>`, then pushed. `main` changes only through a `release/*` pull request (`docs/releasing.md`), merged only with the owner's OK; never push to `main`.
- Don't close or comment on GitHub issues. Never put secrets in files or chat.

## 1. Active git state

`main` is v3.1.0 (pull request #47, 5f55b04). `develop` has `main` plus v3.2.0 (Papirus icons, merge 70ddb2d). `release/v3.2.0` is pushed with its pull request #48 open, not merged. No tags (not needed). The shared checkout `github/level-up/` is still on `feature/installer`: work in your own `git worktree` of `develop`. Details: `docs/handoff/git-state.md`.

## 2. Completed milestones

M0 VM tooling, M1 Theme Manager, M2 installer (+ optional NVIDIA module), M3 desktop polish and screen sharing, M4 Level-Up Settings, M5 automatic updates and backups, M6 release v3.0.0, and v3.1.0: the Appearance page (nine themes, your own wallpaper and lock screen, Thunar actions), Waybar in the original layout, README screenshots (`tests/vm/readme-shots.sh`). v3.2.0 (pull request open): Papirus icons with the folders in each theme's color, built by the Theme Manager's `icons` step. All tested in the VM. Details: `docs/handoff/milestones.md`.

## 3. Architectural decisions

Recorded in the notes workspace's `DECISIONS.md` (D-002 to D-026); grep for the topic. Recent: Papirus icons with theme-colored folders instead of the Level-Up icon theme (D-026), the bar layout of the original Level-Up (D-023), your own wallpaper and lock screen as copies in `~/.config/level-up/backgrounds/` that survive theme changes (D-024), six themes from well-known MIT color schemes (D-025). Rules for adding to the installer: `docs/handoff/conventions.md`.

## 4. Exact next step - v3.2.0 waits for the owner

The v3.2.0 pull request (#48, `release/v3.2.0` → `main`) is open; the owner asked only to submit it. Its tests passed in the VM (see the CHANGELOG's v3.2.0 entry). Don't merge it yourself.

**After the owner merges it:** `tests/installer/vm-e2e.sh --github main` from `clean-install`, then merge `main` back into `develop` (`--no-ff`), push, shut the VM down and take snapshot `v3.2.0-release`. Record it in the CHANGELOG's v3.2.0 entry and here.

**Then:** whatever the owner asks next; open items and real-hardware checks are in `docs/handoff/open-items.md`. To re-take the README screenshots after a look change: `tests/vm/readme-shots.sh`.

## At about 180k tokens

Stop feature work. Update this file (keep it short: status, next step) and the `docs/handoff/` files whose facts changed; add new facts to `facts.md` as one-line bullets. Commit `docs(handoff): save session state at 180k token limit` on `develop`, push, and say where you stopped.
