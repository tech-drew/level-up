# shellcheck shell=bash
# Module "desktop": the base configs (layout only; colors and fonts come from the
# theme), Zsh as the login shell, LazyVim, and the Level-Up commands in ~/.local/bin
# (Fastfetch colors, power menu, window switcher, screen-share picker, low-battery
# alerts, screenshots, the settings app and its Duplicate helper).

LU_LAZYVIM_REPO="https://github.com/LazyVim/starter"

mod_desktop() {
    local c="$LEVEL_UP_ROOT/configs" b before keys_changed
    install_file "$c/sway/config" "$LU_CONFIG/sway/config"
    before=$LU_CHANGES
    install_file "$c/sway/keybindings.conf" "$LU_CONFIG/sway/keybindings.conf"
    keys_changed=$(( LU_CHANGES > before ))
    ensure_dir "$LU_CONFIG/sway/config.d"
    # An old Waybar "config" file would be read instead of config.jsonc.
    if [[ -e "$LU_CONFIG/waybar/config" ]]; then
        backup_path "$LU_CONFIG/waybar/config"
        changed "moved your old $(pretty "$LU_CONFIG/waybar/config") to $(pretty "$LU_BACKUP")"
    fi
    install_file "$c/waybar/config.jsonc" "$LU_CONFIG/waybar/config.jsonc"
    install_file "$c/waybar/style.css" "$LU_CONFIG/waybar/style.css"
    install_file "$c/fuzzel/fuzzel.ini" "$LU_CONFIG/fuzzel/fuzzel.ini"
    install_file "$c/mako/config" "$LU_CONFIG/mako/config"
    install_file "$c/kanshi/config" "$LU_CONFIG/kanshi/config"
    # The settings app's files: a first copy only; after that they are the app's.
    seed_file "$c/level-up-settings/swayidle.conf" "$LU_CONFIG/level-up/settings/swayidle.conf"
    seed_file "$c/level-up-settings/kanshi.conf" "$LU_CONFIG/level-up/settings/kanshi.conf"
    install_file "$c/applications/org.levelup.Settings.desktop" "$LU_DATA/applications/org.levelup.Settings.desktop"
    install_file "$c/xdg-desktop-portal-wlr/config" "$LU_CONFIG/xdg-desktop-portal-wlr/config"
    install_file "$c/Thunar/uca.xml" "$LU_CONFIG/Thunar/uca.xml"
    install_file "$c/alacritty/alacritty.toml" "$LU_CONFIG/alacritty/alacritty.toml"
    install_file "$c/gtk-4.0/gtk.css" "$LU_CONFIG/gtk-4.0/gtk.css"
    install_file "$c/fastfetch/config.jsonc" "$LU_CONFIG/fastfetch/config.jsonc"
    install_file "$c/tmux/tmux.conf" "$LU_CONFIG/tmux/tmux.conf"
    install_file "$c/zsh/zshrc" "$HOME/.zshrc"
    # Sway starts this target, so systemd knows the desktop runs (the portals need it).
    before=$LU_CHANGES
    install_file "$c/systemd/user/level-up-session.target" "$LU_CONFIG/systemd/user/level-up-session.target"
    if (( LU_CHANGES > before )); then
        # Tell a running systemd user manager; without one it reads the file at the next login.
        systemctl --user daemon-reload >> "$LU_LOG" 2>&1 || true
    fi
    for b in level-up-fastfetch level-up-power-menu level-up-windows level-up-screen-chooser level-up-background \
        level-up-battery-watch level-up-screenshot level-up-settings level-up-mirror; do
        ensure_link "$LEVEL_UP_ROOT/bin/$b" "$LU_BIN/$b"
    done
    # Changed keys whose Level-Up key is gone would be a Sway config error.
    if (( keys_changed )) && [[ -f "$LU_CONFIG/level-up/settings/settings.json" ]]; then
        run "$LU_BIN/level-up-settings" keys refresh
    fi
    login_shell_zsh
    lazyvim
    user_dirs
}

login_shell_zsh() {
    local me shell
    me="$(id -un)"
    shell="$(getent passwd "$me" | cut -d: -f7)"
    if [[ "$shell" == /usr/bin/zsh || "$shell" == /bin/zsh ]]; then
        ok "login shell is Zsh"
        return 0
    fi
    run sudo usermod --shell /usr/bin/zsh "$me"
    changed "your login shell is now Zsh (was ${shell:-unknown}; from your next login)"
}

# LazyVim starter in ~/.config/nvim. Its plugins download the first time nvim opens.
lazyvim() {
    local dir="$LU_CONFIG/nvim" tmp d
    if [[ "$(manifest_get "$dir/")" == lazyvim-starter && -f "$dir/init.lua" ]]; then
        ok "LazyVim"
        return 0
    fi
    if [[ -e "$dir" || -L "$dir" ]]; then
        backup_path "$dir"
        for d in "$LU_DATA/nvim" "${XDG_STATE_HOME:-$HOME/.local/state}/nvim" "${XDG_CACHE_HOME:-$HOME/.cache}/nvim"; do
            if [[ -e "$d" ]]; then backup_path "$d"; fi
        done
        note "your Neovim setup was moved to $(pretty "$LU_BACKUP") to make room for LazyVim"
    fi
    tmp="$(mktemp -d)"
    run git clone --quiet --depth 1 "$LU_LAZYVIM_REPO" "$tmp/nvim"
    log "    LazyVim starter commit: $(git -C "$tmp/nvim" rev-parse HEAD)"
    rm -rf "$tmp/nvim/.git"
    mkdir -p "$LU_CONFIG"
    mv "$tmp/nvim" "$dir"
    rm -rf "$tmp"
    manifest_set "$dir/" lazyvim-starter
    changed "added LazyVim in $(pretty "$dir") (plugins download the first time you open nvim)"
}

# Documents, Downloads, Pictures, ... (xdg-user-dirs)
user_dirs() {
    if [[ -f "$LU_CONFIG/user-dirs.dirs" ]]; then
        ok "your folders (user-dirs.dirs)"
        return 0
    fi
    run xdg-user-dirs-update
    changed "added your folders (Documents, Downloads, Pictures, ...)"
}
