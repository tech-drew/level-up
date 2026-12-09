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

# Nothing to do when the current icon theme already has these folders (another
# theme with the same color, or the installer applying again).
stamp="$base $color $(stat -c %Y "$papirus/index.theme")"
current="$(readlink "$icons/Level-Up" 2>/dev/null || true)"
same=""
if [[ -n "$current" && "$(cat "$icons/$current/.level-up-stamp" 2>/dev/null)" == "$stamp" ]]; then
    next="$current"
    same=" (unchanged)"
else
    tmp="$(mktemp -d "$icons/.lu-icons-XXXXXX")"
    trap 'rm -rf "$tmp"' EXIT
    chmod 755 "$tmp"
    # One find for every place icon (Papirus has about 26,000) and one awk to match
    # them: for each link to a blue icon, the same name linked to the theme's color.
    # Links in the same folder are followed (folder-videos.svg -> folder-video.svg ->
    # folder-blue-video.svg). Output: the folders, then target and link name pairs.
    find -H "$papirus"/*/places -mindepth 1 -maxdepth 1 -printf '%h\t%f\t%y\t%l\n' 2>/dev/null |
        awk -F '\t' -v color="$color" -v papirus="$papirus" -v tmp="$tmp" '
            { have[$1 "/" $2] = 1; if ($3 == "l") target[$1 "/" $2] = $4 }
            END {
                for (key in target) {
                    n = split(key, part, "/"); name = part[n]
                    dir = substr(key, 1, length(key) - length(name) - 1)
                    to = target[key]; hops = 0
                    while (to !~ /\// && to !~ /-blue/ && ((dir "/" to) in target) && hops++ < 4)
                        to = target[dir "/" to]
                    if (to ~ /\// || to !~ /-blue/) continue
                    want = to; sub(/-blue/, "-" color, want)
                    if (!((dir "/" want) in have)) continue
                    rel = substr(dir, length(papirus) + 2)
                    used[rel] = 1
                    pairs = pairs dir "/" want "\n" tmp "/" rel "/" name "\n"
                }
                for (rel in used) print rel > (tmp "/.dirs")
                printf "%s", pairs > (tmp "/.pairs")
            }'
    [[ -s "$tmp/.pairs" ]] || { echo "no Papirus folder icons found; skipped"; exit 0; }
    mapfile -t dirs < <(LC_ALL=C sort "$tmp/.dirs")
    mkdir -p "${dirs[@]/#/$tmp/}"
    # ln once per link (about 1,500): several at a time.
    xargs -d '\n' -n 2 -P "$(nproc 2>/dev/null || echo 4)" ln -s < "$tmp/.pairs"
    rm -f "$tmp/.dirs" "$tmp/.pairs"
    list="$(IFS=,; printf '%s' "${dirs[*]}")"
    {
        printf '[Icon Theme]\nName=Level-Up\nComment=Papirus with %s folders, made by level-up-theme\n' "$color"
        printf 'Inherits=%s,Papirus,hicolor\nDirectories=%s\n\n' "$base" "$list"
        # The same folder sections as Papirus's index.theme (size, scale, type).
        awk -v want=",$list," '/^\[/ { sec = substr($0, 2, length($0) - 2); keep = index(want, "," sec ",") > 0 } keep' \
            "$papirus/index.theme"
    } > "$tmp/index.theme"
    printf '%s\n' "$stamp" > "$tmp/.level-up-stamp"
    rm -rf "${icons:?}/$next"
    mv "$tmp" "$icons/$next"
    trap - EXIT
    ln -sfn "$next" "$icons/Level-Up"
fi

done_msg="$base, $color folders, icon theme $next$same"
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
