# shellcheck shell=bash
# Module "login": greetd + tuigreet as the login screen, starting level-up-session.

LU_PKGS_LOGIN=(greetd greetd-selinux tuigreet)

mod_login() {
    local conf=/etc/greetd/config.toml dm
    pkg_install "${LU_PKGS_LOGIN[@]}"

    # Keep Fedora's original greetd config once, before replacing it.
    if [[ -f "$conf" && ! -e "$conf.fedora" ]] && ! cmp -s "$LEVEL_UP_ROOT/system/greetd/config.toml" "$conf"; then
        run sudo cp -p "$conf" "$conf.fedora"
        changed "kept Fedora's greetd config as $conf.fedora"
    fi
    sudo_install_file "$LEVEL_UP_ROOT/system/greetd/config.toml" "$conf" 644
    sudo_install_file "$LEVEL_UP_ROOT/system/level-up-session" /usr/local/bin/level-up-session 755

    # tuigreet remembers the last user name here.
    if [[ "$(stat -c '%U' /var/cache/tuigreet 2>/dev/null)" != greetd ]]; then
        run sudo install -d -o greetd -g greetd -m 755 /var/cache/tuigreet
        command -v restorecon >/dev/null 2>&1 && run sudo restorecon -R /var/cache/tuigreet
        changed "added /var/cache/tuigreet"
    else
        ok "/var/cache/tuigreet"
    fi

    # greetd is the display manager (its unit has Alias=display-manager.service).
    dm="$(readlink /etc/systemd/system/display-manager.service 2>/dev/null || true)"
    if [[ "$dm" == */greetd.service ]]; then
        ok "greetd is the login screen"
    else
        [[ -n "$dm" ]] && note "the login screen was $(basename "$dm"); it is now greetd"
        run sudo systemctl enable --force greetd.service
        changed "enabled greetd"
    fi

    if [[ "$(systemctl get-default)" == graphical.target ]]; then
        ok "boots to graphical.target"
    else
        run sudo systemctl set-default graphical.target
        changed "boot to the login screen (graphical.target)"
    fi
}
