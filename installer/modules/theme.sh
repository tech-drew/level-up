# shellcheck shell=bash
# Module "theme": the Theme Manager command, btop's wiring, and the theme itself
# (docs/theme-manager.md). Icons are Papirus with folders in the theme's color,
# built by the theme's icons step (theme-manager/adapters/icons).

mod_theme() {
    ensure_link "$LEVEL_UP_ROOT/theme-manager/bin/level-up-theme" "$LU_BIN/level-up-theme"
    ensure_kv_line "$LU_CONFIG/btop/btop.conf" color_theme 'color_theme = "level-up"'
    ensure_link "../../level-up/theme/btop.theme" "$LU_CONFIG/btop/themes/level-up.theme"
    old_icon_theme
    apply_theme
}

# Versions before 3.2.0 unpacked their own icon theme. Remove it if this installer
# put it there (it has the installer's stamp); the icons step sets the new one.
old_icon_theme() {
    local dir="$LU_DATA/icons/level-up-icon-theme"
    [[ -f "$dir/.level-up-source" ]] || return 0
    rm -rf "$dir"
    changed "removed the old Level-Up icon theme (icons are now Papirus in the theme's colors)"
}

# Apply the current theme (level-up the first time). Files are written without
# reloading anything; then, if a file changed or GTK is not set up yet, apply
# again with reloads, which sets the GTK settings and refreshes running apps.
apply_theme() {
    local cli="$LU_BIN/level-up-theme" theme out n=0 gtk icons rc=0
    theme="$("$cli" current 2>/dev/null || true)"
    [[ -n "$theme" ]] || theme=level-up
    out="$("$cli" apply --no-reload "$theme" 2>&1)" || { log "$out"; die "level-up-theme could not apply '$theme': $out"; }
    log "$out"
    [[ "$out" =~ :\ ([0-9]+)\ file\(s\)\ changed ]] && n="${BASH_REMATCH[1]}"
    if (( n > 0 )); then
        changed "theme '$theme': $n file(s) written"
    else
        ok "theme '$theme' is current"
    fi
    gtk="$(gsettings get org.gnome.desktop.interface gtk-theme 2>/dev/null || true)"
    icons="$(gsettings get org.gnome.desktop.interface icon-theme 2>/dev/null || true)"
    if (( n == 0 )) && [[ "$gtk" == "'Level-Up-A'" || "$gtk" == "'Level-Up-B'" ]] \
        && [[ "$icons" == "'Level-Up-A'" || "$icons" == "'Level-Up-B'" ]]; then
        ok "GTK uses the theme ($gtk, icons $icons)"
        return 0
    fi
    out="$(with_session_bus "$cli" apply "$theme" 2>&1)" || rc=$?
    log "$out"
    case "$rc" in
        0) changed "GTK settings and running apps use theme '$theme'" ;;
        2) changed "GTK settings use theme '$theme'"
           note "a running app did not reload the theme; log out and in again (details in the log)" ;;
        *) die "level-up-theme could not apply '$theme': $out" ;;
    esac
}
