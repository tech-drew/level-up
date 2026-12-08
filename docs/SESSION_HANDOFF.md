# Session Handoff - Level-Up (Sway Edition)

**Saved:** 2026-12-08, after M5. **Next:** M6 (docs, `release/v3.0.0`, pull request to `main` with the owner's OK).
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
| `docs/handoff/milestones.md` | What M0 to M5 built (with file paths), M6 done criteria | `M4`, `M5`, `M6`, a feature name |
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

`develop` is pushed and has all of M0 to M5 (see `git log --first-parent origin/develop`). `main` is untouched (656c44e). The shared checkout `github/level-up/` is still on `feature/installer`: work in your own `git worktree` of `develop`. Details: `docs/handoff/git-state.md`.

## 2. Completed milestones

M0 VM tooling, M1 Theme Manager, M2 installer (+ optional NVIDIA module), M3 desktop polish and screen sharing, M4 Level-Up Settings (`docs/settings-app.md`), M5 automatic updates and restic backups (`docs/maintenance.md`). All tested in the VM. Details: `docs/handoff/milestones.md`.

## 3. Architectural decisions

Recorded in the notes workspace's `DECISIONS.md` (D-002 to D-022); grep for the topic. Recent: the settings app (D-004, D-021), maintenance through one root helper run by pkexec, updates on and backups off by default (D-022). Rules for adding to the installer: `docs/handoff/conventions.md`.

## 4. Exact next step - M6 release

**Scope (PLAN.md M6):** docs, `release/v3.0.0`, pull request to `main`. **Done when:** a clean VM install from the `main` one-liner works. Open the pull request only after asking the owner and getting an OK; never push or merge to `main`.

1. `git worktree add -b release/v3.0.0 <path> origin/develop` (under `.scratch/level-up-v2/`).
2. Docs pass: README (the "being built" note, Known Limitations, features), INSTALL.md, `docs/branches.md`, a v3.0.0 CHANGELOG entry that sums up M1 to M5. Grep for stale text (`grep -rn -i 'hyprland\|being built\|KDE' README.md INSTALL.md docs/*.md`); old Hyprland-only docs may need a note or removal (ask the owner before deleting docs).
3. Push `release/v3.0.0`, then from `clean-install`: `vm-e2e.sh --github release/v3.0.0` (the real one-liner from that branch: `LEVEL_UP_REF`), desktop test for both users, `run-in-vm.sh`.
4. Ask the owner for the OK to open the pull request `release/v3.0.0` → `main` (no `gh` CLI here: give the compare link, or the owner opens it). After the owner merges, run `vm-e2e.sh --github main` from `clean-install`; that is M6's done check. Then merge `main` back into `develop` if the owner wants GitFlow's back-merge, and tag `v3.0.0` only with the owner's OK.
5. File it in the notes workspace (`docs/handoff/conventions.md`, "Filing"); snapshot `m6-release`.

## At about 180k tokens

Stop feature work. Update this file (keep it short: status, next step) and the `docs/handoff/` files whose facts changed; add new facts to `facts.md` as one-line bullets. Commit `docs(handoff): save session state at 180k token limit` on `develop`, push, and say where you stopped.
