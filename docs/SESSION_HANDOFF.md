# Session Handoff - Level-Up (Sway Edition)

**Saved:** 2026-12-07, after milestone M1. **Next:** M2, the one-line installer and the base desktop.
**Resume with:** "Read `docs/SESSION_HANDOFF.md` and resume."

---

## 0. How to resume

1. Read this file top to bottom.
2. Read the plan and decisions. They are kept in the developer's notes workspace (the "Second Brain" folder, outside this repo):
   - `projects/level-up/PLAN.md`: scope, milestones (the M2 row has the done criteria), open items.
   - `DECISIONS.md`: D-002 to D-012.
   - `journal/2026-12-07-level-up-m1-theme-manager.md`: what M1 built and found.
   - `projects/level-up/level-up-v2.pdf`: the original brief and the Project Director operating framework (plan, delegate, verify, report with a completion status).
3. Read `docs/theme-manager.md` in this repo. It is the contract the M2 configs must follow.
4. Check the git state matches section 1 (`git -C github/level-up status`, `git log --oneline -5`).
5. Do section 4.

## 1. Active git state

- **Local clone:** `github/level-up/` in the notes workspace. Remote `git@github.com:tech-drew/level-up.git`. SSH already authenticates as `tech-drew`. No `gh` CLI is installed.
- **Current branch:** `develop`, clean, in sync with `origin/develop`.
- **Recent commits on `develop`:**
  - this handoff commit
  - `11d4354` chore(git): merge feature/theme-manager into develop
  - `bcf9b81` docs(theme): record test results and add CHANGELOG entry
  - `a70d546` test(theme): add unit, golden and live VM tests
  - `81f4eb3` feat(theme): add adapters for the 8 themed apps
  - `1803fba` feat(theme): add level-up-theme renderer and CLI
  - `e350fb3` feat(theme): add palette format and three themes
  - `cda2ee2` docs(theme): add Theme Manager design note
  - `554ce9f` docs(handoff): save session state after M0
- **Local branch `feature/theme-manager`:** merged, never pushed. Safe to delete.
- **Backup of the Hyprland edition (do not change):**
  - tag `v2.3-hyprland-final` and branch `archive/hyprland` = old `main` (656c44e)
  - branch `archive/hyprland-develop` = old `develop` (621745e)
- **`main`** is untouched (656c44e). It changes only through a `release/*` pull request the owner approves.
- **Other remote branches** are left as they were: `Fedora-42/43`, `v2.3.0-beta`, `v1.0.0-alpha-fedora-server-deprecated`, `tech-drew-patch-1/2`.
- **Protection:** `main` and `develop` are protected for non-admins only. The owner's SSH key can push to `develop` directly.

## 2. Completed milestones

### M0 - done and verified 2026-12-07

- Hyprland work backed up (tag + 2 archive branches); `develop` synced with `main` (merge 71ac366).
- Test VM tooling: `tests/vm/vm.sh`, `tests/vm/kickstart.ks.in`, `tests/vm/README.md`.
- Test VM `level-up-test`: Fedora Server 45, 8 vCPU, 12 GB RAM, 40 GB, LVM+XFS, BIOS, virtio-vga with 2 heads, SPICE. Test user `lvtest` (SSH key only, passwordless sudo, test only). Only repos: fedora, updates, fedora-cisco-openh264.

### M1 - Unified Theme Manager, done and verified 2026-12-07

| Item | Where / evidence |
|---|---|
| Design note and contract | `docs/theme-manager.md` |
| 3 themes | `themes/level-up/` (the old purple look), `themes/midnight/` (dark), `themes/daylight/` (light) |
| Command | `theme-manager/bin/level-up-theme` (`apply [--no-reload] <name>`, `list`, `current`). Bash + sed. Exit 0 done, 1 error (nothing changed), 2 applied but an app did not reload |
| 8 adapters | `theme-manager/adapters/<app>/` (template + `reload.sh`): Sway, Waybar, Fuzzel, swaylock, Mako, GTK (Thunar), Alacritty, btop |
| Tests | `tests/theme-manager/` (`run.sh` unit + golden files, `live.sh` headless Sway, `run-in-vm.sh`). From snapshot `m1-apps`: 41/41 unit, 37/37 live. Also level-up→midnight, midnight→daylight, daylight→level-up pass. ShellCheck clean |
| Screenshots | `projects/level-up/evidence/m1/` in the notes workspace |

What changes live on `apply`: Sway (borders, titles, wallpaper), Waybar, Mako, Alacritty, btop and Thunar, in the same process. Fuzzel and swaylock pick it up the next time they open. GTK 4 is written but not checked yet (no GTK 4 app in M1).

**Still on `develop` from the Hyprland edition:** `configs/hypr/`, `configs/alacritty/`, `configs/waybar/`, `configs/wofi/`, `configs/fastfetch/`, the old `install.sh`, `INSTALL.md`, `scripts/`, and a Hyprland `README.md`. M2 replaces the installer and most configs. Remove each old file in the branch that replaces it, not before.

### VM quick reference

Snapshots: `clean-install` (fresh Fedora Server 45) and `m1-apps` (clean-install + the M1 packages only). The VM is shut off.

```bash
tests/vm/vm.sh revert clean-install   # fresh system (use this for installer tests)
tests/vm/vm.sh start                  # boot and wait for SSH
tests/vm/vm.sh ssh 'cmd'              # run as lvtest (sudo works without a password)
tests/vm/vm.sh snap <name>            # snapshot (shut the VM down first, as for the others)
tests/vm/vm.sh stop
tests/vm/vm.sh view                   # open the screen (needs a graphical session on the host)
tests/theme-manager/run-in-vm.sh      # Theme Manager tests, in the VM
```

## 3. Architectural decisions

### Hard rules

- **Native packages only.** Official Fedora `fedora` and `updates` repos, plus Fedora's default `fedora-cisco-openh264`. No COPR, no RPM Fusion, no third-party RPMs, no Flatpak.
- **Allowed exceptions:**
  - LazyVim (git clone; its plugins download from GitHub on first launch).
  - The Nerd Font *Symbols Only* font from the Nerd Fonts GitHub release, used as a fallback font only.
  - An **optional** NVIDIA driver: the installer enables RPM Fusion only for that install, then disables it. The update path is still open (section 5).
- **No Python** in anything we write. Bash for scripts. The settings app is GJS (GTK4 + libadwaita).
- **Portable:**
  - No hard-coded user names or `/home/...` paths. Use `$HOME`, XDG variables (`${XDG_CONFIG_HOME:-$HOME/.config}`, etc.) and `$(id -un)`.
  - A test must fail if a home path or a user name appears in shipped files (M1's scan in `tests/theme-manager/run.sh` shows how; extend it to the new files).
  - Installs as a normal user with sudo; refuses to run as root.
- **One-line install:**
  ```bash
  curl -fsSL https://raw.githubusercontent.com/tech-drew/level-up/main/setup.sh | bash
  ```
  `setup.sh` installs git, clones to `${XDG_DATA_HOME:-$HOME/.local/share}/level-up`, then runs `install.sh` (bash modules, idempotent, logs under `~/.local/state/level-up/`). `LEVEL_UP_REF` picks a branch or tag for testing.
- **Testing is VM-only.** The developer's laptop (Fedora 45, Hyprland, RTX 3080 Ti) is the daily driver and is never a test device. Its CPU, GPU and RAM may be used for compute (VMs, builds). Anything that needs real hardware is reported as unverified.
- **Target:** Fedora Server 45, x86_64.

### Git

- **GitFlow:** `feature/*` from `develop`, merged back with `git merge --no-ff` and pushed (no pull request needed). `release/*` → `main` only by a GitHub pull request the owner approves. Commit nothing directly to `main`.
- **Conventional Commits:** `<type>(<scope>): <description>`, imperative mood, first line ≤ 72 characters. Types: feat, fix, docs, style, refactor, test, chore.
- **Commit trailer:** end commit messages with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- **CHANGELOG.md:** keep the repo's existing style (`## date time - title`, then `### Added:` / `### Updated:` / `### Removed:`). Add an entry per merged feature.
- **Versions:** the Sway edition is `v3.0.0` (alpha/beta tags along the way).
- `git merge -F -` does not read stdin; write the merge message to a file and use `-F <file>`.

### Unified Theme Manager (built in M1) - what M2 must do with it

- **Contract:** `docs/theme-manager.md`. Generated files live in `${XDG_CONFIG_HOME:-$HOME/.config}/level-up/theme/`. Shipped themes in `themes/<name>/`; your own in `~/.config/level-up/themes/<name>/`.
- **The installer must:**
  - Add the one wiring line per app from the "Wiring an app" table (Sway `include`, Waybar `@import`, Fuzzel and Mako `include=`, swaylock `-C`, GTK 4 `@import`, Alacritty `import`, btop theme link + `color_theme`).
  - Link `~/.local/bin/level-up-theme` to `theme-manager/bin/level-up-theme`.
  - Install what the theme manager needs besides the apps and fonts: `dconf`, `gsettings-desktop-schemas`, `swaybg`, `mesa-dri-drivers`.
  - Run `level-up-theme apply --no-reload level-up` as the user (nothing is running during install).
- **Base configs must not set colors or fonts**, or they override the theme. Layout (gaps, sizes, padding, positions) stays in the base configs.
- Waybar on Sway marks the current workspace with `.focused` (not Hyprland's `.active`).
- Fastfetch, the screen-capture picker and the settings app read `~/.config/level-up/theme/palette.conf` as data (`key=value`, sorted). Parse it; don't `source` it.
- GTK 3 uses two theme slots, `Level-Up-A`/`Level-Up-B`, switched on each apply (D-012). Files are swapped in one by one, not as a folder (D-011).

### Fedora 45 package facts (from M1, in the VM)

- Versions: sway 1.12, waybar 0.16.0, fuzzel 1.15.0, mako 1.11.0, swaylock 1.8.6, Thunar 4.20.10, alacritty 0.17.0, btop 1.4.7, fontawesome-7-free-fonts 7.3.1. Full list in the notes workspace `INVENTORY.md`.
- M1 installed with `--setopt=install_weak_deps=False` and an explicit package list; all 8 apps worked. Decide explicitly whether the installer pulls weak dependencies, and check every package name with `dnf info` in the VM before using it (for example `greetd`, `tuigreet`, `zsh-autosuggestions`, `zsh-syntax-highlighting`).
- Over SSH, `sway -C` needs `WLR_BACKENDS=headless WLR_RENDERER=pixman` (Sway 1.12 opens a seat first).
- A headless Sway for automated checks: `systemd-run --user` with `WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1`, `grim` for screenshots (see `tests/theme-manager/live.sh`).

### Other settled choices (M2 and later)

- **Login:** greetd + tuigreet.
- **Launcher:** Fuzzel.
- **Notifications:** Mako, with low-battery alerts.
- **Polkit agent:** lxqt-policykit.
- **Lock and idle:** swaylock + swayidle.
- **Wallpaper:** swaybg (Sway's `output * bg`, set by the theme).
- **Displays:** kanshi for profiles. Duplicate mode uses `wl-mirror` (Sway can't mirror natively).
- **Default apps:** Firefox (default browser), Thunar, Mousepad, gnome-calculator, gnome-calendar, mediawriter, VLC, GIMP, OBS, LibreOffice.
- **Terminal tools:** Alacritty, which opens with a themed Fastfetch; Zsh with autosuggestions and syntax highlighting; Tmux; Neovim + LazyVim; btop; wl-clipboard.
- **Screen capture** (M3; Zoom must be able to share one chosen screen): `xdg-desktop-portal` + `xdg-desktop-portal-wlr` + `xdg-desktop-portal-gtk` + PipeWire/WirePlumber, a `portals.conf`, Sway startup exports `WAYLAND_DISPLAY`, `XDG_CURRENT_DESKTOP=sway` and `SWAYSOCK` to D-Bus/systemd, a Fuzzel output chooser. Zoom's desktop app is unconfirmed on wlroots; the Firefox web client is the fallback.
- **Backups:** restic for `/home` + `/etc` on a systemd timer.
- **Updates:** `dnf5-plugin-automatic` with a toggle.
- **Settings app:** GJS GTK4/libadwaita. Power profiles, keybindings, displays (duplicate/extend/rotate/workspace per monitor, drag-to-arrange like Windows).
- **Keybindings:** port the Hyprland binds in `configs/hypr/keybindings.conf` where Sway has an equivalent. The scratchpad replaces the special workspace. Drop the virt-manager bind.

## 4. Exact next step - start M2

**Scope (PLAN.md M2):** the one-line installer and the base desktop: Sway with keybindings, Alacritty + Fastfetch, Zsh, Tmux, Neovim + LazyVim, btop, fonts. Everything themed through the Theme Manager.

1. Check the git state matches section 1.
2. Ask the owner to settle the NVIDIA update path (section 5) before writing the NVIDIA part. The rest can go ahead meanwhile.
3. `git -C github/level-up switch -c feature/installer develop`
4. Write a short design note first (`docs/installer.md`): what `setup.sh` checks, the module list and what each installs or writes, how re-runs stay idempotent, logs, `LEVEL_UP_REF`, how to test. Then build:
   - `setup.sh`: checks Fedora Server 45 (`/etc/os-release`), refuses root, asks for sudo once, installs git, clones or updates `${XDG_DATA_HOME:-$HOME/.local/share}/level-up` at `LEVEL_UP_REF`, runs `install.sh`.
   - `install.sh` and its modules (`packages`, `fonts`, `login`, `desktop`, `theme`, `apps` per PLAN.md; the NVIDIA option). Each module safe to re-run; logs in `~/.local/state/level-up/`.
   - Base configs, each with its theme wiring line and no colors or fonts: Sway (keybindings ported), a basic Waybar (full modules are M3), Alacritty (opens with Fastfetch), Fastfetch (colors from `palette.conf`), Zsh, Tmux, Neovim + LazyVim, btop, Mako and Fuzzel wiring.
   - greetd + tuigreet starting Sway.
   - Fonts: Noto Sans Mono, Noto Sans, Font Awesome 7 (native), Nerd Font Symbols Only (GitHub release; check its checksum).
   - Remove the Hyprland files this branch replaces.
   - Tests in `tests/installer/` (plain bash), including the home-path and user-name scan over all new files.
5. **Test in the VM only:**
   - `vm.sh revert clean-install` (not `m1-apps`: the installer must install everything itself).
   - The real one-liner fetches from GitHub. To test unpushed work, let `setup.sh` take a repository override (for example `LEVEL_UP_REPO`) and point it at a `git bundle` copied into the VM. After the merge, run the real one-liner with `LEVEL_UP_REF=develop`.
   - Check: the VM boots to tuigreet and logs into themed Sway (`vm.sh view` or `virsh screenshot`); `dnf repolist` shows only Fedora repos; a second run changes nothing; ShellCheck clean; it also works for a second, differently named test user.
   - When done, shut down and `vm.sh snap m2-desktop`.
6. **Done when (PLAN.md M2):**
   - From `clean-install`, the one-liner runs as a user that is **not** the developer and lands in themed Sway.
   - `dnf repolist` shows only Fedora repos.
   - A second run changes nothing.
   - ShellCheck clean, no hard-coded paths or user names.
   - Docs written, CHANGELOG entry added, `feature/installer` merged into `develop` with `--no-ff` and pushed.
7. **Agents (PLAN.md section 5):** the other Phase 2 parts (Waybar modules + Fuzzel; the GJS settings app; maintenance; Mako, polkit, swaylock/swayidle, Thunar actions and screen capture) may run as Sonnet agents, each in its own worktree and feature branch. They build on M2's base configs, so start them once those exist. One committer reviews and merges.

## 5. Open items

- **NVIDIA updates (settle in M2):** with RPM Fusion disabled after install, the driver never updates, and a later kernel can break it (black screen). Options: keep only the narrow `rpmfusion-nonfree-nvidia-driver` repo enabled, or have Level-Up's update path enable it just for the run. It can't be tested in the VM (no NVIDIA GPU).
- **Real hardware only (report as unverified):** brightness, battery alerts, power profiles, real multi-monitor (also the theme's wallpaper on several outputs), HiDPI, NVIDIA/nouveau, Zoom desktop app screen sharing. The owner will test these.
- **GTK 4 theming** is written but unchecked. Check it when the first GTK 4 app arrives (gnome-calculator or gnome-calendar).
- **CHANGELOG.md** has no entry for the M0 test VM. Add one with the M2 entry if the owner wants it.
- **Open GitHub issues** (#8, #12, #16, #20, #29, #39, #42, #44): don't close or comment without the owner's OK. #42 (Ansible) is declined for now; the installer is bash.
- **Session filing:** in the notes workspace, file each finished task per its `CLAUDE.md` (journal entry, plus CHANGELOG, DECISIONS, INVENTORY, ACCOMPLISHMENTS and memory as they apply), and update `projects/level-up/PLAN.md` milestone status.
- **Context limit:** at about 180k tokens, stop and refresh this file as the notes workspace's `CLAUDE.md` describes.
