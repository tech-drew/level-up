# Level-Up

**Level-Up** is a themed **Sway** desktop built on a minimal **Fedora Server 45**, using only Fedora's own repositories. One command installs it, and one click (Level-Up Settings > Appearance) or one command (`level-up-theme apply <name>`) changes the colors of the whole desktop, from nine themes; you can pick your own wallpaper and lock-screen picture too. It comes with **Waybar**, **Fuzzel** menus, **Mako** notifications with low-battery alerts, a themed lock screen, screen sharing for Zoom, web calls and OBS, **Alacritty** with **Fastfetch**, **Zsh**, **Tmux**, **Neovim** with **LazyVim**, **btop** and a set of everyday apps.

> **Version 3.0.0 is the Sway edition** for Fedora Server 45. The older Hyprland edition for Fedora KDE Plasma is kept in the `archive/hyprland` branch and the `v2.3-hyprland-final` tag.

> Linux is about making your computer work for you.  
> This configuration is meant to be a starting point, not a final product. Feel free to try it out, tweak it, and make Level-Up your own.

---

## Project Status: Work in Progress / Maintained for Personal Use

This project is maintained for personal use and evolves as I continue learning. Features may change, and feedback is welcome.

I began learning Linux in June 2025, and this project serves as a hands-on way to build my skills. Prior to this, I had no experience with GitHub, scripting, or programming.

Level-Up is fully functional and used as my daily driver, meeting my personal needs. While it may never be considered “complete,” I am satisfied with its current state.

### Known Limitations

- Screen sharing works with web calls in Firefox (including Zoom's web client) and OBS, tested in a virtual machine with two screens. Zoom's desktop app is not tested yet ([docs/screen-sharing.md](docs/screen-sharing.md)).
- Real hardware (laptop brightness, battery alerts, Bluetooth, Wi-Fi, suspend, several monitors, NVIDIA) is not fully tested yet. The optional NVIDIA driver install is not tested on a real NVIDIA card.
- Power modes (Level-Up Settings) were tested only in a virtual machine, where the computer offers no power controls; their effect on a real laptop is not checked yet.
- Backups were tested in a virtual machine with a folder on the same disk; backing up to a real USB drive is not tested yet. Automatic updates were tested with a check-only run.

Overall, the system is stable, reliable, and suitable for everyday use.

Updates will be limited while I focus on other projects, though development may resume in the future.

---

## Project Screenshots

Screenshots from the test virtual machine, in the Level-Up theme unless noted:

![The desktop](project-screenshots/sway-desktop.png)  
_The desktop: the menu and the clock on the left, the workspaces in the middle, the tray, network, sound and battery on the right._

![Alacritty and Thunar](project-screenshots/sway-terminal-files.png)  
_Alacritty with Fastfetch next to the Thunar file manager, tiled side by side._

![btop](project-screenshots/sway-btop.png)  
_btop in the theme's colors (Super+Escape)._

![Fuzzel](project-screenshots/sway-launcher.png)  
_The Fuzzel app launcher (Super+S)._

![Appearance](project-screenshots/sway-settings-appearance.png)  
_Level-Up Settings > Appearance: nine themes, and your own wallpaper and lock-screen picture._

![Four themes](project-screenshots/sway-themes.webp)  
_The same apps in Nord, Gruvbox Dark, Catppuccin Mocha and Solarized Light._

![Displays](project-screenshots/sway-settings-displays.png)  
_Displays: drag the screens into place; after Apply, Level-Up asks whether to keep the change and goes back by itself after 15 seconds._

![Maintenance](project-screenshots/sway-settings-maintenance.png)  
_Maintenance: automatic updates and daily backups of /home and /etc._

Screenshots of the earlier Hyprland edition are in the `archive/hyprland` branch.

---

## Installation

Before proceeding with the installation, please **read the [Compatibility and Security Disclaimer](docs/compatibility-and-security-disclaimer.md)** to ensure that your system meets the necessary requirements and to be aware of any potential issues.

Once you've reviewed the disclaimer, install Fedora Server 45, then run:

```bash
curl -fsSL https://raw.githubusercontent.com/tech-drew/level-up/main/setup.sh | bash
```

The full steps are in [INSTALL.md](INSTALL.md); how the installer works is in [docs/installer.md](docs/installer.md).

---

## Project Workflow Overview

Level-Up uses a **GitFlow-inspired workflow** to organize development and maintain historical snapshots.  
**Note:** This workflow is for informational purposes only; contributions via pull requests are not being accepted at this time.

### Branch Structure

| Branch Type          | Description                                                                                   | Example                                      |
|----------------------|-----------------------------------------------------------------------------------------------|----------------------------------------------|
| **`main`**            | Stable snapshot branch containing the full project history. Only updated when creating snapshots or applying hotfixes. | `v2.3-beta`                                  |
| **`develop`**         | Active development branch where ongoing changes, experiments, and preparations for future snapshots occur. |                                              |
| **`feature/*`**       | Short-lived branches for new features. Branched off `develop`.                                | `feature/new-workspace-keybindings`          |
| **`issue/*`**         | Short-lived branches for resolving specific issues or bugs. Branched off `develop`.           | `issue/42-fix-waybar-logs`                   |
| **`release/*`** (optional) | Branches used to stabilize upcoming snapshots before merging into `main`.                    | `release/v2.3`                               |
| **`hotfix/*`**        | Branches for urgent fixes applied to `main` and merged back into `develop`.                   | `hotfix/fix-waybar-logs`                     |

### How It Works:

1. **Main** contains the stable snapshot of the project (e.g., `v2.3-beta`).  
   It is the production-ready branch and is only updated when creating stable snapshots or applying hotfixes.
   
2. **Develop** is where active development takes place.  
   It serves as the integration branch for features, bug fixes, and experiments.  
   **Branches created off `develop`** include:
   - **Feature branches** for new features.
   - **Issue branches** for bug fixes or small updates.

3. **Feature branches** are created off `develop` for new features and merged back into `develop` once the feature is complete.  
   Example: `feature/new-workspace-keybindings`

4. **Issue branches** are created off `develop` to work on bug fixes or small updates and are merged back into `develop`.  
   Example: `issue/42-fix-waybar-logs`

5. **Release branches** (optional) are used to stabilize the project before a snapshot or release.  
   These branches are created off `develop` and, once stabilized, are merged into both `develop` and `main`.  
   Example: `release/v2.3`

6. **Hotfix branches** are created off `main` to fix urgent issues in production and are merged back into both `main` and `develop` after the fix.  
   Example: `hotfix/fix-waybar-logs`

By following this branching structure, you can easily manage the flow of code from development to stable snapshots while keeping everything organized.

## Commit Message Best Practices

To maintain a clear, organized project history, follow these guidelines for commit messages. Commit types **do not have to match branch names**: branches indicate **where work happens**, commits indicate **what type of change** was made.

### Recommended Format

`<type>(<scope>): <short description>`

- **`type`** – Kind of change:
  - `feat` – New feature
  - `fix` – Bug fix
  - `docs` – Documentation changes
  - `style` – Formatting or style changes
  - `refactor` – Code changes that do not add features or fix bugs
  - `test` – Adding or updating tests
  - `chore` – Maintenance tasks

- **`scope`** – Optional; the project section affected (e.g., `sway`, `waybar`, `installer`)  
- **`short description`** – A concise, imperative mood description of the change (e.g., “Add support for Waybar modules”)

### Examples

- `feat(sway): add new workspace navigation keybindings`  
- `fix(issue/42): resolve Waybar log display bug`  
- `docs(README): update installation instructions for Fedora 43`  
- `refactor(alacritty): simplify color scheme configuration`  
- `chore: update dependencies to latest versions`

### Guidelines

1. Keep the first line ≤ 72 characters.  
2. Use **imperative mood** (“Fix bug” not “Fixed bug”).  
3. Reference issues when applicable (e.g., `fix(issue/42)`).  
4. Make **one logical change per commit**; avoid mixing unrelated changes.  
5. Use a blank line before a longer description if needed.

Following these best practices keeps the project history **organized, readable, and easy to track**, especially when working across multiple branches (`feature/*`, `issue/*`, `release/*`, `hotfix/*`) and snapshots (`develop` → `main`).

---

## Documentation

Optional guides and resources are available in the [docs](docs/) folder, including:
- [Compatibility and Security Disclaimer](docs/compatibility-and-security-disclaimer.md) – Disclaimer regarding compatibility and security considerations.
- [INSTALL](INSTALL.md) – Installation instructions for setting up the project.
- [CHANGELOG](CHANGELOG.md) – Project version history and updates.
- [Branches Overview](docs/branches.md) – Overview of branches, including their purposes, changes, and related issues.
- [Releasing](docs/releasing.md) – How a version reaches `main` (release branch, VM tests, pull request).
- [Logging Locations and Troubleshooting](docs/logging-locations-and-troubleshooting.md) – Where the installer and Sway write their logs, and troubleshooting tips.
- [Installer](docs/installer.md) – How the one-line install works.
- [Keybindings](docs/keybindings.md) – All the keys.
- [Desktop](docs/desktop.md) – The bar, menus, notifications, lock, screenshots and screen sharing.
- [Settings](docs/settings-app.md) – Level-Up Settings (Super+I): displays, keyboard shortcuts, power, updates and backups.
- [Maintenance](docs/maintenance.md) – automatic updates (dnf5-automatic) and daily backups of /home and /etc (restic), and how to restore.
- [Screen Sharing](docs/screen-sharing.md) – Zoom, web calls and OBS.
- [Theme Manager](docs/theme-manager.md) – How themes work.
- [Post-Install Resources](docs/post-install-resources.md) – Optional tools, drivers, and tweaks.
- [Fedora KDE Plasma SSH Setup](docs/fedora-kde-plasma-ssh-setup.md) – Optional SSH configuration tips (written for the Hyprland edition).
- [Github Private Repo Access Setup](docs/github-private-repo-access-setup.md) – Optional setup guide for private repo access.
- [Linux Boot Time Optimizations](docs/linux-boot-time-optimizations.md) – Tips for faster boot times.
- [VPN Private Internet Access Setup](docs/vpn-private-internet-access-setup.md) – Optional VPN configuration guide (written for the Hyprland edition).
- [Acknowledgments](docs/acknowledgments.md) – Credits for referenced open-source projects.

---

## Feedback & Suggestions

---

This project is part of my ongoing journey to learn Linux. I welcome constructive feedback, ideas, and suggestions that can help me improve and refine **Level-Up**.

At this time, I’m not accepting direct code contributions or pull requests. I want this project to reflect my personal growth over time, so code changes from others will be rejected. However, I truly appreciate hearing different perspectives and learning from community input.

If you’d like to share feedback or suggestions, please use the **Discussions tab**:

- Leave a comment or suggestion in the [Discussions tab](https://github.com/Always-Growing/level-up/discussions/31) to share your thoughts, ideas, or recommendations.

If you're reporting a problem or bug, please open an **Issue**:

- Open an [issue](../../issues) for any bugs, errors, or technical problems that need attention.

Thank you for being part of this journey

---

## Licensing

---

**Level-Up** is licensed under the **Level-Up License**, which grants you the freedom to use, modify, and distribute the project. However, certain conditions must be met for redistribution and modification. Please refer to the full **Level-Up License** in the [Level-Up License](licenses/level-up-license.txt) file for the complete terms.

This project also incorporates third-party software with their respective licenses. Please refer to the [licenses/](licenses) directory for the licenses of third-party software used in this project.

For more details on the Level-Up License, please see the full [Level-Up License](licenses/level-up-license.txt) file.

---

If you believe any licensing is missed or not properly acknowledged in this project, please reach out to me directly so I can update the licensing to remedy any issues. Your help in ensuring proper licensing is greatly appreciated.

---

### Icon Theme

The **Level-Up Icon Theme** (purple variant of Breeze Dark) included in this project is a derivative work of the **Breeze Dark Icon Theme** by the KDE Community.

- Original Breeze Dark Icon Theme: © KDE Community, licensed under the **GPL v2 or later**.
- Level-Up modifications: © Always-Growing / 2025, licensed under the **GPL v3**.

The full license for the Level-Up Icon Theme can be found in the [Level-Up-Icon-Theme-LICENSE](licenses/level-up-icon-theme.txt) file.

