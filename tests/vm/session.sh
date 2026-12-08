#!/usr/bin/env bash
# shellcheck disable=SC2016 # the single-quoted commands run in the VM, which expands them
# Drive a Level-Up desktop session in the test VM from this machine. Nothing runs here
# except virsh and ssh.
#
# Usage: tests/vm/session.sh <command> [args]
#   login <user>              log <user> in at the tuigreet login screen (gives the user a
#                             random password first; it is never printed or saved) and wait
#                             for Sway and Waybar. Logs out anyone else first
#   run <user> <command>      run a shell command inside <user>'s Sway session
#                             (WAYLAND_DISPLAY, SWAYSOCK, the session bus are set)
#   shot <user> <file.png> [output]   screenshot of one screen (default: the first) with grim
#   vmshot <file.png> [screen]        screenshot from the VM's screen (works on the
#                             login and lock screens; screen 0 or 1)
#   logout <user>             end <user>'s Sway session (back to the login screen)
#   password <user>           give <user> a new random password and type it where the
#                             keyboard focus is (a password prompt), then Enter
#   unlock <user>             the same on the lock screen (swaylock), after Esc
#   keys <key> [key...]       press keys on the VM's keyboard, one after the other
#                             (Linux key names: KEY_A, KEY_ENTER, KEY_ESC, ...)
#   type <text>               type letters, digits, '-', '.', '/', ' ' and ':' on the VM's keyboard
#
# Settings: VM_NAME (default level-up-test). The user must be able to log in over SSH
# (tests/vm/vm.sh ssh works for them) and have passwordless sudo.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VM="$HERE/vm.sh"
VM_NAME="${VM_NAME:-level-up-test}"
URI="qemu:///session"

die() { echo "session.sh: $*" >&2; exit 1; }
as_user() { local u="$1"; shift; VM_USER="$u" "$VM" ssh "$@"; }
virsh_() { virsh -c "$URI" "$@"; }

# The environment of <user>'s running Sway session, as shell lines.
session_env='export XDG_RUNTIME_DIR=/run/user/$(id -u)
export WAYLAND_DISPLAY=$(basename "$(ls "$XDG_RUNTIME_DIR"/wayland-? | head -n1)")
export SWAYSOCK=$(ls "$XDG_RUNTIME_DIR"/sway-ipc.* | head -n1)
export DBUS_SESSION_BUS_ADDRESS=unix:path=$XDG_RUNTIME_DIR/bus
export PATH="$HOME/.local/bin:$PATH" XDG_CURRENT_DESKTOP=sway XDG_SESSION_TYPE=wayland'

keys() {
    local k
    for k in "$@"; do
        virsh_ send-key "$VM_NAME" --codeset linux "$k" >/dev/null
        sleep 0.05
    done
}

type_text() {
    local text="$1" i ch k
    for (( i = 0; i < ${#text}; i++ )); do
        ch="${text:i:1}"
        case "$ch" in
            [a-z]) k="KEY_${ch^^}" ;;
            [A-Z]) virsh_ send-key "$VM_NAME" --codeset linux KEY_LEFTSHIFT "KEY_$ch" >/dev/null; sleep 0.05; continue ;;
            [0-9]) k="KEY_$ch" ;;
            -) k=KEY_MINUS ;;
            .) k=KEY_DOT ;;
            /) k=KEY_SLASH ;;
            ' ') k=KEY_SPACE ;;
            :) virsh_ send-key "$VM_NAME" --codeset linux KEY_LEFTSHIFT KEY_SEMICOLON >/dev/null; sleep 0.05; continue ;;
            *) die "cannot type '$ch'" ;;
        esac
        keys "$k"
    done
}

wait_for() {
    local u="$1" cmd="$2" i
    for i in $(seq 1 60); do
        if as_user "$u" "$cmd" >/dev/null 2>&1; then return 0; fi
        sleep 2
    done
    return 1
}

cmd_login() {
    local u="${1:?usage: login <user>}" uid s pw
    uid="$(as_user "$u" 'id -u')"
    if as_user "$u" "pgrep -u $uid -x sway" >/dev/null 2>&1; then
        echo "$u already has a Sway session"
        return 0
    fi
    # The login screen shows only when nobody is logged in.
    local other
    for other in $(as_user "$u" 'ps -C sway -o user:32= | sort -u'); do
        echo "Logging $other out first, to get the login screen"
        cmd_logout "$other"
    done
    s="$(LC_ALL=C tr -dc 'a-z0-9' < <(head -c 4096 /dev/urandom))"
    pw="${s:0:24}"
    printf '%s:%s\n' "$u" "$pw" | as_user "$u" 'sudo chpasswd'
    wait_for "$u" 'pgrep -x tuigreet' || die "tuigreet is not running"
    sleep 2
    # tuigreet remembers the last user; Esc (its "Reset" key) goes back to the user name.
    keys KEY_ESC
    sleep 1
    type_text "$u"; keys KEY_ENTER
    sleep 1
    type_text "$pw"; keys KEY_ENTER
    pw=""
    wait_for "$u" "pgrep -u $uid -x waybar && ls /run/user/$uid/sway-ipc.*" \
        || die "Sway did not start for $u (see ~/.local/state/level-up/sway.log in the VM)"
    sleep 3
    echo "$u is logged in to Sway"
}

cmd_run() {
    local u="${1:?usage: run <user> <command>}"
    shift
    as_user "$u" "$session_env"$'\n'"$*"
}

cmd_shot() {
    local u="${1:?usage: shot <user> <file.png> [output]}" out="${2:?}" o="${3:-}"
    cmd_run "$u" 'o="'"$o"'"; [ -n "$o" ] || o=$(swaymsg -t get_outputs -r | jq -r ".[0].name"); grim -o "$o" -' > "$out"
}

cmd_vmshot() {
    local out="${1:?usage: vmshot <file.png> [screen]}" screen="${2:-0}" tmp
    tmp="$(mktemp)"
    virsh_ screenshot "$VM_NAME" "$tmp" --screen "$screen" >/dev/null
    magick "$tmp" "$out"
    rm -f "$tmp"
}

cmd_password() {
    local u="${1:?usage: password <user>}" s pw
    s="$(LC_ALL=C tr -dc 'a-z0-9' < <(head -c 4096 /dev/urandom))"
    pw="${s:0:24}"
    printf '%s:%s\n' "$u" "$pw" | as_user "$u" 'sudo chpasswd'
    type_text "$pw"; keys KEY_ENTER
    pw=""
}

cmd_unlock() {
    keys KEY_ESC
    sleep 0.5
    cmd_password "$@"
}

cmd_logout() {
    local u="${1:?usage: logout <user>}"
    cmd_run "$u" 'swaymsg -q exit' || true
    sleep 3
}

case "${1:-}" in
    login)  shift; cmd_login "$@" ;;
    run)    shift; cmd_run "$@" ;;
    shot)   shift; cmd_shot "$@" ;;
    vmshot) shift; cmd_vmshot "$@" ;;
    logout) shift; cmd_logout "$@" ;;
    password) shift; cmd_password "$@" ;;
    unlock) shift; cmd_unlock "$@" ;;
    keys)   shift; keys "$@" ;;
    type)   shift; type_text "$*" ;;
    *)      sed -n '2,24p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac
