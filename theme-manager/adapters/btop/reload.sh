#!/usr/bin/env bash
# btop: SIGUSR2 makes btop reload its config and theme.
set -euo pipefail
uid="$(id -u)"
pgrep -u "$uid" -x btop >/dev/null || { echo "not running"; exit 0; }
pkill -USR2 -u "$uid" -x btop
echo "reloaded"
