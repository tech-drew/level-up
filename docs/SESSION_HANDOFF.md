# Session Handoff - Level-Up (Sway Edition)

**Saved:** 2026-12-08, after milestone M2 (including the optional NVIDIA module). **Next:** M3 (Waybar modules, Fuzzel, Mako, polkit, lock and idle, Thunar actions, screen capture), then M4 to M6 (section 4).
**Resume with:** "Read `docs/SESSION_HANDOFF.md` and resume."

---

## 0. How to resume

1. Read this file top to bottom.
2. Read the plan and decisions. They are kept in the developer's notes workspace (the "Second Brain" folder, outside this repo):
   - `projects/level-up/PLAN.md`: scope, milestones (the M3 row has the done criteria), open items.
   - `DECISIONS.md`: D-002 to D-018.
   - `journal/2026-12-07-level-up-m2-installer.md`: what M2 built and found.
   - `projects/level-up/level-up-v2.pdf`: the original brief and the Project Director operating framework (plan, delegate, verify, report with a completion status).
3. Read `docs/theme-manager.md` (the theme contract) and `docs/installer.md` (how the installer works and how to add to it) in this repo.
4. Check the git state matches section 1.
5. Do section 4.

## 1. Active git state

- **Local clone:** `github/level-up/` in the notes workspace. Remote `git@github.com:tech-drew/level-up.git`. SSH authenticates as `tech-drew`. No `gh` CLI.
- **Checkout:** still on `feature/installer` (merged; the M2 session shared the folder and could not switch branches). Run `git switch develop && git pull` first. Local branches `feature/installer`, `feature/nvidia` and `feature/theme-manager` were never pushed and are merged; all are safe to delete.
- **`develop`** (pushed), newest first:
  - this handoff commit
  - `3f26fae` docs(handoff): record the NVIDIA module in the M2 state
  - `b6191b0` merge: optional NVIDIA driver module (M2, D-018)
  - `4f0ea23`, `1cf23db`, `095662c`, `ce2f5ec`, `586a2d7`, `add3330`, `e4a0c82`: the NVIDIA module, its fixes, tests and docs
  - `caef4ac` docs(handoff): save session state after M2
  - `c8b7fb7` merge: one-line installer and Sway desktop (M2)
  - `d5d9d7f` docs(installer): mark the NVIDIA module as not built yet
  - `56f3298` docs(changelog): add the M2 installer entry
  - `be21e35` test(installer): fix second-user login check and repo-name match
  - `9750e14` docs(installer): rewrite install guide, keys and logs for Sway
  - `a1f90c4` test(installer): add unit tests and VM end-to-end test
  - `7569a01` fix(theme): run the sway -C check in a private runtime folder
  - `1b0bd01` feat(desktop): add themed base configs, desktop and theme modules
  - `897cd83` feat(installer): add packages, fonts, login and apps modules
  - `de4b572` feat(installer): add one-line setup.sh and modular install.sh (also holds the Hyprland file removals)
  - `2b212ab` docs(installer): add installer design note
- **Backup of the Hyprland edition (do not change):** tag `v2.3-hyprland-final` and branch `archive/hyprland` = old `main` (656c44e); branch `archive/hyprland-develop` = old `develop` (621745e).
- **`main`** is untouched (656c44e). It changes only through a `release/*` pull request the owner approves.
- **Protection:** `main` and `develop` are protected for non-admins only. The owner's SSH key can push to `develop` directly.

## 2. Completed milestones

### M0 and M1 - done 2026-12-07

- M0: Hyprland work backed up, `develop` synced, test VM tooling (`tests/vm/`).
- M1: Unified Theme Manager (`docs/theme-manager.md`): 3 themes, `level-up-theme apply|list|current`, 8 adapters (Sway, Waybar, Fuzzel, swaylock, Mako, GTK, Alacritty, btop), tests in `tests/theme-manager/`.

### M2 - one-line installer and base desktop, done 2026-12-07

| Item | Where |
|---|---|
| Design note | `docs/installer.md` |
| One-liner | `setup.sh`: refuses root, checks Fedora Server 45 x86_64, installs git, clones or updates `~/.local/share/level-up` at `LEVEL_UP_REF` (detached), runs `install.sh`. `LEVEL_UP_REPO` points it at a git bundle for tests |
| Installer | `install.sh` + `installer/lib.sh` + `installer/modules/{packages,fonts,login,desktop,theme,apps}.sh`. `--only`, `--list`. Log `~/.local/state/level-up/install-*.log` (newest 10). Prints "Done: 0 changes" on a re-run |
| Config ownership | Hash manifest `~/.local/state/level-up/manifest`: unedited files are updated; files the user edited are kept and the new one is saved as `<file>.level-up-new`; other files are backed up to `~/.local/state/level-up/backup/<run>/` (D-014) |
| Login | greetd + tuigreet + greetd-selinux; tuigreet starts `/usr/local/bin/level-up-session` (from `system/`), which starts Sway with its log in `~/.local/state/level-up/sway.log` |
| Base configs | `configs/` for Sway (+ `keybindings.conf`, user add-ons in `~/.config/sway/config.d/`), Waybar (basic: workspaces, clock, tray), Fuzzel, Mako, Alacritty, GTK 4, Fastfetch, tmux, Zsh (`~/.zshrc.local` for the user's own lines). Each has its theme wiring line; none sets colors or fonts |
| Extras | `bin/level-up-fastfetch` (theme colors), LazyVim starter in `~/.config/nvim`, Nerd Font Symbols v3.5.1 (SHA-256 checked) in `~/.local/share/fonts/level-up` |
| NVIDIA (optional) | `installer/modules/nvidia.sh`: only with an NVIDIA card and the user's yes (`LEVEL_UP_NVIDIA`). Asks before anything installs (`ask_<module>` hook in `install.sh`) |
| Tests | `tests/installer/` (`run.sh` 56 unit/config checks incl. ShellCheck and the path/user-name scan; `run-in-vm.sh`; `vm-e2e.sh` full install + re-run + second user + reboot + typed tuigreet login for both users + session checks) |
| Evidence | notes workspace `projects/level-up/evidence/m2/` (README there): `pre-merge/` = bundle run; top level = real one-liner at c8b7fb7; `nvidia-sim/` = NVIDIA "yes" path with a fake card; `final/` = real one-liner after the NVIDIA merge |

**Results (VM):** the real one-liner from GitHub `develop` (after the NVIDIA merge, from `clean-install`) passes 20/20: first install 34 changes, re-run 0; second user `qa-second` 24 then 0; only repos `fedora`, `updates`, `fedora-cisco-openh264`; both users log in through tuigreet to themed Sway (Waybar accent #7b5cff), GNOME Calculator (GTK 4) is themed, Alacritty runs Zsh after Fastfetch, sessions are `unconfined_t`, no SELinux denials. Unit tests 56/56, ShellCheck clean. NVIDIA "yes" path with a fake card: 5 changes then 0, repos = Fedora's 3 + `rpmfusion-nonfree-nvidia-driver`, the new kernel boots with the driver built for it, both users still log in (12/12).

### VM quick reference

Snapshots: `clean-install`, `m1-apps`, and `m2-desktop` (the real one-liner from `develop` at c8b7fb7, before the NVIDIA module, which does nothing without an NVIDIA card; users `lvtest` and `qa-second` installed, no test tools). The VM is shut off.

```bash
tests/vm/vm.sh revert m2-desktop      # start M3 work from the M2 desktop
tests/vm/vm.sh revert clean-install   # full installer tests
tests/vm/vm.sh start | stop | ssh 'cmd' | snap <name> | view
tests/installer/vm-e2e.sh             # full install test of the current branch (bundle)
tests/installer/vm-e2e.sh --github develop   # the real one-liner
tests/installer/vm-e2e.sh --login-only       # reboot + tuigreet login checks on the installed VM
tests/installer/run-in-vm.sh          # unit tests (install ShellCheck in the VM first)
```

Test users: `lvtest` (SSH key, passwordless sudo) and `qa-second` (made by `vm-e2e.sh`, same key, passwordless sudo via `/etc/sudoers.d/90-test-second`). `vm-e2e.sh` sets random passwords it never prints; set one with `sudo passwd <user>` over `vm.sh ssh` to log in on the VM screen.

## 3. Architectural decisions

### Hard rules

- **Native packages only.** Fedora `fedora` and `updates`, plus Fedora's default `fedora-cisco-openh264`. No COPR, no RPM Fusion (except `rpmfusion-nonfree-nvidia-driver`, turned on and kept on only when the user chooses the NVIDIA driver, D-018), no third-party RPMs, no Flatpak.
- **Allowed downloads:** LazyVim starter (git clone), Nerd Font Symbols Only (GitHub release, checksum pinned in `installer/modules/fonts.sh`), and the optional NVIDIA driver from RPM Fusion.
- **No Python.** Bash for scripts. The settings app is GJS (GTK 4 + libadwaita).
- **Portable:** no user names or `/home/...` paths in shipped files (the `run.sh` scan fails on them; add new shipped paths to its `SHIPPED` list). Installs as a normal user with sudo; refuses root.
- **Testing is VM-only.** The developer's laptop is never a test device. Real-hardware items are reported as unverified.
- **Target:** Fedora Server 45, x86_64.

### Git

- **GitFlow:** `feature/*` from `develop`, merged back with `git merge --no-ff -F <file>` and pushed. `release/*` → `main` only by a pull request the owner approves.
- **Conventional Commits** ≤ 72 characters, trailer `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- **CHANGELOG.md:** the repo's style (`## date time - title`, `### Added:` / `### Updated:` / `### Removed:`), one entry per merged feature.
- If other sessions share the checkout, don't switch branches there: merge in a temporary `git worktree` of `develop` (M2 did this).

### Installer rules for M3 work (from `docs/installer.md`)

- New packages go in a module's `LU_PKGS_*` list; weak dependencies are off (D-013), so list every package you need by name. Check each name with `dnf info` in the VM; `run.sh` checks them all against Fedora's repos.
- Write user files only with `install_file` (manifest rules), links with `ensure_link`, single settings with `ensure_kv_line`, system files with `sudo_install_file`. These helpers report their own changes; any other step must check first, act only when needed, and call `changed`, so a re-run still prints 0 changes.
- Base configs never set colors or fonts; new apps get a Theme Manager adapter (see "Adding an app" in `docs/theme-manager.md`) and a wiring line in the base config. `run.sh` checks both (`t_wiring_lines`, `t_no_colors_or_fonts`).
- Sway already runs at start: `dbus-update-activation-environment --systemd WAYLAND_DISPLAY DISPLAY SWAYSOCK XDG_CURRENT_DESKTOP XDG_SESSION_TYPE`, Waybar and Mako. `level-up-session` sets `XDG_CURRENT_DESKTOP=sway`. The screen-capture portal needs this, so keep it.

### Other settled choices (M3 and later)

- **Polkit agent:** lxqt-policykit. **Lock and idle:** swaylock + swayidle. **Notifications:** Mako with low-battery alerts.
- **Displays:** kanshi for profiles; duplicate mode uses `wl-mirror`.
- **Screen capture** (Zoom must share one chosen screen): `xdg-desktop-portal` + `xdg-desktop-portal-wlr` + `xdg-desktop-portal-gtk` + PipeWire/WirePlumber (already installed), a `portals.conf`, a Fuzzel output chooser. Zoom's desktop app is unconfirmed on wlroots; the Firefox web client is the fallback.
- **Backups:** restic on a systemd timer (M5). **Updates:** `dnf5-plugin-automatic` with a toggle (M5). **Settings app:** GJS (M4).

### Facts learned in M2 (Fedora 45, in the VM)

- Versions: greetd 0.10.3, tuigreet 0.9.1, sway 1.12, waybar 0.16.0, alacritty 0.17.0, fastfetch 2.68.1, tmux 3.8, neovim 0.12.6, firefox 161.0. Full list in the notes workspace `INVENTORY.md`.
- greetd needs `greetd-selinux` for the session to get the normal `unconfined_t` context. tuigreet's `--remember` keeps the last user name in `/var/cache/tuigreet` (owned by `greetd`); the installer creates that folder.
- tuigreet pre-fills the last user; Esc resets to an empty user name. Scripted logins: `virsh send-key --codeset linux` with one key per call (several keys in one call are pressed together).
- Sway in the VM runs on virtio-gpu through Mesa's software fallback; screenshots with `grim` inside the session, or `virsh screenshot` for the login screen.
- `level-up-theme apply` needs a session bus to reload running apps; the installer uses the user's bus if Sway runs, else `dbus-run-session`.
- A check that runs as one user cannot read another user's `/run/user/<uid>`; use `sudo` (this caused a false failure in M2).
- The VM snapshots are behind Fedora's updates (install media kernel 7.2.11; updates have 7.3.8). A partial update can break things: installing `akmod-nvidia` upgraded `libzstd` to 1.6.0 but not the `zstd` tool, so dracut failed for the new kernel and it never became the default. If a feature pulls in a kernel or core libraries, update the whole system first (the NVIDIA module does) and check `sudo grubby --default-kernel`.
- `vm.sh revert` loses anything installed after the snapshot (for example ShellCheck for `run-in-vm.sh`).

## 4. Exact next step - start M3

**Scope (PLAN.md M3):** Waybar modules, Fuzzel, Mako + low battery, polkit, swaylock/swayidle, Thunar actions, and screen capture.

1. Check the git state (section 1) and switch the checkout to `develop`.
2. `git switch -c feature/<part> develop` for each M3 part. PLAN.md section 5 allows parallel Sonnet agents, each in its own worktree and branch: (a) Waybar modules + Fuzzel; (d) Mako, polkit, swaylock/swayidle, Thunar actions, screen capture. One committer reviews and merges.
3. Write a short design note first for each part, then build, add tests to `tests/installer/run.sh` (and `vm-e2e.sh` where a live check fits), and update the docs.
4. **Test in the VM only.** Start from `m2-desktop` for quick checks; before merging, run `tests/installer/vm-e2e.sh` from `clean-install` so the whole install still passes, re-runs still change nothing, and both users still log in.
5. **Done when (PLAN.md M3):** in the VM, OBS and a Firefox screen-share test capture the chosen screen of two; Media Writer asks for authentication through polkit. Plus ShellCheck clean, docs and CHANGELOG, merged into `develop` with `--no-ff` and pushed. Then shut down and `vm.sh snap m3-<name>`.
6. **For the owner (real hardware):** PLAN.md promises a short checklist for a Zoom test call on real hardware once screen capture is in. Write it at the end of M3 and give it to the owner; don't test on the developer's laptop yourself.

### After M3: the rest of the assignment (PLAN.md section 6)

Same pattern for each: design note first, feature branch, VM tests, docs + CHANGELOG, `--no-ff` merge into `develop`, push, snapshot, file the task in the notes workspace, refresh this file.

| # | Milestone | Verified by |
|---|---|---|
| M4 | GJS settings app (GTK 4 + libadwaita): power profiles, keybindings, displays (duplicate/extend/rotate/workspace per monitor, drag-to-arrange like Windows) | VM with 2 screens; power profiles on real hardware (report as unverified) |
| M5 | `dnf5-plugin-automatic` with a toggle, restic backups of `/home` + `/etc` on a systemd timer | Timer runs; a test restore works |
| M6 | Docs, `release/v3.0.0`, pull request to `main` | Clean VM install from the `main` one-liner. The pull request needs the owner's OK; never push or merge to `main` yourself |

## 5. Open items

- **NVIDIA driver (M2, D-018):** `installer/modules/nvidia.sh` turns on only `rpmfusion-nonfree-nvidia-driver` and keeps it on, installs `akmod-nvidia` + `xorg-x11-drv-nvidia-cuda`, builds the driver, handles the Secure Boot key. Tested in the VM with a fake card only (`LU_PCI_ROOT`); not tested on a real NVIDIA card. The owner will test it.
- **Real hardware only (report as unverified):** brightness, battery alerts, power profiles, real multi-monitor, HiDPI, NVIDIA/nouveau, Zoom desktop app screen sharing.
- **CHANGELOG.md** still has no entry for the M0 test VM. Add one if the owner wants it.
- **Open GitHub issues** (#8, #12, #16, #20, #29, #39, #42, #44): don't close or comment without the owner's OK.
- **Session filing:** in the notes workspace, file each finished task per its `CLAUDE.md` and update `projects/level-up/PLAN.md` milestone status.
- **Context limit:** at about 180k tokens, stop and refresh this file as the notes workspace's `CLAUDE.md` describes.
