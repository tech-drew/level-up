# Session Handoff - Level-Up (Sway Edition)

**Saved:** 2026-12-07, after milestone M0. **Next:** M1, the Unified Theme Manager.
**Resume with:** "Read `docs/SESSION_HANDOFF.md` and resume."

---

## 0. How to resume

1. Read this file top to bottom.
2. Read the plan and decisions. They are kept in the developer's notes workspace (the "Second Brain" folder, outside this repo):
   - `projects/level-up/PLAN.md`: scope, settled answers, milestones, verification, open items.
   - `DECISIONS.md`: D-002 to D-010.
   - `projects/level-up/level-up-v2.pdf`: the original brief and the Project Director operating framework (plan, delegate, verify, report with a completion status).
3. Check the git state matches section 1 (`git -C github/level-up status`, `git log --oneline -5`).
4. Do section 4.

## 1. Active git state

- **Local clone:** `github/level-up/` in the notes workspace. Remote `git@github.com:tech-drew/level-up.git`. SSH already authenticates as `tech-drew`. No `gh` CLI is installed.
- **Current branch:** `develop`, clean, in sync with `origin/develop`.
- **Recent commits on `develop`:**
  - this handoff commit
  - `75f8154` chore(git): merge feature/test-vm into develop
  - `0ad04a8` test(vm): add Fedora Server 45 test VM with snapshots
  - `71ac366` chore(git): merge main into develop before Sway rebuild
- **Backup of the Hyprland edition (do not change):**
  - tag `v2.3-hyprland-final` and branch `archive/hyprland` = old `main` (656c44e)
  - branch `archive/hyprland-develop` = old `develop` (621745e)
- **`main`** is untouched (656c44e). It changes only through a `release/*` pull request the owner approves.
- **Other remote branches** are left as they were: `Fedora-42/43`, `v2.3.0-beta`, `v1.0.0-alpha-fedora-server-deprecated`, `tech-drew-patch-1/2`.
- **Protection:** `main` and `develop` are protected for non-admins only. The owner's SSH key can push to `develop` directly.

## 2. Completed milestones

### M0 - done and verified 2026-12-07

| Item | Evidence |
|---|---|
| Hyprland work backed up (tag + 2 archive branches) | `git ls-remote` shows the tag and branches at the commits above |
| `develop` synced with `main` | Merge 71ac366. Conflicts resolved: `configs/hypr/autostart.conf` (main's `waybar` launch + develop's `nm-applet --indicator`), `configs/waybar/config` (main's tray block) |
| Fedora Server 45 ISO | `~/.local/share/libvirt/images/iso/Fedora-Server-netinst-x86_64-45-1.4.iso`. CHECKSUM signature verified with Fedora 45 key; SHA-256 OK |
| Test VM tooling | `tests/vm/vm.sh`, `tests/vm/kickstart.ks.in`, `tests/vm/README.md` (ShellCheck clean) |
| Test VM `level-up-test` | Fedora Server 45, 8 vCPU, 12 GB RAM, 40 GB, LVM+XFS, BIOS, virtio-vga with 2 heads, SPICE. Test user `lvtest` (SSH key only, passwordless sudo, test only). Only repos: fedora, updates, fedora-cisco-openh264. Snapshot `clean-install`; revert tested. VM is shut off at the `clean-install` state |

Nothing from the Sway edition is written yet. The Hyprland files (`configs/hypr/`, old `install.sh`, `scripts/`) are still on `develop`. Remove them in the feature branch that replaces them, not before.

### VM quick reference

```bash
tests/vm/vm.sh start            # boot and wait for SSH
tests/vm/vm.sh ssh 'cmd'        # run as lvtest (sudo works without a password)
tests/vm/vm.sh snap <name>      # snapshot
tests/vm/vm.sh revert clean-install
tests/vm/vm.sh stop
tests/vm/vm.sh view             # open the screen (needs a graphical session on the host)
```

## 3. Architectural decisions

### Hard rules

- **Native packages only.** Official Fedora `fedora` and `updates` repos, plus Fedora's default `fedora-cisco-openh264`. No COPR, no RPM Fusion, no third-party RPMs, no Flatpak.
- **Allowed exceptions:**
  - LazyVim (git clone; its plugins download from GitHub on first launch).
  - The Nerd Font *Symbols Only* font from the Nerd Fonts GitHub release, used as a fallback font only.
  - An **optional** NVIDIA driver: the installer enables RPM Fusion only for that install, then disables it. The update path is still open (see section 5).
- **No Python** in anything we write. Bash for scripts. The settings app is GJS (GTK4 + libadwaita).
- **Portable:**
  - No hard-coded user names or `/home/...` paths. Use `$HOME`, XDG variables (`${XDG_CONFIG_HOME:-$HOME/.config}`, etc.) and `$(id -un)`.
  - A test must fail if `/home/` or a user name appears in shipped files.
  - Installs as a normal user with sudo; refuses to run as root.
- **One-line install** (built in M2):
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
- **CHANGELOG.md:** keep the repo's existing style. Add an entry per merged feature.
- **Versions:** the Sway edition is `v3.0.0` (alpha/beta tags along the way).

### Unified Theme Manager (M1 design, approved)

- **Palette:**
  - `themes/<name>/palette.conf`, plain `KEY=#rrggbb` lines, about 16 color roles (for example `bg`, `bg_alt`, `fg`, `fg_dim`, `accent`, `accent_alt`, `urgent`, `warn`, `ok`, `border_active`, `border_inactive`, plus `color0..color15` for terminals).
  - Also `wallpaper=`, `font_mono=`, `font_ui=`, and `gtk_scheme=dark|light`.
- **Templates:** one adapter per app under a theme-manager folder (for example `theme-manager/adapters/<app>/`). Each adapter has a template with `{{key}}` placeholders and a reload hook.
- **Renderer:** bash + sed only. Output goes to `${XDG_CONFIG_HOME:-$HOME/.config}/level-up/theme/`. Apps **include** the generated file rather than copying colors:
  - Sway `include`
  - Waybar CSS `@import`
  - Alacritty `general.import`
  - Mako `include=`
  - Fuzzel `include=`
  - swaylock `-C` config
  - btop `color_theme` file
  - GTK3/GTK4 `gtk.css` `@define-color` + `gsettings set org.gnome.desktop.interface color-scheme`
- **Command:** `level-up-theme apply <name>`. It renders into a temp folder, swaps it in atomically, then runs each reload hook:
  - `swaymsg reload`
  - Waybar `SIGUSR2`
  - `makoctl reload`
  - Alacritty reloads by itself
  - btop and GTK: refresh as the apps allow
  - No logout needed. Also `list` and `current`.
- **Targets (8):** Sway, Waybar, Fuzzel, swaylock, Mako, GTK (Thunar), Alacritty, btop. Fastfetch, the screen-capture picker (Fuzzel) and the GJS settings app read the same palette later.
- **Themes to ship:**
  - **Level-Up:** from `configs/alacritty/alacritty-colors.toml`. Background `#1d1d20`, foreground `#dcdcdc`, purple accent `#7b5cff`, VS Code-style ANSI colors. Also match `configs/waybar/style.css`.
  - One dark theme and one light theme.
- **Fonts (match the old project):**
  - Noto Sans Mono: terminal, bar, launcher.
  - Noto Sans: UI and lock-screen clock.
  - Font Awesome: bar icons. Fedora 45 ships **Font Awesome 7**, family "Font Awesome 7 Free".
  - Nerd Font Symbols Only: fallback.
  - Packages: `google-noto-sans-mono-fonts`, `google-noto-sans-fonts`, `fontawesome-7-free-fonts`.
- **Tests:**
  - Golden-file test per adapter.
  - `sway -C` validates generated Sway config.
  - Applying the same theme twice gives byte-identical output.
  - ShellCheck clean.
  - The hard-coded path scan.

### Other settled choices (used in later milestones)

- **Login:** greetd + tuigreet.
- **Launcher:** Fuzzel.
- **Notifications:** Mako, with low-battery alerts.
- **Polkit agent:** lxqt-policykit.
- **Lock and idle:** swaylock + swayidle.
- **Wallpaper:** swaybg.
- **Displays:** kanshi for profiles. Duplicate mode uses `wl-mirror` (Sway can't mirror natively).
- **Default apps:**
  - Firefox (default browser)
  - Thunar
  - Mousepad
  - gnome-calculator
  - gnome-calendar
  - mediawriter
  - VLC, GIMP, OBS
  - LibreOffice
- **Terminal tools:**
  - Alacritty, which opens with a themed Fastfetch
  - Zsh with autosuggestions and syntax highlighting
  - Tmux
  - Neovim + LazyVim
  - btop
  - wl-clipboard
- **Screen capture** (Zoom must be able to share one chosen screen):
  - Packages: `xdg-desktop-portal` + `xdg-desktop-portal-wlr` + `xdg-desktop-portal-gtk` + PipeWire/WirePlumber.
  - A `portals.conf` (wlr handles ScreenCast and Screenshot).
  - Sway startup exports `WAYLAND_DISPLAY`, `XDG_CURRENT_DESKTOP=sway` and `SWAYSOCK` to D-Bus/systemd.
  - A Fuzzel output chooser.
  - Zoom's desktop app is unconfirmed on wlroots; the Firefox web client is the fallback.
- **Backups:** restic for `/home` + `/etc` on a systemd timer.
- **Updates:** `dnf5-plugin-automatic` with a toggle.
- **Settings app:** GJS GTK4/libadwaita. Covers power profiles, keybindings, and displays (duplicate/extend/rotate/workspace per monitor, drag-to-arrange like Windows).
- **Keybindings:** port the Hyprland binds in `configs/hypr/keybindings.conf` where Sway has an equivalent. The scratchpad replaces the special workspace. Drop the virt-manager bind.

## 4. Exact next step - start M1

1. `git -C github/level-up switch -c feature/theme-manager develop`
2. Read `configs/alacritty/alacritty-colors.toml`, `configs/waybar/style.css`, `configs/wofi/style.css` and `configs/hypr/looknfeel.conf` to define the Level-Up palette roles.
3. Write a short design note first (`docs/theme-manager.md`): palette keys, adapter layout, output paths, reload hooks, CLI. Then build:
   - palette format and the 3 themes
   - renderer and the `level-up-theme` CLI
   - the 8 adapters
   - tests (`tests/theme-manager/`, plain bash, no frameworks needing Python)
4. **Test in the VM:**
   - `vm.sh revert clean-install`, `vm.sh start`.
   - Install only the packages M1 needs with `sudo dnf install` over SSH: sway, waybar, fuzzel, mako, swaylock, Thunar, alacritty, btop, the fonts, grim.
   - Then `vm.sh snap m1-apps` so later tests start there.
   - Run Sway headless for automated checks: `WLR_BACKENDS=headless WLR_RENDERER=pixman sway` over SSH, with `grim` for screenshots.
   - For a real-screen check, use a test-only tty1 autologin for `lvtest` inside the VM.
5. **Done when:**
   - All tests pass.
   - One `level-up-theme apply <name>` visibly changes all 8 targets in the VM with no logout (before/after screenshots).
   - ShellCheck clean, no hard-coded paths.
   - Docs written.
   - Merged into `develop` with a CHANGELOG entry.
6. **Agents:** M1 is the shared contract, so build its core yourself (Opus). Optional: a Haiku agent for bulk checks (package names, lint). Phase 2 agents (Sonnet, one worktree and feature branch each) start only after M1 is merged.

## 5. Open items

- **NVIDIA updates (settle by M2):** with RPM Fusion disabled after install, the driver never updates, and a later kernel can break it (black screen). Options: keep only the narrow `rpmfusion-nonfree-nvidia-driver` repo enabled, or have Level-Up's update path enable it just for the run. It can't be tested in the VM (no NVIDIA GPU).
- **Real-hardware only (report as unverified):** brightness, battery alerts, power profiles, real multi-monitor, NVIDIA/nouveau, Zoom desktop app screen sharing. The owner will test these.
- **Open GitHub issues** (#8, #12, #16, #20, #29, #39, #42, #44): don't close or comment without the owner's OK. #42 (Ansible) is declined for now; the installer is bash.
- **Session filing:** in the notes workspace, file each finished task per its `CLAUDE.md` (journal entry, plus CHANGELOG, DECISIONS, INVENTORY, ACCOMPLISHMENTS and memory as they apply), and update `projects/level-up/PLAN.md` milestone status.
