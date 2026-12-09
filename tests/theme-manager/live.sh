#!/usr/bin/env bash
# Theme Manager live test: a headless Sway session in the test VM.
#
# Opens all 8 targets, applies one theme, then switches to another while
# everything keeps running. It checks screen pixels against each palette,
# checks that no app was restarted, and saves before/after screenshots.
#
# Usage (inside the test VM, as the test user):
#   tests/theme-manager/live.sh [--from <theme>] [--to <theme>] [--out <dir>]
#
# Test VM only: it overwrites the user's Sway, Waybar, Mako, Fuzzel, Alacritty,
# btop and GTK 4 configs with tests/theme-manager/fixtures/config. It refuses to
# run on a host not named level-up-test unless LEVEL_UP_LIVE_TEST=1.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
CLI="$ROOT/theme-manager/bin/level-up-theme"
FROM="level-up"
TO="daylight"
OUT="${XDG_STATE_HOME:-$HOME/.local/state}/level-up-live"
W=1920
H=1080
BAR=32

die() { echo "live.sh: $*" >&2; exit 1; }

while (( $# )); do
    case "$1" in
        --from) FROM="${2:?}"; shift 2 ;;
        --to)   TO="${2:?}"; shift 2 ;;
        --out)  OUT="${2:?}"; shift 2 ;;
        *)      sed -n '2,13p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 1 ;;
    esac
done

[[ "$(hostname)" == level-up-test || "${LEVEL_UP_LIVE_TEST:-}" == 1 ]] \
    || die "this overwrites app configs; run it in the test VM (or set LEVEL_UP_LIVE_TEST=1)"
for c in sway swaymsg waybar mako makoctl fuzzel swaylock thunar alacritty btop \
         grim jq notify-send gsettings systemd-run od; do
    command -v "$c" >/dev/null || die "missing '$c' (see tests/theme-manager/README.md)"
done
RUN="${XDG_RUNTIME_DIR:?XDG_RUNTIME_DIR is not set}"
CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}"
THEME_DIR="$CONFIG/level-up/theme"
UID_="$(id -u)"
WORK="$(mktemp -d)"
SOCK=""
PASS=0
FAIL=0
APPS=(waybar mako thunar alacritty btop fuzzel swaylock swaybg)

stop_units() {
    local u
    for u in lu-desktop lu-lock; do systemctl --user stop "$u" 2>/dev/null || true; done
}

cleanup() {
    stop_units
    rm -rf "$WORK"
}
trap cleanup EXIT

say()  { printf '%s\n' "$*" | tee -a "$OUT/results.txt"; }
pass() { PASS=$((PASS + 1)); say "  ok    $1"; }
fail() { FAIL=$((FAIL + 1)); say "  FAIL  $1"; }

wait_for() {    # <what> <command...>
    local i
    for i in $(seq 1 75); do
        "${@:2}" >/dev/null 2>&1 && return 0
        sleep 0.2
    done
    die "timed out waiting for $1"
}

sway_() { swaymsg -s "$SOCK" "$@" >/dev/null; }

has_window() {
    swaymsg -s "$SOCK" -t get_tree \
        | jq -e --arg a "$1" '[.. | objects | select(.app_id? == $a)] | length > 0'
}

# Start Sway (headless, software rendering) as a user unit; sets SOCK and WAYLAND_DISPLAY.
start_sway() {  # <unit> <config>
    local unit="$1" conf="$2" pid=0 i
    rm -f "$WORK/display.$unit"
    systemctl --user stop "$unit" 2>/dev/null || true
    systemctl --user reset-failed "$unit" 2>/dev/null || true
    systemd-run --user --quiet --unit="$unit" \
        -E WLR_BACKENDS=headless -E WLR_RENDERER=pixman \
        -E WLR_LIBINPUT_NO_DEVICES=1 -E WLR_HEADLESS_OUTPUTS=1 \
        sway -c "$conf"
    for i in $(seq 1 75); do
        pid="$(systemctl --user show -p MainPID --value "$unit")"
        SOCK="$RUN/sway-ipc.$UID_.$pid.sock"
        [[ "$pid" != 0 && -S "$SOCK" ]] && break
        sleep 0.2
    done
    [[ -S "$SOCK" ]] || die "Sway did not start; see: journalctl --user -u $unit"
    # shellcheck disable=SC2016 # $WAYLAND_DISPLAY expands in the script this writes
    printf 'printf %%s "$WAYLAND_DISPLAY" > %q\n' "$WORK/display.$unit" > "$WORK/display.sh"
    sway_ exec "bash $WORK/display.sh"
    wait_for "Sway's display name" test -s "$WORK/display.$unit"
    WAYLAND_DISPLAY="$(<"$WORK/display.$unit")"
    export WAYLAND_DISPLAY
}

# Screenshot: a PNG to keep and a PPM to read pixels from.
PPM=""
PPM_W=0
PPM_OFF=0
shoot() {   # <name>
    local magic dims maxv
    PPM="$WORK/$1.ppm"
    grim -t ppm "$PPM"
    grim "$OUT/$1.png"
    { read -r magic; read -r dims; read -r maxv; } < "$PPM"
    [[ "$magic" == P6 && "$maxv" == 255 ]] || die "unexpected screenshot format"
    PPM_W="${dims% *}"
    PPM_OFF=$(( ${#magic} + ${#dims} + ${#maxv} + 3 ))
}

# Does the box (x, y, w, h) show color <hex>? mode "all": every pixel; "any": at least one.
# A channel may be off by 6 (antialiasing).
region() {  # <x> <y> <w> <h> <hex> <all|any>
    local x="$1" y="$2" w="$3" h="$4" hex="$5" mode="$6" row i hits=0 total=0
    local er=$((16#${hex:0:2})) eg=$((16#${hex:2:2})) eb=$((16#${hex:4:2}))
    local -a px
    for (( row = y; row < y + h; row++ )); do
        read -r -a px < <(od -An -v -tu1 -j $(( PPM_OFF + (row * PPM_W + x) * 3 )) \
            -N $(( w * 3 )) "$PPM" | tr '\n' ' ')
        for (( i = 0; i + 2 < ${#px[@]}; i += 3 )); do
            total=$((total + 1))
            if (( px[i] - er <= 6 && er - px[i] <= 6 \
               && px[i+1] - eg <= 6 && eg - px[i+1] <= 6 \
               && px[i+2] - eb <= 6 && eb - px[i+2] <= 6 )); then
                hits=$((hits + 1))
            fi
        done
    done
    if [[ "$mode" == all ]]; then (( total > 0 && hits == total )); else (( hits > 0 )); fi
}

expect() {  # <description> <x> <y> <w> <h> <palette key> [all|any]
    local hex
    hex="$(pal "$6")"
    if region "$2" "$3" "$4" "$5" "$hex" "${7:-all}"; then
        pass "$1 is $6 (#$hex)"
    else
        fail "$1 should be $6 (#$hex) at $2,$3 ${4}x$5"
    fi
}

pal() { sed -n "s/^$1=#//p" "$THEME_DIR/palette.conf"; }   # a color, without #
val() { sed -n "s/^$1=//p" "$THEME_DIR/palette.conf"; }    # any value

geom() {    # <app_id> -> "x y w h title_height"
    swaymsg -s "$SOCK" -t get_tree | jq -r --arg a "$1" \
        'first(.. | objects | select(.app_id? == $a))
         | "\(.rect.x) \(.rect.y) \(.rect.width) \(.rect.height) \(.deco_rect.height)"'
}

install_fixtures() {
    cp -r "$HERE/fixtures/config/." "$CONFIG/"
    mkdir -p "$CONFIG/btop/themes"
    ln -sfn ../../level-up/theme/btop.theme "$CONFIG/btop/themes/level-up.theme"
}

stop_everything() {
    local a
    stop_units
    for a in "${APPS[@]}"; do pkill -u "$UID_" -x "$a" 2>/dev/null || true; done
    sleep 1
}

apply() {   # <theme> <log name>
    local rc=0
    say "\$ level-up-theme apply $1"
    env -u SWAYSOCK "$CLI" apply "$1" > "$OUT/$2.txt" 2>&1 || rc=$?
    sed 's/^/    /' "$OUT/$2.txt" | tee -a "$OUT/results.txt"
    if (( rc == 0 )); then pass "apply $1 exit code 0"; else fail "apply $1 exit code $rc"; fi
}

lock_shot() {   # <name>
    local desk_sock="$SOCK" desk_display="${WAYLAND_DISPLAY:-}" conf="$WORK/lock.conf" cx cy
    printf 'include "%s"\noutput HEADLESS-1 resolution %sx%s\n' "$THEME_DIR/sway.conf" "$W" "$H" > "$conf"
    start_sway lu-lock "$conf"
    sway_ exec "swaylock -C '$THEME_DIR/swaylock.conf'"
    sleep 2
    shoot "$1"
    say "[$1] swaylock, theme $(val theme)"
    cx=$(( W / 2 )); cy=$(( H / 2 ))
    if [[ "$(pal wallpaper)" != "" ]]; then
        expect "swaylock background" 10 10 20 20 wallpaper
    else
        say "  -     swaylock background is an image (compare by eye)"
    fi
    expect "swaylock ring" $(( cx + 98 )) $(( cy - 2 )) 4 4 accent
    systemctl --user stop lu-lock
    SOCK="$desk_sock"
    WAYLAND_DISPLAY="$desk_display"
}

open_desktop() {
    start_sway lu-desktop "$CONFIG/sway/config"
    wait_for waybar pgrep -u "$UID_" -x waybar
    wait_for mako pgrep -u "$UID_" -x mako
    sway_ exec "alacritty --class lu-btop -e btop"
    wait_for "btop window" has_window lu-btop
    sway_ exec "alacritty --class lu-term"
    wait_for "terminal window" has_window lu-term
    sway_ '[app_id="lu-term"] focus'
    sway_ splitv
    sway_ exec thunar
    wait_for "Thunar window" has_window thunar
    sleep 2
    notify-send "Level-Up" "Theme Manager live test"
    open_fuzzel
}

open_fuzzel() {
    pkill -u "$UID_" -x fuzzel 2>/dev/null || true
    sway_ '[app_id="thunar"] focus'
    sway_ exec fuzzel
    wait_for fuzzel pgrep -u "$UID_" -x fuzzel
    sleep 2
}

pids() {
    local a
    printf 'sway=%s\n' "$(systemctl --user show -p MainPID --value lu-desktop)"
    for a in waybar mako thunar btop alacritty; do
        printf '%s=%s\n' "$a" "$(pgrep -u "$UID_" -x "$a" | sort -n | tr '\n' ' ')"
    done
}

check_desktop() {   # <name>
    local x y w h t fx fy
    say "[$1] desktop, theme $(val theme)"

    # Sway: wallpaper (bottom-left gap), focused and unfocused windows
    if [[ -n "$(pal wallpaper)" ]]; then
        expect "Sway wallpaper" 5 $(( H - 25 )) 20 20 wallpaper
    else
        say "  -     Sway wallpaper is an image (compare by eye)"
    fi
    read -r x y w h t < <(geom thunar)
    expect "Sway focused title bar" $(( x + w - 20 )) $(( y - t + 6 )) 12 $(( t - 12 )) accent
    expect "Sway focused border" "$x" $(( y + 100 )) 3 50 border_active
    # GTK 3: Thunar's file view, sidebar and selected place
    expect "Thunar file view" $(( x + w - 40 )) $(( y + h - 120 )) 20 20 bg
    # Low in the sidebar, under its last place: Papirus's place icons are larger and in color.
    expect "Thunar sidebar" $(( x + 10 )) $(( y + h - 80 )) 20 20 bg_alt
    expect "Thunar selected place" $(( x + 150 )) $(( y + 60 )) 1 220 accent any
    read -r x y w h t < <(geom lu-term)
    expect "Sway unfocused title bar" $(( x + w - 20 )) $(( y - t + 6 )) 12 $(( t - 12 )) bg
    expect "Alacritty background" $(( x + w - 18 )) $(( y + h - 18 )) 10 10 bg
    # btop: the CPU box line along the top of its window
    read -r x y w h t < <(geom lu-btop)
    expect "btop CPU box line" $(( x + w * 3 / 4 )) "$y" 1 40 accent any
    # Waybar
    expect "Waybar background" 400 1 40 4 accent
    expect "Waybar focused workspace" 2 2 6 6 accent_active
    # Mako (top right, below the bar)
    expect "Mako background" $(( W - 10 - 3 - 12 )) $(( BAR + 10 + 3 + 2 )) 8 4 bg
    expect "Mako border" $(( W - 10 - 3 )) $(( BAR + 10 + 10 )) 3 20 accent
    # Fuzzel (centered in the space below the bar)
    fx=$(( W / 2 )); fy=$(( BAR + (H - BAR) / 2 ))
    expect "Fuzzel border" "$(fuzzel_left)" $(( fy - 20 )) 1 40 accent
    expect "Fuzzel background" $(( fx + 100 )) $(( fy + 60 )) 10 10 bg
    # GTK settings
    if [[ "$(gsettings get org.gnome.desktop.interface color-scheme)" == "'prefer-$(val gtk_scheme)'" ]]; then
        pass "GTK color-scheme is prefer-$(val gtk_scheme)"
    else
        fail "GTK color-scheme is not prefer-$(val gtk_scheme)"
    fi
}

# Fuzzel's left border: scan left from the screen center for the accent color.
fuzzel_left() {
    local x fy hex
    fy=$(( BAR + (H - BAR) / 2 ))
    hex="$(pal accent)"
    for (( x = W / 2 - 150; x > W / 2 - 500; x-- )); do
        if region "$x" "$fy" 1 1 "$hex" all; then
            echo "$x"
            return
        fi
    done
    echo $(( W / 2 - 150 ))
}

# --- main ---
mkdir -p "$OUT"
rm -f "$OUT"/*.png "$OUT"/*.txt
: > "$OUT/results.txt"
say "Theme Manager live test: $FROM -> $TO ($(date '+%F %T'))"
stop_everything
install_fixtures
apply "$FROM" "apply-1-$FROM"
lock_shot "1-lock-before"
open_desktop
shoot "2-desktop-before"
check_desktop "2-desktop-before"
pids > "$WORK/pids-before"

pkill -u "$UID_" -x fuzzel || true
apply "$TO" "apply-2-$TO"
sleep 3
open_fuzzel
shoot "3-desktop-after"
check_desktop "3-desktop-after"
pids > "$WORK/pids-after"
if diff -u "$WORK/pids-before" "$WORK/pids-after" > "$WORK/pids.diff"; then
    pass "no app restarted: $(tr '\n' ' ' < "$WORK/pids-after")"
else
    fail "an app restarted:"
    sed 's/^/    /' "$WORK/pids.diff" | tee -a "$OUT/results.txt"
fi
lock_shot "4-lock-after"

stop_everything
say ""
say "Live test: $PASS passed, $FAIL failed. Screenshots: $OUT"
(( FAIL == 0 ))
