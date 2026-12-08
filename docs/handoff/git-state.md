# Git state (2026-12-08, after the v3.0.0 release)

- **Remote:** `git@github.com:tech-drew/level-up.git`. SSH authenticates as `tech-drew`. No `gh` CLI.
- **Shared checkout:** `github/level-up/` in the notes workspace, still on `feature/installer` (merged). Other sessions may use it, so don't switch branches there. Work in your own worktree: `git -C github/level-up worktree add -b feature/<name> <path> origin/develop`, with `<path>` under `.scratch/level-up-v2/`. Its working copy of `docs/` is old; read current files with `git show origin/develop:<file>`.
- **`develop`:** pushed. All of M0 to M5 (M3 merge dea011d; M4 merge 47b7a7b; M5 merge: `feature/maintenance`). History: `git log --oneline --first-parent origin/develop` (one line per merge).
- **Merging:** in a temporary worktree of `develop`: `git merge --no-ff -F <msgfile> feature/<name>`, then `git push origin develop`, then `git worktree remove <path>`.
- **`main`:** v3.0.0, merged from `release/v3.0.0` by pull request #46 (4dba39e). Changes only through a `release/*` pull request the owner merges. `gh` works on the laptop (signed in as the owner). It changes only through a `release/*` pull request the owner approves (M6).
- **Protection:** `main` and `develop` are protected for non-admins only. The owner's SSH key can push to `develop` directly.
- **Backups of the Hyprland edition (do not change):** tag `v2.3-hyprland-final` and branch `archive/hyprland` = old `main` (656c44e); branch `archive/hyprland-develop` = old `develop` (621745e).
- **Local leftovers, merged, never pushed, safe to delete:** branches `feature/installer`, `feature/nvidia`, `feature/theme-manager`, `feature/desktop-polish`, `feature/settings-app`, `feature/maintenance`; worktrees `.scratch/level-up-v2/m3`, `m4` and `m5`.
