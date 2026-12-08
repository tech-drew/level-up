# Session Handoff - Level-Up (Sway Edition)

**Saved:** 2026-12-08, after M3. **Next:** M4 (GJS settings app), then M5, M6.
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

`develop` is pushed and has all of M0 to M3 (M3 merge: dea011d). `main` is untouched (656c44e). The shared checkout `github/level-up/` is still on `feature/installer`: work in your own `git worktree` of `develop`. Details: `docs/handoff/git-state.md`.

## 2. Completed milestones

M0 VM tooling, M1 Theme Manager, M2 installer (+ optional NVIDIA module), M3 desktop polish and screen sharing. All tested in the VM. Details: `docs/handoff/milestones.md`.

## 3. Architectural decisions

Recorded in the notes workspace's `DECISIONS.md` (D-002 to D-020); grep for the topic. The ones M4 builds on: GJS settings app (D-004), Theme Manager (D-011, D-012), installer file ownership (D-014), `level-up-session.target` (D-020). Rules for adding to the installer: `docs/handoff/conventions.md`.

## 4. Exact next step - M4 settings app

**Scope (PLAN.md M4):** GJS settings app (GTK 4 + libadwaita): power profiles, keybindings, displays (duplicate / extend / rotate / workspace per monitor, drag-to-arrange like Windows).

1. `git worktree add -b feature/settings-app <path> origin/develop` (in the notes workspace's `.scratch/level-up-v2/`).
2. Design note first, `docs/settings-app.md`: pages; which files the app writes (never overwrite a file the user edited, as the installer does); how it applies changes live (`swaymsg`, kanshi); packages (`gjs`, `gtk4`, `libadwaita`, `kanshi`, `wl-mirror`, Fedora 45's power-profiles service; `dnf info` each in the VM); launcher entry. Also the idle times (`docs/desktop.md` says the settings app will set them).
3. Build; add unit tests to `tests/installer/run.sh` and live checks to `tests/desktop/vm-desktop.sh` (two screens: arrange, rotate, duplicate, workspace per screen); update the docs.
4. Test from snapshot `m3-desktop`. Before merging: `tests/installer/vm-e2e.sh` from `clean-install`, then `vm-desktop.sh` for both users, then `run-in-vm.sh`.
5. **Done when:** in the VM with two screens the app arranges, rotates and duplicates displays and sets a workspace per screen; keybindings can be changed; power profiles are reported as unverified (real hardware). ShellCheck clean, docs and CHANGELOG, `--no-ff` merge, push, VM shutdown, `vm.sh snap m4-settings`.
6. File it in the notes workspace (`docs/handoff/conventions.md`, "Filing"), then update this file and the `docs/handoff/` files that changed.

Then M5 and M6: `docs/handoff/milestones.md`.

## At about 180k tokens

Stop feature work. Update this file (keep it short: status, next step) and the `docs/handoff/` files whose facts changed; add new facts to `facts.md` as one-line bullets. Commit `docs(handoff): save session state at 180k token limit` on `develop`, push, and say where you stopped.
