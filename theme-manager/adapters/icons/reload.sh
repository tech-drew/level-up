#!/usr/bin/env bash
# Icons: build the icon theme Level-Up-A or Level-Up-B in ~/.local/share/icons:
# Papirus-Dark or Papirus-Light, with every folder icon linked to the theme's folder
# color. Papirus ships each folder icon in 25 colors; its own folder.svg is a link
# to the blue one, so each such link is copied here pointing at the other color.
# Two slots, because GTK only reloads icons when the theme name changes (as for
# the GTK theme). ~/.local/share/icons/Level-Up points at the current slot; Fuzzel
# uses that name.
set -euo pipefail
src="${LU_ICON_SOURCE:-/usr/share/icons}"   # another folder only in tests
base="${LU_ICON_BASE:?}" color="${LU_ICON_FOLDERS:?}"
papirus="$src/Papirus"
[[ -f "$papirus/index.theme" ]] || { echo "Papirus is not installed; skipped"; exit 0; }
icons="${XDG_DATA_HOME:-$HOME/.local/share}/icons"
mkdir -p "$icons"
next=Level-Up-A
[[ "$(readlink "$icons/Level-Up" 2>/dev/null || true)" == Level-Up-A ]] && next=Level-Up-B

tmp="$(mktemp -d "$icons/.lu-icons-XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
chmod 755 "$tmp"
dirs=()
for places in "$papirus"/*/places; do
    [[ -d "$places" ]] || continue
    rel="${places#"$papirus"/}"           # 48x48/places
    n=0
    for link in "$places"/*; do
        [[ -L "$link" ]] || continue
        # Follow links in the same folder (folder-videos.svg -> folder-video.svg ->
        # folder-blue-video.svg) to the blue icon.
        target="$(readlink "$link")"
        hops=0
        while [[ "$target" != */* && "$target" != *-blue* && -L "$places/$target" ]] && (( hops++ < 4 )); do
            target="$(readlink "$places/$target")"
        done
        [[ "$target" != */* && "$target" == *-blue* ]] || continue
        want="${target/-blue/-$color}"
        [[ -e "$places/$want" ]] || continue
        mkdir -p "$tmp/$rel"
        ln -s "$places/$want" "$tmp/$rel/${link##*/}"
        n=$(( n + 1 ))
    done
    (( n > 0 )) && dirs+=("$rel")
done
(( ${#dirs[@]} > 0 )) || { echo "no Papirus folder icons found; skipped"; exit 0; }
list="$(IFS=,; printf '%s' "${dirs[*]}")"
{
    printf '[Icon Theme]\nName=Level-Up\nComment=Papirus with %s folders, made by level-up-theme\n' "$color"
    printf 'Inherits=%s,Papirus,hicolor\nDirectories=%s\n\n' "$base" "$list"
    # The same folder sections as Papirus's index.theme (size, scale, type).
    awk -v want=",$list," '/^\[/ { sec = substr($0, 2, length($0) - 2); keep = index(want, "," sec ",") > 0 } keep' \
        "$papirus/index.theme"
} > "$tmp/index.theme"
rm -rf "${icons:?}/$next"
mv "$tmp" "$icons/$next"
trap - EXIT
ln -sfn "$next" "$icons/Level-Up"

done_msg="$base, $color folders, icon theme $next"
schema="org.gnome.desktop.interface"
if ! command -v gsettings >/dev/null 2>&1 || ! gsettings list-keys "$schema" >/dev/null 2>&1; then
    echo "$done_msg (GNOME interface settings not installed)"
    exit 0
fi
if [[ -z "${DBUS_SESSION_BUS_ADDRESS:-}" && ! -S "${XDG_RUNTIME_DIR:-/nonexistent}/bus" ]]; then
    echo "$done_msg (no D-Bus session; GTK setting not changed)"
    exit 0
fi
gsettings set "$schema" icon-theme "$next"
if [[ "$(gsettings get "$schema" icon-theme)" != "'$next'" ]]; then
    echo "GTK icon setting was not saved (is dconf installed?)"
    exit 1
fi
echo "$done_msg"
