# Session Handoff - Level-Up (Sway Edition)

**Saved:** 2026-12-08, after M4. **Next:** M5 (dnf-automatic, restic backups), then M6.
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
| `docs/handoff/milestones.md` | What M0 to M3 built (with file paths), M4 to M6 done criteria | `M4`, `M5`, `M6`, a feature name |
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
- `feature/*` from `develop`, merged back with `git merge --no-ff -F <file>`, then pushed. Never push or merge to `main`; the M6 pull request needs the owner's OK.
- Don't close or comment on GitHub issues. Never put secrets in files or chat.

## 1. Active git state

`develop` is pushed and has all of M0 to M4 (M4 merge: see `git log --first-parent origin/develop`). `main` is untouched (656c44e). The shared checkout `github/level-up/` is still on `feature/installer`: work in your own `git worktree` of `develop`. Details: `docs/handoff/git-state.md`.

## 2. Completed milestones

M0 VM tooling, M1 Theme Manager, M2 installer (+ optional NVIDIA module), M3 desktop polish and screen sharing, M4 Level-Up Settings (`docs/settings-app.md`). All tested in the VM. Details: `docs/handoff/milestones.md`.

## 3. Architectural decisions

Recorded in the notes workspace's `DECISIONS.md` (D-002 to D-021); grep for the topic. The ones M5 builds on: installer file ownership (D-014), packages with weak dependencies off (D-013), mate-polkit for password prompts (D-019), the settings app (D-004, D-021). Rules for adding to the installer: `docs/handoff/conventions.md`.

## 4. Exact next step - M5 maintenance

**Scope (PLAN.md M5):** `dnf5-plugin-automatic` with an on/off toggle; restic backups of `/home` and `/etc` on a systemd timer, with a toggle in the settings app. **Done when:** the timer runs and a test restore works.

1. `git worktree add -b feature/maintenance <path> origin/develop` (under `.scratch/level-up-v2/`).
2. Design note first, `docs/maintenance.md`. Ideas from the M4 session (check them in the VM first, `dnf info` each package):
   - Updates: installer writes `/etc/dnf/automatic.conf` (`apply_updates = yes`, no reboot); the settings app gets an "Updates" page whose switch enables or disables `dnf5-automatic.timer` over systemd's D-Bus API (polkit asks for the password through mate-polkit; no `pkexec` needed).
   - Backups: `restic` (Go, no Python). A root `level-up-backup.service` + `.timer` (daily, `Persistent=true`) running a bash helper (`init`, `run`, `status`, `restore`); repository path in `/etc/level-up/backup.conf`; the repository password generated on the machine into a root-only file (never into the repo or chat); `forget --prune` with a keep policy. The settings page: on/off, repository folder, "Back up now", last result.
   - The settings app's pages and command line are in `settings-app/` (`ui/*.js`, `cli.js`, `lib/*.js`); add `lib/updates.js`, `lib/backup.js` the same way, with unit tests in `tests/settings-app/unit.js` and a live check in `vm-desktop.sh` (polkit prompts: `session.sh password`, as the M3 Media Writer check does).
3. Test from snapshot `m4-settings`; before merging, the full run from `clean-install` (e2e, desktop for both users, `run-in-vm.sh`). Snapshot `m5-maintenance`.
4. File it in the notes workspace (`docs/handoff/conventions.md`, "Filing"), update this file and the `docs/handoff/` files that changed.

Then M6 (`docs/handoff/milestones.md`): docs, `release/v3.0.0`, and the pull request to `main` only with the owner's OK.

## At about 180k tokens

Stop feature work. Update this file (keep it short: status, next step) and the `docs/handoff/` files whose facts changed; add new facts to `facts.md` as one-line bullets. Commit `docs(handoff): save session state at 180k token limit` on `develop`, push, and say where you stopped.
