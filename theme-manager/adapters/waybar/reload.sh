#!/usr/bin/env bash
# Waybar: SIGUSR2 makes Waybar reload its config and style.
set -euo pipefail
uid="$(id -u)"
pgrep -u "$uid" -x waybar >/dev/null || { echo "not running"; exit 0; }
pkill -USR2 -u "$uid" -x waybar
echo "reloaded"
