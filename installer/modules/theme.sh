# shellcheck shell=bash
# Module "theme": the Theme Manager command, btop's wiring, the Level-Up icon
# theme, and the theme itself (docs/theme-manager.md).

mod_theme() {
    ensure_link "$LEVEL_UP_ROOT/theme-manager/bin/level-up-theme" "$LU_BIN/level-up-theme"
    ensure_kv_line "$LU_CONFIG/btop/btop.conf" color_theme 'color_theme = "level-up"'
    ensure_link "../../level-up/theme/btop.theme" "$LU_CONFIG/btop/themes/level-up.theme"
    icon_theme
    apply_theme
}

icon_theme() {
    local tarball="$LEVEL_UP_ROOT/themes/level-up-icon-theme.tar.gz"
    local icons="$LU_DATA/icons" dir want stamp tmp
    dir="$icons/level-up-icon-theme"
    stamp="$dir/.level-up-source"
    want="$(hash_of "$tarball")"
    if [[ -f "$stamp" && "$(cat "$stamp")" == "$want" ]]; then
        ok "Level-Up icon theme"
    else
        mkdir -p "$icons"
        tmp="$(mktemp -d "$icons/.lu-XXXXXX")"
        run tar -xzf "$tarball" -C "$tmp"
        [[ -f "$tmp/level-up-icon-theme/index.theme" ]] || die "the icon theme archive has no index.theme"
        printf '%s\n' "$want" > "$tmp/level-up-icon-theme/.level-up-source"
        if [[ -f "$stamp" ]]; then
            rm -rf "$dir"
        elif [[ -e "$dir" ]]; then
            backup_path "$dir"
        fi
        mv "$tmp/level-up-icon-theme" "$dir"
        rm -rf "$tmp"
        changed "installed the Level-Up icon theme in $(pretty "$dir")"
    fi
    gsettings_ensure org.gnome.desktop.interface icon-theme "'level-up-icon-theme'"
}

# Apply the current theme (level-up the first time). Files are written without
# reloading anything; then, if a file changed or GTK is not set up yet, apply
# again with reloads, which sets the GTK settings and refreshes running apps.
apply_theme() {
    local cli="$LU_BIN/level-up-theme" theme out n=0 gtk rc=0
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
    if (( n == 0 )) && [[ "$gtk" == "'Level-Up-A'" || "$gtk" == "'Level-Up-B'" ]]; then
        ok "GTK uses the theme ($gtk)"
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
