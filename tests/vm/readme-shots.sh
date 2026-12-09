#!/bin/bash
# shellcheck disable=SC2016 # the single-quoted commands run in the VM, which expands them
# The README screenshots (project-screenshots/sway-*.png, sway-themes.webp), taken in the
# test VM: one 2560x1600 screen at scale 1.6, like the Hyprland edition's. Nothing runs on
# this machine but ssh, virsh and ImageMagick. The user must have Level-Up installed and
# be able to log in (tests/vm/session.sh); their theme, wallpaper and lock screen are set
# back to the defaults, and they are logged out at the end (the screens come back).
#
# Usage: tests/vm/readme-shots.sh [--user <name>] [--out <dir>]
#   --user  the VM user (default: lvtest)
#   --out   where to put the full-size shots (default: project-screenshots/ in this checkout)
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
SES="$HERE/session.sh"; U=lvtest; OUT="$ROOT/project-screenshots"
while (( $# )); do
    case "$1" in
        --user) U="${2:?}"; shift 2 ;;
        --out)  OUT="${2:?}"; shift 2 ;;
        *)      sed -n '2,11p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 1 ;;
    esac
done
mkdir -p "$OUT"; RAW="$(mktemp -d)"; trap 'rm -rf "$RAW"' EXIT

run() { "$SES" run "$U" "$1"; }
shot() { sleep "${2:-1}"; "$SES" shot "$U" "$RAW/$1.png" Virtual-1; echo "shot $1"; }
# One big screen. Applying a theme reloads Sway, which sets the screens back: call it again.
screen() { run 'swaymsg -q output Virtual-2 disable; swaymsg -q "output Virtual-1 mode --custom 2560x1600@60Hz pos 0 0 scale 1.6"; sleep 2'; }
clear_ws() { run 'swaymsg -q "[all] kill" || true; makoctl dismiss -a || true; pkill -x fuzzel || true; sleep 1.5'; }
two_apps() {   # Alacritty (Fastfetch) on the left, Thunar on the right, on workspace 1
    run 'swaymsg -q workspace 1; swaymsg -q exec alacritty; sleep 2.5; swaymsg -q exec "thunar $HOME/.local/share/level-up"; sleep 3.5
         swaymsg -q "[app_id=Alacritty] resize set width 58 ppt" || true'
}

"$SES" login "$U"
run 'level-up-theme wallpaper --no-reload default >/dev/null; level-up-theme lockscreen --no-reload wallpaper >/dev/null; level-up-theme apply level-up >/dev/null'
screen; clear_ws

run 'swaymsg -q workspace 1'; shot sway-desktop 2
two_apps; shot sway-terminal-files 2

# btop, with some load for the graphs, sampled fast so they fill. Its network box is
# hidden: in the VM it shows the host's LAN address (passt copies it).
run 'rm -rf /tmp/lu-shot-cfg; mkdir -p /tmp/lu-shot-cfg; cp -rL ~/.config/btop /tmp/lu-shot-cfg/
     sed -i "/^shown_boxes/d; /^update_ms/d" /tmp/lu-shot-cfg/btop/btop.conf
     printf "shown_boxes = \"cpu mem proc\"\nupdate_ms = 100\n" >> /tmp/lu-shot-cfg/btop/btop.conf
     swaymsg -q workspace 2; swaymsg -q exec "alacritty -e env XDG_CONFIG_HOME=/tmp/lu-shot-cfg btop"
     for j in 1 2 3; do (for i in $(seq 14); do timeout $(( (i + j) % 3 + 1 )) yes >/dev/null; sleep $(( (i * j) % 2 + 1 )); done >/dev/null 2>&1 &); done'
shot sway-btop 28

run 'swaymsg -q workspace 3; swaymsg -q exec fuzzel'; shot sway-launcher 2
run 'pkill -x fuzzel || true'

run 'swaymsg -q exec "level-up-settings --page appearance"; sleep 4
     swaymsg -q "[app_id=org.levelup.Settings] resize set 880 950, move position center"'
shot sway-settings-appearance 2
clear_ws

themes=(nord gruvbox catppuccin-mocha solarized-light)
for t in "${themes[@]}"; do
    run "level-up-theme apply $t >/dev/null"
    screen; two_apps; shot "theme-$t" 2; clear_ws
done
run 'level-up-theme apply level-up >/dev/null; rm -rf /tmp/lu-shot-cfg'
"$SES" logout "$U" || true

for f in sway-desktop sway-terminal-files sway-btop sway-launcher sway-settings-appearance; do
    magick "$RAW/$f.png" -strip -define png:compression-level=9 "$OUT/$f.png"
done
# The four themes in one picture, lossless WebP (a quarter of the PNG's size).
tiles=(); for t in "${themes[@]}"; do tiles+=("$RAW/theme-$t.png"); done
magick montage "${tiles[@]}" -tile 2x2 -geometry 1280x800+6+6 -background '#0b1117' "$RAW/themes.png"
magick "$RAW/themes.png" -define webp:lossless=true "$OUT/sway-themes.webp"
echo "Screenshots in $OUT"
