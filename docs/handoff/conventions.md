# Conventions

## Git and commits

- GitFlow: `feature/*` from `develop`; merge back with `git merge --no-ff -F <msgfile>` and push. `release/*` reaches `main` only by a pull request the owner approves.
- Conventional Commits, subject 72 characters or fewer (`feat(desktop): ...`, `fix(...)`, `test(...)`, `docs(...)`), trailer `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. Write messages to a file and use `-F`.
- Files made with the Write tool have no exec bit: `chmod 755` new scripts (git keeps the mode).
- The file tools turn `\uXXXX` escapes into raw glyphs. Write icons in JSON as escapes, then check (`run.sh` checks Waybar's).

## Repo CHANGELOG.md

One entry per merged feature, newest first: `## YYYY-MM-DD HH:MM - Title`, then `### Added:` / `### Updated:` / `### Removed:` lists. See the M3 entry: `grep -n '^## ' CHANGELOG.md | head -3`.

## Adding to the installer (full rules: `docs/installer.md`, grep the topic)

- Packages go in a module's `LU_PKGS_*` list. Weak dependencies are off (D-013): list every package you need by name. Check each with `dnf info` in the VM; `run.sh` checks them all against Fedora's repos.
- User files only with `install_file` (hash manifest; edited files are kept, D-014), links with `ensure_link`, single settings with `ensure_kv_line`, system files with `sudo_install_file`. Any other step checks first, acts only when needed and calls `changed`, so a re-run prints "Done: 0 changes".
- Base configs never set colors or fonts. A new themed app gets a Theme Manager adapter and a wiring line (`docs/theme-manager.md`, "Adding an app"). GTK 4 + libadwaita apps already follow the theme through `gtk.css`.
- New shipped files or folders go in `run.sh`'s `SHIPPED` list (it scans them for user names and home paths).
- Sway's startup line shares the environment with systemd and D-Bus, then starts `level-up-session.target` (D-020). Keep it.

## Filing in the notes workspace (after each milestone)

Per the notes workspace's `CLAUDE.md` ("Filing every task"):
- `journal/YYYY-MM-DD-level-up-m<N>-<topic>.md` (Asked / Did / Found while testing / Decided / Open; copy the shape of `journal/2026-12-08-level-up-m3-desktop.md`, don't read all of it).
- `projects/level-up/PLAN.md`: the `**Status:**` line (line 3).
- `CHANGELOG.md` (notes workspace, newest first), `DECISIONS.md` (next is D-021), `INVENTORY.md` (versions, VM snapshot), `ACCOMPLISHMENTS.md` (one line).
- Evidence and its README in `projects/level-up/evidence/m<N>/`.
- A resume note in `handoffs/` if work stops mid-task.

## Reporting

Plain language. After each milestone: summary, work done, deliverables, verification, outstanding issues, one status (COMPLETED / PARTIALLY COMPLETED / BLOCKED). Blocked on an owner-only decision: ask one short question and wait.
