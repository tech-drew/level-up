# Session Handoff - Level-Up (Sway Edition)

**Saved:** 2026-12-08, after milestone M3 (desktop polish and screen sharing). **Next:** M4 (GJS settings app), then M5 and M6 (section 4).
**Resume with:** "Read `docs/SESSION_HANDOFF.md` and resume."

---

## 0. How to resume

1. Read this file top to bottom.
2. Read the plan and decisions. They are kept in the developer's notes workspace (the "Second Brain" folder, outside this repo):
   - `projects/level-up/PLAN.md`: scope, milestones (the M4 row has the done criteria), open items.
   - `DECISIONS.md`: D-002 to D-020.
   - `journal/2026-12-08-level-up-m3-desktop.md`: what M3 built and found.
   - `projects/level-up/level-up-v2.pdf`: the original brief and the Project Director operating framework (plan, delegate, verify, report with a completion status).
3. Read `docs/theme-manager.md` (the theme contract), `docs/installer.md` (how to add to the installer) and `docs/desktop.md` (what M3 added) in this repo.
4. Check the git state matches section 1.
5. Do section 4.

## 1. Active git state

- **Local clone:** `github/level-up/` in the notes workspace. Remote `git@github.com:tech-drew/level-up.git`. SSH authenticates as `tech-drew`. No `gh` CLI.
- **Shared checkout:** still on `feature/installer` (merged). Other sessions may share that folder, so the M2 and M3 sessions did not switch branches there; they worked in their own `git worktree`s under the notes workspace's `.scratch/level-up-v2/`. Do the same, or switch the checkout to `develop` only if nobody else uses it.
- **Local branches, all merged, never pushed, safe to delete:** `feature/installer`, `feature/nvidia`, `feature/theme-manager`, `feature/desktop-polish`.
- **`develop`** (pushed), newest first:
  - this handoff commit
  - `dea011d` merge: desktop polish and screen sharing (milestone M3)
  - `17c9638` test(desktop): use if/else for two live-test checks (SC2015)
  - `f74a51f` test(vm): log other users out before a session.sh login
  - `ebb8e4d` docs(desktop): document the M3 desktop and screen sharing
  - `bffa4fb`, `b895aba`: the live desktop test (`tests/desktop/`)
  - `70d51cf`, `f194142`, `183ae21`, `2a3842d`: fixes found in the VM (screen order, xdpw 0.9 lines, `graphical-session.target`, brightness module, icon codes)
  - `f8158d5` test(vm): add session.sh to drive a desktop session in the VM
  - `d2c2eaf` test(installer): add unit tests for the M3 scripts and configs
  - `644ee61` feat(desktop): add Waybar modules, idle lock, polkit and Thunar
  - `85c5723` feat(desktop): add menu, screenshot and battery scripts
  - `34192a5` docs(desktop): add the M3 desktop design note
  - `bdde139` docs(handoff): save session state after M2 and NVIDIA (the previous handoff)
  - M2 and earlier: `3f26fae`, `b6191b0` (NVIDIA merge), `c8b7fb7` (M2 merge), ... (see `git log`)
- **Backup of the Hyprland edition (do not change):** tag `v2.3-hyprland-final` and branch `archive/hyprland` = old `main` (656c44e); branch `archive/hyprland-develop` = old `develop` (621745e).
- **`main`** is untouched (656c44e). It changes only through a `release/*` pull request the owner approves.
- **Protection:** `main` and `develop` are protected for non-admins only. The owner's SSH key can push to `develop` directly.

## 2. Completed milestones

### M0 to M2 - done 2026-12-07

- M0: Hyprland work backed up, `develop` synced, test VM tooling (`tests/vm/`).
- M1: Unified Theme Manager (`docs/theme-manager.md`): 3 themes, `level-up-theme apply|list|current`, 8 adapters, tests in `tests/theme-manager/`.
- M2: one-line installer (`setup.sh`, `install.sh`, `installer/modules/*`), greetd + tuigreet, themed base configs, optional NVIDIA module (D-018). See `docs/installer.md`.

### M3 - desktop polish and screen sharing, done 2026-12-08

| Item | Where |
|---|---|
| Reference | `docs/desktop.md`; user guide for sharing: `docs/screen-sharing.md` |
| Scripts (`bin/`, linked into `~/.local/bin`) | `level-up-power-menu` (Super+X), `level-up-windows` (Super+Tab), `level-up-screen-chooser` (share picker), `level-up-battery-watch` (20/10/5 % alerts), `level-up-screenshot` (Print, Super+Shift+S) |
| Waybar | `configs/waybar/config.jsonc`: idle inhibitor, volume, network, Bluetooth, CPU, memory, custom brightness (hidden without a backlight), battery, tray, power. Hover/active colors in the theme template |
| Polkit | `mate-polkit` (GTK 3, themed), started by Sway (D-019; Fedora 45 has no `polkit-gnome`) |
| Lock and idle | `configs/swayidle/config`: lock at 5 min, screens off at 10, lock before sleep; full-screen windows inhibit idle |
| Thunar | `configs/Thunar/uca.xml` (Open Terminal Here, Edit as Text), archive plugin, thumbnails, gvfs-mtp |
| Screen sharing | `xdg-desktop-portal` + `-wlr` + `-gtk`; Fedora's `sway-portals.conf` as is; `configs/xdg-desktop-portal-wlr/config` (`chooser_type=dmenu`, the Level-Up picker, 30 fps); `configs/systemd/user/level-up-session.target` holds up `graphical-session.target`, started by Sway, stopped by `level-up-session` (D-020) |
| Tests | `tests/installer/run.sh` (71 checks incl. 6 new for M3); `tests/vm/session.sh` (log in, run, screenshot, keys, type in a VM session); `tests/desktop/vm-desktop.sh` (live desktop test with two screens, 15 checks) |
| Owner's real-hardware check | notes workspace `projects/level-up/zoom-test-checklist.md` |
| Evidence | notes workspace `projects/level-up/evidence/m3/` (README there) |

**Results (VM):** `vm-e2e.sh` from `clean-install` 20/20 (lvtest 43 changes then 0, qa-second 33 then 0, only Fedora repos, both users log in). `vm-desktop.sh` 15/15 for lvtest and for qa-second: Firefox and OBS each capture the chosen left screen of two (size and picture), Media Writer asks for the password through mate-polkit and then writes a virtual USB stick, no SELinux denials. Unit tests in the VM 71 passed, 1 skipped (NVIDIA names), ShellCheck clean.

### VM quick reference

Snapshots: `clean-install`, `m1-apps`, `m2-desktop`, and `m3-desktop` (M3 installed from a bundle for `lvtest` and `qa-second`, plus the second-screen kernel arg, ShellCheck and the Firefox/OBS test profiles). The VM is shut off.

```bash
tests/vm/vm.sh revert m3-desktop      # start M4 work from the M3 desktop (two screens ready)
tests/vm/vm.sh revert clean-install   # full installer tests
tests/vm/vm.sh start | stop | ssh 'cmd' | snap <name> | view
tests/installer/vm-e2e.sh             # full install test of the current branch (bundle)
tests/installer/run-in-vm.sh          # unit tests (ShellCheck is in m3-desktop)
tests/desktop/vm-desktop.sh [--user U] [--only CHECK] --out DIR   # live desktop test
tests/vm/session.sh login|run|shot|vmshot|logout|keys|type ...     # drive a session
```

Second screen in the VM: the kernel arg `video=Virtual-2:1280x800@60e` (`vm-desktop.sh` adds it and reboots when missing). Outputs: `Virtual-2` (left, 1024x768) and `Virtual-1` (right, 1280x800).

Test users: `lvtest` (SSH key, passwordless sudo) and `qa-second` (same key, passwordless sudo). Passwords are random and never printed; `session.sh login` sets one each time.

## 3. Architectural decisions

### Hard rules

- **Native packages only.** Fedora `fedora` and `updates`, plus Fedora's default `fedora-cisco-openh264`. No COPR, no RPM Fusion (except `rpmfusion-nonfree-nvidia-driver`, only when the user chooses the NVIDIA driver, D-018), no third-party RPMs, no Flatpak.
- **No Python.** Bash for scripts. The settings app is GJS (GTK 4 + libadwaita). Watch for packages that pull Python in (that is why `sway-systemd` was not used, D-020).
- **Portable:** no user names or `/home/...` paths in shipped files (the `run.sh` scan fails on them; add new shipped paths to its `SHIPPED` list). Installs as a normal user with sudo; refuses root.
- **Testing is VM-only.** The developer's laptop is never a test device. Real-hardware items are reported as unverified.
- **Target:** Fedora Server 45, x86_64.

### Git

- **GitFlow:** `feature/*` from `develop`, merged back with `git merge --no-ff -F <file>` and pushed. `release/*` → `main` only by a pull request the owner approves.
- **Conventional Commits** ≤ 72 characters, trailer `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- **CHANGELOG.md:** the repo's style (`## date time - title`, `### Added:` / `### Updated:` / `### Removed:`), one entry per merged feature.
- Merge in a temporary `git worktree` of `develop` when the shared checkout is in use.

### Installer rules (from `docs/installer.md`)

- New packages go in a module's `LU_PKGS_*` list; weak dependencies are off (D-013), so list every package by name. Check each name with `dnf info` in the VM; `run.sh` checks them all.
- Write user files only with `install_file` (manifest rules), links with `ensure_link`, single settings with `ensure_kv_line`, system files with `sudo_install_file`. Any other step checks first, acts only when needed, and calls `changed`, so a re-run prints 0 changes.
- Base configs never set colors or fonts; new apps get a Theme Manager adapter and a wiring line (`run.sh` checks both). A GTK 4 + libadwaita app already follows the theme through `gtk.css` (M1 adapter).
- Sway's startup line shares the environment with systemd and D-Bus, then starts `level-up-session.target`. Keep it: the portals and any user service that needs the session depend on it.

### Settled choices for M4 to M6

- **Displays:** kanshi for saved layouts; duplicate mode with `wl-mirror`. The share picker numbers screens left to right by position, so the settings app's arrangement shows up there too.
- **Settings app:** GJS, GTK 4 + libadwaita, themed by the palette. Also a good place for the idle times (now in `~/.config/swayidle/config`; `docs/desktop.md` says "the settings app will do it in M4").
- **Backups:** restic on a systemd timer, `/home` + `/etc` (M5). **Updates:** `dnf5-plugin-automatic` with a toggle (M5).

### Facts learned in M3 (Fedora 45, in the VM)

- Versions: xdg-desktop-portal 1.22.1, xdg-desktop-portal-wlr 0.9.0, swayidle 1.9.1, mate-polkit 1.28.1, fuzzel 1.15.0, obs-studio 32.2.2, mediawriter 5.3.2. `sway-systemd` 0.4.1 exists but pulls Python. Full list in the notes workspace `INVENTORY.md`.
- xdg-desktop-portal 1.22 starts only inside `graphical-session.target` ("Dependency failed" otherwise).
- xdpw 0.9's picker lines: `Monitor: <name> <make model> (<name>)`, `Window: <title> (<id>)`.
- Waybar 0.16's backlight module shows "0%" without a backlight; the custom module with `exec-if` hides itself.
- The file tools turn `\uXXXX` in JSON into raw glyphs; `run.sh` now checks the Waybar icons stay as escapes.
- swayidle reads `~/.config/swayidle/config` by default (`swayidle -w`).
- Live-test automation: `swaymsg seat seat0 cursor set/press/release` for clicks, `virsh send-key` for keys, `grim` in the session and `virsh screenshot` for the lock and login screens. The remote login shell is zsh (no word-splitting of `$var`; use `read -r a b <<< "$v"`). `pkill -f` patterns need a bracket (`[f]irefox`) or they kill the SSH shell. `wl-copy` holds stdout open, so start it through `swaymsg exec`.
- Qt apps (Media Writer) are not themed: they stay light.

## 4. Exact next step - start M4

**Scope (PLAN.md M4):** GJS settings app (GTK 4 + libadwaita): power profiles, keybindings, displays (duplicate / extend / rotate / workspace per monitor, drag-to-arrange like Windows).

1. Check the git state (section 1). Make a worktree: `git worktree add -b feature/settings-app <path> develop`.
2. Write a short design note first (`docs/settings-app.md`): pages, which files it writes (through the same rules as the installer: never overwrite a file the user edited), how it applies changes live (`swaymsg`, kanshi reload), packages (check each with `dnf info` in the VM: `gjs`, `gtk4`, `libadwaita`, `kanshi`, `wl-mirror`, and the power-profiles service Fedora 45 ships), and a launcher entry (desktop file, Fuzzel).
3. Build, add unit tests to `tests/installer/run.sh` and live checks to `tests/desktop/vm-desktop.sh` (two screens: arrange, rotate, duplicate, workspace per screen), update the docs.
4. **Test in the VM only.** Start from `m3-desktop`; before merging, run `tests/installer/vm-e2e.sh` from `clean-install`, then `vm-desktop.sh` for both users and `run-in-vm.sh`.
5. **Done when (PLAN.md M4):** in the VM with 2 screens the app arranges, rotates and duplicates displays and sets a workspace per screen; keybindings can be changed; power profiles work on real hardware (report as unverified). Plus ShellCheck clean, docs and CHANGELOG, `--no-ff` merge into `develop`, push, VM shutdown, `vm.sh snap m4-settings`.
6. File the task in the notes workspace (journal, PLAN.md status, CHANGELOG, DECISIONS, INVENTORY, ACCOMPLISHMENTS; evidence in `projects/level-up/evidence/m4/`) and refresh this file.

### After M4 (PLAN.md section 6)

| # | Milestone | Verified by |
|---|---|---|
| M5 | `dnf5-plugin-automatic` with a toggle, restic backups of `/home` + `/etc` on a systemd timer | Timer runs; a test restore works |
| M6 | Docs, `release/v3.0.0`, pull request to `main` | Clean VM install from the `main` one-liner. The pull request needs the owner's OK; never push or merge to `main` yourself |

## 5. Open items

- **Owner, real hardware:** the Zoom test (notes workspace `projects/level-up/zoom-test-checklist.md`); NVIDIA module on a real card (D-018).
- **Real hardware only (report as unverified):** battery alerts, brightness keys and module, Bluetooth, Wi-Fi, suspend and lid, power profiles, real multi-monitor, HiDPI, NVIDIA/nouveau, Zoom desktop app.
- **Qt theming:** Media Writer and other Qt apps are light. A possible fix is `QT_QPA_PLATFORMTHEME` with a Fedora package; not started.
- **Test bug (from M2):** `run.sh`'s user-name scan greps with file names in the output, so run outside the VM from a folder under `/home/<user>/` it matches the user name in the path and fails. Fix: grep with paths relative to the repo. It passes in the VM (`run-in-vm.sh`).
- **CHANGELOG.md** still has no entry for the M0 test VM. Add one if the owner wants it.
- **Open GitHub issues** (#8, #12, #16, #20, #29, #39, #42, #44): don't close or comment without the owner's OK.
- **Context limit:** at about 180k tokens, stop and refresh this file as the notes workspace's `CLAUDE.md` describes.
