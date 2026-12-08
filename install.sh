#!/usr/bin/env bash
# Level-Up installer: turns Fedora Server 45 into the Level-Up Sway desktop.
# Usually started by setup.sh (the one-line install). Safe to run again at any time.
# Design: docs/installer.md
#
# Usage: install.sh [--only <module,...>] [--list] [--help]
#   --only    run just these modules, in the usual order
#   --list    print the modules in order and stop
#
# Settings: LEVEL_UP_YES=1 (do not ask to continue), LEVEL_UP_NVIDIA=yes|no
set -Eeuo pipefail

LEVEL_UP_ROOT="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
export LEVEL_UP_ROOT
# shellcheck source=installer/lib.sh
source "$LEVEL_UP_ROOT/installer/lib.sh"

MODULES=(packages fonts login desktop theme apps maintenance nvidia)

usage() { sed -n '2,10p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }

main() {
    local only="" m selected=() rev
    while (( $# )); do
        case "$1" in
            --only) only="${2:?--only needs a module list}"; shift 2 ;;
            --list) printf '%s\n' "${MODULES[@]}"; return 0 ;;
            -h|--help) usage; return 0 ;;
            *) usage >&2; die "unknown option: $1" ;;
        esac
    done
    for m in "${MODULES[@]}"; do
        if [[ -z "$only" || ",$only," == *",$m,"* ]]; then selected+=("$m"); fi
    done
    if [[ -n "$only" ]]; then
        for m in ${only//,/ }; do
            [[ " ${MODULES[*]} " == *" $m "* ]] || die "no module '$m' (see --list)"
        done
    fi

    check_not_root
    check_os
    confirm

    mkdir -p "$LU_STATE"
    LU_LOG="$LU_STATE/install-$LU_RUN_ID.log"
    : > "$LU_LOG"
    prune_logs
    rev="$(git -C "$LEVEL_UP_ROOT" describe --always --dirty 2>/dev/null || echo unknown)"
    say "Level-Up installer ($rev), as $(id -un)"
    say "Log: $(pretty "$LU_LOG")"

    trap 'on_error $LINENO "$BASH_COMMAND"' ERR
    trap sudo_stop EXIT

    for m in "${selected[@]}"; do
        # shellcheck source=/dev/null
        source "$LEVEL_UP_ROOT/installer/modules/$m.sh"
    done
    # Questions first (a module may define ask_<name>), so the rest runs unattended.
    for m in "${selected[@]}"; do
        if declare -F "ask_$m" >/dev/null; then "ask_$m"; fi
    done
    sudo_start

    for m in "${selected[@]}"; do
        header "$m"
        "mod_$m"
    done

    summary
}

# Ask to continue, reading the answer from the terminal (stdin may be a pipe).
confirm() {
    [[ "${LEVEL_UP_YES:-}" == 1 ]] && return 0
    local answer=""
    if ! { exec 3</dev/tty; } 2>/dev/null; then
        die "no terminal to ask on. To install anyway, set LEVEL_UP_YES=1."
    fi
    cat <<'EOF'

Level-Up will set up its Sway desktop on this machine:
  - install Fedora packages (desktop, terminal tools, apps) with sudo
  - make greetd + tuigreet the login screen and boot to it
  - make Zsh your login shell
  - turn on automatic updates (Fedora's dnf5-automatic); backups stay off until
    you turn them on in Level-Up Settings
  - write its configs in ~/.config (any file of yours it replaces is backed up
    to ~/.local/state/level-up/backup/)
Only Fedora's own repositories are used.

EOF
    read -r -u 3 -p "Continue? [y/N] " answer || true
    exec 3<&-
    [[ "$answer" =~ ^[Yy]([Ee][Ss])?$ ]] || die "stopped; nothing was changed."
    export LEVEL_UP_YES=1
}

# Keep the newest 10 install logs.
prune_logs() {
    local logs=() i
    shopt -s nullglob
    logs=("$LU_STATE"/install-*.log)
    shopt -u nullglob
    for (( i = 0; i < ${#logs[@]} - 10; i++ )); do rm -f "${logs[$i]}"; done
}

on_error() {
    trap - ERR
    log "ERROR at line $1: $2"
    printf '\nlevel-up: stopped at an error (line %s: %s).\nFull log: %s\n' \
        "$1" "$2" "$(pretty "$LU_LOG")" >&2
    exit 1
}

summary() {
    local n
    say ""
    if (( LU_CHANGES == 0 )); then
        say "Done: 0 changes. Everything was already up to date."
    else
        say "Done: $LU_CHANGES change(s)."
    fi
    if (( ${#LU_NOTES[@]} )); then
        say ""
        say "Please read:"
        for n in "${LU_NOTES[@]}"; do say "  - $n"; done
    fi
    if ! pgrep -u "$(id -u)" -x sway >/dev/null; then
        say ""
        say "Next: restart to get the Level-Up login screen:  sudo systemctl reboot"
    fi
    say "Log: $(pretty "$LU_LOG")"
}

main "$@"
