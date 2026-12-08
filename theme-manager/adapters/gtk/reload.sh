#!/usr/bin/env bash
# GTK: set the dark/light preference (GTK 4 and libadwaita follow it live), then
# switch the GTK 3 theme between two slots, Level-Up-A and Level-Up-B. GTK 3 only
# reloads its theme when the theme name changes; both slots point at gtk3.css.
set -euo pipefail
schema="org.gnome.desktop.interface"
command -v gsettings >/dev/null 2>&1 || { echo "gsettings not installed"; exit 0; }
gsettings list-keys "$schema" >/dev/null 2>&1 || { echo "GNOME interface settings not installed"; exit 0; }
if [[ -z "${DBUS_SESSION_BUS_ADDRESS:-}" && ! -S "${XDG_RUNTIME_DIR:-/nonexistent}/bus" ]]; then
    echo "no D-Bus session; skipped"
    exit 0
fi
themes="${XDG_DATA_HOME:-$HOME/.local/share}/themes"
for slot in Level-Up-A Level-Up-B; do
    mkdir -p "$themes/$slot/gtk-3.0"
    ln -sfn "$LU_THEME_DIR/gtk3.css" "$themes/$slot/gtk-3.0/gtk.css"
done
next="Level-Up-A"
[[ "$(gsettings get "$schema" gtk-theme)" == "'Level-Up-A'" ]] && next="Level-Up-B"
gsettings set "$schema" color-scheme "prefer-$LU_GTK_SCHEME"
gsettings set "$schema" gtk-theme "$next"
if [[ "$(gsettings get "$schema" gtk-theme)" != "'$next'" ]]; then
    echo "GTK settings were not saved (is dconf installed?)"
    exit 1
fi
echo "$LU_GTK_SCHEME, GTK 3 theme $next"
