#!/usr/bin/env bash
# Sway: reload the config, which includes the new sway.conf.
# Uses SWAYSOCK, or else the newest live Sway socket of this user (e.g. over SSH).
set -euo pipefail
uid="$(id -u)"
command -v swaymsg >/dev/null 2>&1 || { echo "not installed"; exit 0; }
sock="${SWAYSOCK:-}"
if [[ -z "$sock" || ! -S "$sock" ]]; then
    sock=""
    for s in "${XDG_RUNTIME_DIR:-/run/user/$uid}/sway-ipc.$uid."*.sock; do
        pid="${s%.sock}"
        pid="${pid##*.}"
        if [[ ! -S "$s" ]] || ! kill -0 "$pid" 2>/dev/null; then
            continue    # no socket, or the socket of a Sway that died
        fi
        if [[ -z "$sock" || "$s" -nt "$sock" ]]; then sock="$s"; fi
    done
fi
[[ -n "$sock" ]] || { echo "not running"; exit 0; }
swaymsg -s "$sock" reload >/dev/null
echo "reloaded"
