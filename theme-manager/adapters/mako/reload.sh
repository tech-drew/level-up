#!/usr/bin/env bash
# Mako: makoctl reload re-reads the config and redraws open notifications.
set -euo pipefail
pgrep -u "$(id -u)" -x mako >/dev/null || { echo "not running"; exit 0; }
makoctl reload
echo "reloaded"
