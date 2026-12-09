#!/usr/bin/env bash
# shellcheck disable=SC2016 # the single-quoted commands run in the VM, which expands them
# Live desktop test (M3, M4) in the test VM, with two screens. Nothing is installed or
# tested on this machine: it only runs virsh, ssh and ImageMagick here. The VM must
# have Level-Up installed for the user (tests/installer/vm-e2e.sh, or a snapshot).
#
# It logs the user in at the login screen, then checks (screenshots in --out):
#   session     Waybar, Mako, the polkit agent, swayidle, the battery alerts, kanshi run;
#               systemd's graphical-session.target is active
#   menus       the power menu and the window switcher open in Fuzzel
#   battery     a fake battery at 15 %, then 8 %, gives a notice, then a critical one
#   lock        "loginctl lock-session" locks the screen; typing the password unlocks
#   screenshot  "level-up-screenshot screen" saves a PNG and copies it
#   firefox     a web page asks to share a screen; the picker's first choice is the left
#               screen (Firefox is on the right one); the page sees that screen's size
#               and color. Firefox's own "Allow this site to see your screen?" question
#               is turned off in the test profile (people see it before the picker)
#   obs         OBS's "Screen Capture (PipeWire)" of the left screen: size and picture
#   polkit      Fedora Media Writer writes an image to a virtual USB stick after a
#               polkit password prompt
#   settings    Level-Up Settings: drag-to-arrange in the window (Apply, Keep, and
#               going back after 15 s), rotate, Duplicate and Extend, a workspace per
#               screen, a new key set in the window, idle times, power mode
#   maintenance Level-Up Settings, Maintenance: the updates and backup switches (password
#               prompts), "Back up now", a restore, the backup timer firing (a test
#               drop-in), "level-up-settings updates on", a check-only dnf5-automatic run
#   appearance  the bar's layout; Level-Up Settings, Appearance: a theme card clicked in the
#               window (the bar changes color, the icons get its folder color), a wallpaper
#               picked in the window's file picker, a lock-screen image from Thunar's
#               action (notification, and the locked screen shows it); back to the defaults
#
# The screens: left "Virtual-2" 1024x768, solid green; right "Virtual-1" 1280x800.
# The VM's second screen needs the kernel setting video=Virtual-2:...e (no viewer is
# attached); the test adds it and restarts the VM once if it is missing.
#
# Usage: tests/desktop/vm-desktop.sh [--user <name>] [--out <dir>] [--only <check,...>]
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
VM="$ROOT/tests/vm/vm.sh"
SESSION="$ROOT/tests/vm/session.sh"
VM_NAME="${VM_NAME:-level-up-test}"
URI="qemu:///session"
OUT="${XDG_STATE_HOME:-$HOME/.local/state}/level-up-test-vm/desktop"
U=""
ONLY=""
PASS=0
FAIL=0

while (( $# )); do
    case "$1" in
        --user) U="${2:?}"; shift 2 ;;
        --out)  OUT="${2:?}"; shift 2 ;;
        --only) ONLY="${2:?}"; shift 2 ;;
        *)      sed -n '2,33p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 1 ;;
    esac
done

pass() { PASS=$((PASS + 1)); echo "ok    $1"; }
fail() { FAIL=$((FAIL + 1)); echo "FAIL  $1"; }
want() { [[ -z "$ONLY" || ",$ONLY," == *",$1,"* ]]; }
sess() { "$SESSION" "$@"; }
in_session() { "$SESSION" run "$U" "$@"; }
virsh_() { virsh -c "$URI" "$@"; }
shot() { sess shot "$U" "$OUT/$1" "${2:-Virtual-1}"; }

# Wait until a command in the session succeeds (up to <seconds>).
wait_in() {
    local secs="$1" cmd="$2" i
    for (( i = 0; i < secs; i++ )); do
        if in_session "$cmd" >/dev/null 2>&1; then return 0; fi
        sleep 1
    done
    return 1
}

# The title of the first window with app_id <id>.
title_of() {
    in_session "swaymsg -t get_tree -r | jq -r '[.. | objects | select(.app_id? == \"$1\") | .name][0] // empty'"
}

# click_app <app_id> <dx> <dy>: a left click at that place inside the app's window
# ($dx and $dy may be "c" for its middle).
click_app() {
    in_session 'r=$(swaymsg -t get_tree -r | jq -r "[.. | objects | select(.app_id? == \"'"$1"'\") | .rect][0] | \"\\(.x) \\(.y) \\(.width) \\(.height)\"")
        read -r x y w h <<< "$r"
        dx='"$2"'; dy='"$3"'
        [ "$dx" = c ] && dx=$(( w / 2 )); [ "$dy" = c ] && dy=$(( h / 2 ))
        swaymsg -q seat seat0 cursor set $(( x + dx )) $(( y + dy )); sleep 0.3
        swaymsg -q seat seat0 cursor press button1; sleep 0.1; swaymsg -q seat seat0 cursor release button1'
    sleep 1.5
}

# Fraction (0..1) of pure green pixels in a screenshot.
green_part() { magick "$1" -fx '(g>0.9 && r<0.1 && b<0.1) ? 1 : 0' -format '%[fx:mean]' info:; }

mkdir -p "$OUT"
WORK="$(mktemp -d)"
USB_XML=""
cleanup() {
    [[ -n "$USB_XML" ]] && virsh_ detach-device "$VM_NAME" "$USB_XML" --live >/dev/null 2>&1
    rm -rf "$WORK"
}
trap cleanup EXIT

# ---------------------------------------------------------------- set up

"$VM" start >/dev/null
[[ -n "$U" ]] || U="$("$VM" ssh 'id -un')"
if ! VM_USER="$U" "$VM" ssh 'grep -q "video=Virtual-2:" /proc/cmdline'; then
    echo "== Turning on the VM's second screen (kernel setting), then restarting the VM"
    VM_USER="$U" "$VM" ssh 'sudo grubby --update-kernel=ALL --args="video=Virtual-2:1280x800@60e" && sudo systemctl reboot' || true
    sleep 15
    "$VM" start >/dev/null
fi
sess login "$U"
in_session 'swaymsg -q output Virtual-2 mode 1024x768 position 0 0 bg "#00ff00" solid_color
    swaymsg -q output Virtual-1 mode 1280x800 position 1024 0
    swaymsg -q focus output Virtual-1'
sleep 2
if [[ "$(in_session 'swaymsg -t get_outputs -r | jq -r "[.[] | select(.active) | .name] | sort | join(\" \")"')" == "Virtual-1 Virtual-2" ]]; then
    pass "two screens: Virtual-2 (left, 1024x768) and Virtual-1 (right, 1280x800)"
else
    fail "the VM does not show two screens"
    exit 1
fi

# ---------------------------------------------------------------- session

if want session; then
    out="$(in_session 'for p in waybar mako "polkit-mate-authentication-agent-1" "swayidle -w" level-up-battery-watch kanshi; do
            pgrep -u "$(id -u)" -f "$p" | grep -vqx "$$" || echo "not running: $p"
        done
        systemctl --user -q is-active level-up-session.target graphical-session.target || echo "graphical-session.target is not active"')"
    if [[ -z "$out" ]]; then pass "session: Waybar, Mako, polkit agent, swayidle, battery alerts, kanshi run; graphical-session.target is active"
    else fail "session: $out"; fi
    shot desktop-right.png
    shot desktop-left.png Virtual-2
    magick "$OUT/desktop-right.png" -crop 1280x30+0+0 "$OUT/waybar.png"
fi

# ---------------------------------------------------------------- menus

if want menus; then
    in_session 'swaymsg -q workspace 2; swaymsg -q exec alacritty; swaymsg -q exec thunar'
    sleep 4
    for m in power-menu windows; do
        in_session "swaymsg -q exec level-up-$m"
        if wait_in 10 'pgrep -x fuzzel'; then
            sleep 1
            shot "menu-$m.png"
            pass "menus: level-up-$m opens in Fuzzel (menu-$m.png)"
        else
            fail "menus: level-up-$m did not open Fuzzel"
        fi
        sess keys KEY_ESC
        sleep 1
    done
fi

# ---------------------------------------------------------------- battery

if want battery; then
    out="$(in_session 'r=$(mktemp -d); mkdir "$r/BAT0"; echo Battery > "$r/BAT0/type"
        echo 15 > "$r/BAT0/capacity"; echo Discharging > "$r/BAT0/status"
        makoctl dismiss -a
        LU_POWER_SUPPLY_ROOT="$r" LU_BATTERY_INTERVAL=1 level-up-battery-watch > /dev/null 2>&1 & w=$!
        sleep 3; makoctl list | sed -n 1p
        echo 8 > "$r/BAT0/capacity"; sleep 3; makoctl list | sed -n 1p
        kill "$w"; rm -rf "$r"')"
    shot battery.png
    if [[ "$out" == *": Battery low"*": Battery very low"* ]]; then
        pass "battery: 15 % gives \"Battery low\", 8 % replaces it with \"Battery very low\" (battery.png)"
    else
        fail "battery: notifications were: $out"
    fi
    in_session 'makoctl dismiss -a'
fi

# ---------------------------------------------------------------- lock

if want lock; then
    in_session 'loginctl lock-session "$(loginctl show-user "$(id -un)" -p Display --value)"'
    if wait_in 10 'pgrep -x swaylock'; then
        sleep 2
        sess vmshot "$OUT/lock-screen.png" 0
        pass "lock: loginctl lock-session starts swaylock through swayidle (lock-screen.png)"
        sess unlock "$U"
        sleep 3
        if wait_in 10 '! pgrep -x swaylock'; then
            pass "lock: typing the password unlocks"
        else
            fail "lock: still locked after typing the password"
        fi
    else
        fail "lock: swaylock did not start"
    fi
fi
# The rest needs no idle lock or blank screens in the middle of a check.
in_session 'pkill -x swayidle || true'

# ---------------------------------------------------------------- screenshot

if want screenshot; then
    # Through Sway, as the Print key does (wl-copy stays behind to serve the clipboard).
    out="$(in_session 'rm -rf ~/Pictures/Screenshots; swaymsg -q exec "level-up-screenshot screen"; sleep 3
        ls ~/Pictures/Screenshots/*.png | wc -l; wl-paste --list-types | grep -x image/png')" || true
    if [[ "$out" == $'1\nimage/png' ]]; then pass "screenshot: saved in ~/Pictures/Screenshots and copied as a PNG"
    else fail "screenshot: $out"; fi
    in_session 'makoctl dismiss -a'
fi

# ---------------------------------------------------------------- firefox

if want firefox; then
    in_session 'cat > ~/lu-share-test.html' < "$HERE/share-test.html"
    in_session 'p=~/.cache/lu-firefox-test; rm -rf "$p"; mkdir -p "$p"
        printf "%s\n" "user_pref(\"browser.shell.checkDefaultBrowser\", false);" \
            "user_pref(\"browser.aboutwelcome.enabled\", false);" \
            "user_pref(\"datareporting.policy.dataSubmissionPolicyBypassNotification\", true);" \
            "user_pref(\"browser.startup.homepage_override.mstone\", \"ignore\");" \
            "user_pref(\"browser.sessionstore.resume_from_crash\", false);" \
            "user_pref(\"media.navigator.permission.disabled\", true);" > "$p/user.js"
        swaymsg -q workspace 3
        swaymsg -q exec "firefox --new-instance --profile $p file://$HOME/lu-share-test.html"'
    if wait_in 40 'swaymsg -t get_tree | grep -q "LU-SHARE waiting"'; then
        sleep 2
        click_app org.mozilla.firefox c c
        if wait_in 15 'pgrep -x fuzzel'; then
            sleep 1
            shot firefox-picker.png
            pass "firefox: sharing a screen opens the Level-Up picker (firefox-picker.png)"
            sess keys KEY_ENTER
            for _ in $(seq 1 20); do
                t="$(title_of org.mozilla.firefox)"
                [[ "$t" == "LU-SHARE "[0-9]* ]] && break
                sleep 1
            done
            sleep 2
            t="$(title_of org.mozilla.firefox)"
            shot firefox-shared.png
            if [[ "$t" =~ ^LU-SHARE\ 1024x768\ ([0-9]+),([0-9]+),([0-9]+) ]] \
                && (( BASH_REMATCH[1] < 60 && BASH_REMATCH[2] > 200 && BASH_REMATCH[3] < 60 )); then
                pass "firefox: the page sees the left screen (1024x768, green), not its own (firefox-shared.png)"
            else
                fail "firefox: the page reports '$t'"
            fi
        else
            fail "firefox: the screen picker did not open (title: $(title_of org.mozilla.firefox))"
        fi
    else
        fail "firefox: the test page did not open"
    fi
    in_session 'pkill -f "[l]u-firefox-test" || true'
    sleep 2
fi

# ---------------------------------------------------------------- obs

if want obs; then
    in_session 'rm -rf ~/.config/obs-studio; mkdir -p ~/.config/obs-studio/basic/scenes ~/.config/obs-studio/basic/profiles/LevelUpTest'
    in_session 'cat > ~/.config/obs-studio/basic/scenes/LevelUpTest.json' < "$HERE/obs/LevelUpTest.json"
    in_session 'cat > ~/.config/obs-studio/user.ini; cp ~/.config/obs-studio/user.ini ~/.config/obs-studio/global.ini' < "$HERE/obs/user.ini"
    in_session 'cat > ~/.config/obs-studio/basic/profiles/LevelUpTest/basic.ini' < "$HERE/obs/basic.ini"
    in_session 'swaymsg -q workspace 4; swaymsg -q exec "obs --disable-shutdown-check --collection LevelUpTest --scene Scene"'
    if wait_in 40 'pgrep -x fuzzel'; then
        sleep 2
        shot obs-picker.png
        pass "obs: the PipeWire screen capture opens the Level-Up picker (obs-picker.png)"
        sess keys KEY_ENTER
        sleep 8
        shot obs-captured.png
        size="$(in_session 'grep -h "Size:" "$(ls -t ~/.config/obs-studio/logs/*.txt | head -n1)" | tail -n1')" || true
        g="$(green_part "$OUT/obs-captured.png")"
        if [[ "$size" == *"Size: 1024x768"* ]] && awk -v g="$g" 'BEGIN { exit !(g > 0.08) }'; then
            pass "obs: captures the left screen (stream 1024x768; its green fills $(awk -v g="$g" 'BEGIN { printf "%d", g * 100 }') % of OBS's window) (obs-captured.png)"
        else
            fail "obs: stream '$size', green part $g"
        fi
        in_session 'cp "$(ls -t ~/.config/obs-studio/logs/*.txt | head -n1)" ~/obs.log'
        in_session 'cat ~/obs.log' > "$OUT/obs.log" || true
    else
        fail "obs: the screen picker did not open"
    fi
    in_session 'pkill -x obs || true'
    sleep 2
fi

# ---------------------------------------------------------------- polkit (Media Writer)

# click_mw <dx> <dy>: a left click at that place inside Media Writer's window.
click_mw() { click_app org.fedoraproject.MediaWriter "$1" "$2"; }

if want polkit; then
    qemu-img create -q -f raw "$WORK/usb.img" 64M
    cat > "$WORK/usb.xml" <<EOF
<disk type='file' device='disk'>
  <driver name='qemu' type='raw'/>
  <source file='$WORK/usb.img'/>
  <target dev='sdz' bus='usb' removable='on'/>
</disk>
EOF
    virsh_ attach-device "$VM_NAME" "$WORK/usb.xml" --live >/dev/null
    USB_XML="$WORK/usb.xml"
    if wait_in 20 'lsblk -dno TRAN | grep -qx usb'; then
        dev="$(in_session 'lsblk -dpno NAME,TRAN | awk "\$2 == \"usb\" {print \$1}" | head -n1')"
        in_session 'head -c 4194304 /dev/urandom > ~/lu-test.iso; swaymsg -q workspace 5; swaymsg -q exec mediawriter'
        if wait_in 30 'swaymsg -t get_tree | grep -q "\"org.fedoraproject.MediaWriter\""'; then
            sleep 3
            click_mw 112 352     # "Select .iso file"
            click_mw 569 437     # Next
            click_mw 504 147     # Select...
            if wait_in 15 'swaymsg -t get_tree | grep -q "\"xdg-desktop-portal-gtk\""'; then
                sleep 2
                sess type "$(in_session 'echo ~/lu-test.iso')"
                sess keys KEY_ENTER
                sleep 3
                click_mw 569 437     # Write
                click_mw 444 304     # Write (erase confirmation)
                if wait_in 20 'swaymsg -t get_tree | grep -q "\"polkit-mate-authentication-agent-1\""'; then
                    sleep 1
                    shot polkit-prompt.png
                    pass "polkit: Media Writer asks for the password through the polkit agent (polkit-prompt.png)"
                    sess password "$U"
                    if wait_in 60 "[ \"\$(swaymsg -t get_tree -r | jq -r '[.. | objects | select(.app_id? == \"org.fedoraproject.MediaWriter\") | .name][0]')\" = Finished! ]" \
                        && in_session "sudo cmp -s -n 4194304 $dev ~/lu-test.iso"; then
                        shot mediawriter-finished.png
                        pass "polkit: after the password, Media Writer wrote the image to the USB stick ($dev matches)"
                    else
                        shot mediawriter-not-finished.png
                        fail "polkit: Media Writer did not finish writing"
                    fi
                else
                    shot polkit-no-prompt.png
                    fail "polkit: no password prompt (polkit-no-prompt.png)"
                fi
            else
                shot mediawriter-no-dialog.png
                fail "polkit: Media Writer's file dialog did not open (mediawriter-no-dialog.png)"
            fi
        else
            fail "polkit: Media Writer did not open"
        fi
        in_session 'pkill -x mediawriter || true; rm -f ~/lu-test.iso'
    else
        fail "polkit: the virtual USB stick did not show up in the VM"
    fi
fi

# ---------------------------------------------------------------- settings app (M4)

# The settings app's files back to the installer's first copies, and the screens as
# set up above, saved as the app's layout (a Sway reload would reset hand-set screens).
settings_reset() {
    in_session 'pkill -f "[s]ettings-app/main.js" || true; level-up-mirror stop
        d=~/.config/level-up/settings; s=~/.local/share/level-up/configs/level-up-settings
        rm -f $d/settings.json $d/sway-keys.conf $d/sway-workspaces.conf
        cp $s/kanshi.conf $s/swayidle.conf $d/
        swaymsg -q reload; sleep 1
        level-up-settings displays set Virtual-2 enable=1 mode=1024x768 scale=1 rotate=0 x=0 y=0 \
            Virtual-1 enable=1 mode=1280x800 scale=1 rotate=0 x=1024 y=0 >/dev/null
        swaymsg -q focus output Virtual-1'
}

# "x y" on the screen of the middle of the settings window's widget <name>, from the
# app's debug file (LEVEL_UP_SETTINGS_DEBUG): widget bounds inside the window.
settings_at() {
    local items
    items="$(in_session "cat /tmp/lu-settings-$U.json 2>/dev/null")" || return 1
    in_session 'swaymsg -t get_tree -r' | jq -r --argjson d "${items:-{\}}" --arg n "$1" '
        ([.. | objects | select(.app_id? == "org.levelup.Settings")][0]) as $w
        | $d.items[$n] as $r | select($w != null and $r != null)
        | "\($w.rect.x + $w.window_rect.x + $r[0] + $r[2] / 2 | floor) \($w.rect.y + $w.window_rect.y + $r[1] + $r[3] / 2 | floor)"'
}
wait_at() {
    local i p
    for (( i = 0; i < 20; i++ )); do
        p="$(settings_at "$1")"
        if [[ -n "$p" ]]; then printf '%s\n' "$p"; return 0; fi
        sleep 0.5
    done
    return 1
}
mouse_click() {
    in_session "swaymsg -q seat seat0 cursor set $1 $2; sleep 0.3; swaymsg -q seat seat0 cursor press button1
        sleep 0.1; swaymsg -q seat seat0 cursor release button1"
    sleep 1
}
# Click the middle of the settings window's widget <name>.
click_at() {
    local p cx cy
    p="$(wait_at "$1")" || return 1
    read -r cx cy <<< "$p"
    mouse_click "$cx" "$cy"
}
# Press at x1 y1, move to x2 y2, release, with the VM's PS/2 mouse through QEMU's
# monitor: Sway sends no motion to apps for "seat cursor" moves while a button is held.
# Pointer acceleration is flat meanwhile, so the mouse moves exactly that far.
hmp() { virsh_ qemu-monitor-command "$VM_NAME" --hmp "$1"; }
mouse_drag() {
    local ps2 tablet i
    ps2="$(hmp 'info mice' | sed -n 's/^[ *]*Mouse #\([0-9]*\): .*PS\/2.*/\1/p')"
    tablet="$(hmp 'info mice' | sed -n 's/^[ *]*Mouse #\([0-9]*\): .*Tablet.*/\1/p')"
    in_session "swaymsg -q input type:pointer accel_profile flat; swaymsg -q seat seat0 cursor set $1 $2"
    sleep 0.3
    hmp "mouse_set $ps2" >/dev/null
    hmp 'mouse_button 1' >/dev/null; sleep 0.2
    for (( i = 0; i < 10; i++ )); do
        hmp "mouse_move $(( ($3 - $1) / 10 )) $(( ($4 - $2) / 10 ))" >/dev/null; sleep 0.05
    done
    sleep 0.3
    hmp 'mouse_button 0' >/dev/null
    hmp "mouse_set $tablet" >/dev/null
    in_session 'swaymsg -q input type:pointer accel_profile adaptive'
    sleep 1
}
# Turn the VM mouse's wheel <clicks> times down (negative: up) at x y; GTK scrolls
# about 74 pixels a click. Sway's "seat cursor press button5" scrolls only a little.
mouse_wheel() {
    local ps2 tablet i dz=-1 n="$3"
    (( n < 0 )) && { dz=1; n=$(( -n )); }
    ps2="$(hmp 'info mice' | sed -n 's/^[ *]*Mouse #\([0-9]*\): .*PS\/2.*/\1/p')"
    tablet="$(hmp 'info mice' | sed -n 's/^[ *]*Mouse #\([0-9]*\): .*Tablet.*/\1/p')"
    in_session "swaymsg -q seat seat0 cursor set $1 $2"
    sleep 0.3
    hmp "mouse_set $ps2" >/dev/null
    for (( i = 0; i < n; i++ )); do hmp "mouse_move 0 0 $dz" >/dev/null; sleep 0.05; done
    hmp "mouse_set $tablet" >/dev/null
    sleep 1
}
settings_open() {
    in_session "rm -f /tmp/lu-settings-$U.json; swaymsg -q exec 'env LEVEL_UP_SETTINGS_DEBUG=/tmp/lu-settings-$U.json level-up-settings --page $1'"
}
# "x,y" of a screen in Sway's layout.
pos_of() { in_session "swaymsg -t get_outputs -r | jq -r '.[] | select(.name == \"$1\") | \"\(.rect.x),\(.rect.y)\"'"; }
count_app() { in_session "swaymsg -t get_tree -r | jq '[.. | objects | select(.app_id? == \"$1\")] | length'"; }

if want settings; then
    # No lock in the middle of the checks (swayidle comes back at the end).
    in_session 'pkill -x swayidle || true'
    if in_session 'pgrep -x swaylock' >/dev/null; then sess unlock "$U"; sleep 2; fi
    settings_reset
    # Displays in the window: drag the left screen past the right one, Apply, Keep.
    settings_open displays
    if a="$(wait_at screen:Virtual-2)" && b="$(wait_at screen:Virtual-1)"; then
        read -r x1 y1 <<< "$a"; read -r x2 y2 <<< "$b"
        mouse_drag "$x1" "$y1" "$(( x2 + 250 ))" "$y2"
        click_at apply
        if wait_at button:Keep >/dev/null; then
            shot settings-keep.png
            click_at button:Keep
        fi
        sleep 1
        l="$(pos_of Virtual-1) $(pos_of Virtual-2)"
        in_session 'swaymsg -q reload'; sleep 2
        if [[ "$l" == "0,0 1280,0" && "$(pos_of Virtual-1) $(pos_of Virtual-2)" == "$l" ]]; then
            pass "settings: drag-to-arrange in the window, Apply, Keep: Virtual-2 now right of Virtual-1, kept after a Sway reload (settings-keep.png)"
        else
            fail "settings: drag-to-arrange gave '$l' (want '0,0 1280,0'), after reload '$(pos_of Virtual-1) $(pos_of Virtual-2)'"
        fi
        # Drag it back and Apply, but answer nothing: after 15 seconds the old layout returns.
        read -r x1 y1 <<< "$(wait_at screen:Virtual-2)"; read -r x2 y2 <<< "$(wait_at screen:Virtual-1)"
        mouse_drag "$x1" "$y1" "$(( x2 - 250 ))" "$y2"
        click_at apply
        sleep 2
        mid="$(pos_of Virtual-1) $(pos_of Virtual-2)"
        sleep 16
        if [[ "$mid" == "1024,0 0,0" && "$(pos_of Virtual-1) $(pos_of Virtual-2)" == "0,0 1280,0" ]]; then
            pass "settings: an unanswered \"Keep these display settings?\" goes back after 15 seconds"
        else
            fail "settings: revert: during '$mid' (want '1024,0 0,0'), after '$(pos_of Virtual-1) $(pos_of Virtual-2)' (want '0,0 1280,0')"
        fi
    else
        fail "settings: the window did not open on Displays (no /tmp/lu-settings-$U.json)"
    fi
    in_session 'pkill -f "[s]ettings-app/main.js" || true'

    # Rotate: the left screen turns, the other moves to its new edge, kanshi keeps it.
    in_session 'level-up-settings displays set Virtual-1 x=0 y=0 Virtual-2 x=1280 y=0' >/dev/null
    in_session 'level-up-settings displays set Virtual-1 rotate=90' >/dev/null
    in_session 'swaymsg -q reload'; sleep 2
    r="$(in_session 'swaymsg -t get_outputs -r | jq -r ".[] | \"\(.name) \(.transform) \(.rect.x),\(.rect.y) \(.rect.width)x\(.rect.height)\"" | sort | tr "\n" " "')"
    if [[ "$r" == "Virtual-1 90 0,0 800x1280 Virtual-2 normal 800,0 1024x768 " ]]; then
        shot settings-rotated.png Virtual-1
        pass "settings: rotate Virtual-1 90 degrees; Virtual-2 moves to its edge; kept after a Sway reload"
    else
        fail "settings: rotate gave '$r'"
    fi
    in_session 'level-up-settings displays set Virtual-1 rotate=0' >/dev/null

    # Duplicate Virtual-1 on Virtual-2 (wl-mirror, full screen), then Extend again.
    in_session 'level-up-settings displays duplicate Virtual-1 Virtual-2' >/dev/null; sleep 2
    on="$(in_session 'swaymsg -t get_tree -r | jq -r "[.. | objects | select(.type? == \"output\")] | map(select([.. | objects | select(.app_id? == \"at.yrlf.wl_mirror\" and .fullscreen_mode == 1)] | length > 0) | .name) | join(\" \")"')"
    shot settings-duplicate.png Virtual-2
    in_session 'swaymsg -q reload'; sleep 2
    n="$(count_app at.yrlf.wl_mirror)"
    in_session 'level-up-settings displays extend' >/dev/null; sleep 1
    if [[ "$on" == "Virtual-2" && "$n" == 1 && "$(count_app at.yrlf.wl_mirror)" == 0 ]]; then
        pass "settings: Duplicate shows Virtual-1 full screen on Virtual-2 (one mirror, also after a reload); Extend stops it (settings-duplicate.png)"
    else
        fail "settings: duplicate: mirror on '$on' (want Virtual-2), mirrors after reload $n (want 1), after Extend $(count_app at.yrlf.wl_mirror) (want 0)"
    fi

    # A workspace per screen.
    in_session 'level-up-settings workspace 3 Virtual-2 && level-up-settings workspace 4 Virtual-1 && swaymsg -q reload' >/dev/null; sleep 2
    w="$(in_session 'swaymsg -q workspace number 3; swaymsg -q workspace number 4
        swaymsg -t get_workspaces -r | jq -r ".[] | select(.name == \"3\" or .name == \"4\") | \"\(.name)@\(.output)\"" | sort | tr "\n" " "
        swaymsg -q workspace number 1')"
    if [[ "$w" == "3@Virtual-2 4@Virtual-1 " ]]; then
        pass "settings: workspace 3 opens on Virtual-2 and workspace 4 on Virtual-1 (after a Sway reload)"
    else
        fail "settings: workspaces: '$w'"
    fi

    # A new key in the window: Super+Y for the terminal; Super+T then does nothing.
    settings_open keys
    if click_at 'key:$mod+t'; then
        sleep 1
        virsh_ send-key "$VM_NAME" --codeset linux KEY_LEFTMETA KEY_Y >/dev/null
        sleep 2
        in_session 'pkill -f "[s]ettings-app/main.js" || true'; sleep 1
        t0="$(count_app Alacritty)"
        virsh_ send-key "$VM_NAME" --codeset linux KEY_LEFTMETA KEY_T >/dev/null; sleep 2
        t1="$(count_app Alacritty)"
        virsh_ send-key "$VM_NAME" --codeset linux KEY_LEFTMETA KEY_Y >/dev/null; sleep 2
        t2="$(count_app Alacritty)"
        in_session 'pkill -x alacritty || true'
        if [[ "$t1" == "$t0" && "$t2" == "$(( t0 + 1 ))" ]] && in_session 'grep -qx "bindsym \$mod+y exec \$term" ~/.config/level-up/settings/sway-keys.conf'; then
            pass "settings: Terminal moved to Super+Y in the window (keys reach the app while it listens); Super+T no longer opens one"
        else
            fail "settings: keys: terminals $t0, after Super+T $t1 (want $t0), after Super+Y $t2 (want $(( t0 + 1 )))"
        fi
    else
        fail "settings: the window did not open on Keyboard"
    fi

    # Idle times and the power mode (placeholder driver in the VM: power-saver, balanced).
    in_session 'level-up-settings idle 120 300'; sleep 1
    i="$(in_session 'pgrep -u "$(id -u)" -a swayidle | grep -c -- "-C .*/level-up/settings/swayidle.conf"; grep -cE "^timeout (120|300) " ~/.config/level-up/settings/swayidle.conf' | tr '\n' ' ')"
    in_session 'pkill -x swayidle || true'
    pm="$(in_session 'swaymsg -q exec "level-up-settings power power-saver > /tmp/lu-power-'"$U"' 2>&1"; sleep 2; cat /tmp/lu-power-'"$U"'
        swaymsg -q exec "level-up-settings power balanced > /tmp/lu-power-'"$U"' 2>&1"; sleep 2; cat /tmp/lu-power-'"$U"'')"
    if [[ "$i" == "1 2 " ]]; then pass "settings: lock after 2 minutes, screens off after 5: swayidle restarted with the new file"
    else fail "settings: idle: '$i' (want '1 2 ')"; fi
    if [[ "$pm" == "power-saver "*$'\n'"balanced "* ]]; then
        pass "settings: power mode switches (power-saver, balanced) through power-profiles-daemon (placeholder driver; real effect unverified)"
    else
        fail "settings: power: $pm"
    fi
    if in_session 'pgrep -x swaynag' >/dev/null; then fail "settings: Sway shows a config error bar (swaynag)"
    else pass "settings: no Sway config errors after all the changes"; fi
    settings_reset
fi

if want maintenance; then
    in_session 'pkill -x swayidle || true'
    if in_session 'pgrep -x swaylock' >/dev/null; then sess unlock "$U"; sleep 2; fi
    # A clean start: no backup yet (a run for another user may have left one).
    in_session 'sudo systemctl disable --now level-up-backup.timer 2>/dev/null
        sudo rm -rf /var/lib/level-up/backup /var/lib/level-up/backup-status.json /etc/level-up/backup.conf /etc/level-up/backup.key
        sudo systemctl enable --now dnf5-automatic.timer 2>/dev/null; true'
    st="$(in_session 'level-up-maintenance status | jq -c "[.updates.installed, .backup.installed, .backup.enabled, .backup.folder]"')"
    if [[ "$st" == '[true,true,false,null]' ]]; then
        pass "maintenance: dnf5-automatic and the backup units are installed; backups start off"
    else
        fail "maintenance: status after install: $st"
    fi
    poll_prompt() { wait_in "${1:-20}" 'swaymsg -t get_tree | grep -q "\"polkit-mate-authentication-agent-1\""'; }
    in_session 'pkill -f "[s]ettings-app/main.js" || true'; sleep 1
    settings_open maintenance
    if wait_at maintenance:updates >/dev/null; then
        sleep 1
        shot maintenance-page.png
        # Updates off with the switch in the window: a password prompt first.
        click_at maintenance:updates
        if poll_prompt; then
            sleep 1
            shot maintenance-polkit.png
            sess password "$U"
            if wait_in 20 '[ "$(systemctl is-enabled dnf5-automatic.timer)" = disabled ]'; then
                pass "maintenance: the updates switch turns dnf5-automatic.timer off after a password prompt (maintenance-polkit.png)"
            else
                fail "maintenance: dnf5-automatic.timer still $(in_session 'systemctl is-enabled dnf5-automatic.timer')"
            fi
        else
            shot maintenance-no-prompt.png
            fail "maintenance: no password prompt for the updates switch (maintenance-no-prompt.png)"
        fi
        # Backups on with the switch: the same window within 5 minutes asks no more.
        click_at maintenance:backup
        if poll_prompt 4; then sleep 1; sess password "$U"; fi
        if wait_in 30 '[ "$(systemctl is-enabled level-up-backup.timer)" = enabled ] && sudo test -f /var/lib/level-up/backup/config'; then
            pass "maintenance: the backup switch makes an encrypted backup in /var/lib/level-up/backup and starts the daily timer"
        else
            fail "maintenance: backups not on: $(in_session 'systemctl is-enabled level-up-backup.timer; level-up-maintenance status | jq -c .backup')"
        fi
        # Back up now, from the window.
        in_session "head -c 300000 /dev/urandom | base64 > ~/lu-m5-$U.txt"
        t0="$(in_session 'date +%s')"
        click_at maintenance:now
        if poll_prompt 4; then sleep 1; sess password "$U"; fi
        if wait_in 120 "[ \"\$(jq -r 'select(.time >= $t0) | .result' /var/lib/level-up/backup-status.json 2>/dev/null)\" = ok ]"; then
            sleep 3
            shot maintenance-backup-done.png
            pass "maintenance: \"Back up now\" backs up /home and /etc ($(in_session 'jq -r "\"\(.total_files) files, snapshot \(.snapshot)\"" /var/lib/level-up/backup-status.json'); maintenance-backup-done.png)"
        else
            shot maintenance-backup-failed.png
            fail "maintenance: no backup after \"Back up now\": $(in_session 'cat /var/lib/level-up/backup-status.json 2>&1 | tr -d "\n"')"
        fi
        in_session 'pkill -f "[s]ettings-app/main.js" || true'
    else
        fail "maintenance: the window did not open on Maintenance"
    fi

    # Restore a deleted file into a new folder: same content, same owner.
    out="$(in_session "cp ~/lu-m5-$U.txt /tmp/lu-m5-orig-$U; rm ~/lu-m5-$U.txt; sudo rm -rf /var/tmp/lu-restore-$U
        sudo level-up-maintenance backup restore --path ~/lu-m5-$U.txt --target /var/tmp/lu-restore-$U >/dev/null
        sudo cmp /tmp/lu-m5-orig-$U /var/tmp/lu-restore-$U\$HOME/lu-m5-$U.txt && sudo stat -c %U /var/tmp/lu-restore-$U\$HOME/lu-m5-$U.txt
        sudo rm -rf /var/tmp/lu-restore-$U /tmp/lu-m5-orig-$U" 2>&1)" || true
    if [[ "$out" == "$U" ]]; then
        pass "maintenance: a deleted file comes back from the backup (same bytes, owner $U)"
    else
        fail "maintenance: restore: $out"
    fi

    # The timer starts a backup: a runtime drop-in makes it fire every minute.
    t1="$(in_session 'date +%s')"
    in_session 'sudo mkdir -p /run/systemd/system/level-up-backup.timer.d
        printf "[Timer]\nOnCalendar=\nOnCalendar=*:*:00\nRandomizedDelaySec=0\nPersistent=false\n" | sudo tee /run/systemd/system/level-up-backup.timer.d/test.conf >/dev/null
        sudo systemctl daemon-reload; sudo systemctl restart level-up-backup.timer'
    if wait_in 150 "[ \"\$(jq -r 'select(.time > $t1) | .result' /var/lib/level-up/backup-status.json 2>/dev/null)\" = ok ]"; then
        pass "maintenance: level-up-backup.timer starts a backup on time (test drop-in: every minute; $(in_session 'level-up-maintenance status | jq -r .backup.last.snapshots') kept)"
    else
        fail "maintenance: the timer did not back up: $(in_session 'systemctl list-timers level-up-backup.timer --no-pager | head -2 | tail -1; cat /var/lib/level-up/backup-status.json | tr -d "\n"')"
    fi
    in_session 'sudo rm -rf /run/systemd/system/level-up-backup.timer.d; sudo systemctl daemon-reload; sudo systemctl restart level-up-backup.timer' || true

    # Updates back on from the command line (another password prompt), then a check-only run.
    in_session "swaymsg -q exec 'level-up-settings updates on > /tmp/lu-maint-$U 2>&1'"
    if poll_prompt; then sleep 1; sess password "$U"; fi
    if wait_in 20 '[ "$(systemctl is-enabled dnf5-automatic.timer)" = enabled ]'; then
        pass "maintenance: \"level-up-settings updates on\" turns automatic updates back on ($(in_session "head -n1 /tmp/lu-maint-$U"))"
    else
        fail "maintenance: updates on: $(in_session "cat /tmp/lu-maint-$U")"
    fi
    if in_session 'sudo dnf5 automatic --no-downloadupdates --no-installupdates' > "$OUT/dnf5-automatic-check.txt" 2>&1; then
        pass "maintenance: dnf5-automatic reads Level-Up's settings and checks for updates (dnf5-automatic-check.txt)"
    else
        fail "maintenance: dnf5-automatic check failed (see $OUT/dnf5-automatic-check.txt)"
    fi
    # Back to the installer's state: backups off and none made.
    in_session "rm -f ~/lu-m5-$U.txt /tmp/lu-maint-$U; sudo systemctl disable --now level-up-backup.timer 2>/dev/null
        sudo rm -rf /var/lib/level-up/backup /var/lib/level-up/backup-status.json /etc/level-up/backup.conf /etc/level-up/backup.key; true"
fi

# ---------------------------------------------------------------- appearance

# The color of pixel <x>,<y> of a PNG, as rrggbb (lower case).
pixel() { magick "$1" -format "%[hex:p{$2,$3}]" info: | tr 'A-F' 'a-f' | cut -c1-6; }

if want appearance; then
    in_session 'pkill -x swayidle || true'
    if in_session 'pgrep -x swaylock' >/dev/null; then sess unlock "$U"; sleep 2; fi
    in_session 'pkill -f "[s]ettings-app/main.js" || true; level-up-theme apply level-up >/dev/null 2>&1
        level-up-theme wallpaper default >/dev/null 2>&1; level-up-theme lockscreen wallpaper >/dev/null 2>&1
        mkdir -p ~/Pictures; rm -f ~/Pictures/lu-test-*.png' || true
    for c in red:ff0000 blue:0000ff; do
        magick -size 640x400 "xc:#${c#*:}" "png:$WORK/lu-test-${c%%:*}.png"
        VM_USER="$U" "$VM" ssh "cat > ~/Pictures/lu-test-${c%%:*}.png" < "$WORK/lu-test-${c%%:*}.png"
    done

    # The bar: the original layout (menu and clock left, workspaces middle, tray,
    # network, sound, battery right).
    shot appearance-start.png
    magick "$OUT/appearance-start.png" -crop 1280x30+0+0 "$OUT/appearance-bar.png"
    l="$(in_session 'grep -v "^[[:space:]]*//" ~/.config/waybar/config.jsonc | jq -c "[.\"modules-left\", .\"modules-center\", .\"modules-right\"]"')"
    if [[ "$l" == '[["custom/power","clock"],["sway/workspaces","sway/mode"],["tray","network","pulseaudio","battery"]]' ]] \
        && [[ "$(pixel "$OUT/appearance-start.png" 400 5)" == 7b5cff ]]; then
        pass "bar: menu and clock left, workspaces middle, tray, network, sound, battery right (appearance-bar.png)"
    else
        fail "bar: modules $l, color $(pixel "$OUT/appearance-start.png" 400 5)"
    fi

    # A theme card clicked in the window changes the whole desktop.
    settings_open appearance
    if wait_at theme:gruvbox >/dev/null; then
        sleep 1
        shot settings-appearance.png
        click_at theme:gruvbox
        if wait_in 15 '[ "$(level-up-theme current)" = gruvbox ]'; then
            sleep 2
            shot appearance-gruvbox.png
            p="$(pixel "$OUT/appearance-gruvbox.png" 400 5)"
            if [[ "$p" == fe8019 ]]; then
                pass "appearance: the Gruvbox card in the window changes the theme; the bar is orange (appearance-gruvbox.png)"
            else
                fail "appearance: Gruvbox applied, but the bar is #$p (want #fe8019)"
            fi
            # Icons follow the theme: GTK uses a Level-Up slot whose folders are Papirus's orange ones.
            icons="$(in_session 'echo "$(gsettings get org.gnome.desktop.interface icon-theme) $(readlink "$(readlink -f ~/.local/share/icons/Level-Up)/48x48/places/folder.svg")"')"
            re="^'Level-Up-[AB]' /usr/share/icons/Papirus/48x48/places/folder-orange\.svg$"
            if [[ "$icons" =~ $re ]]; then
                pass "appearance: the icons follow the theme (Papirus, orange folders for Gruvbox)"
            else
                fail "appearance: icon theme and folder after Gruvbox: $icons"
            fi
        else
            fail "appearance: clicking the Gruvbox card did not change the theme ($(in_session 'level-up-theme current'))"
        fi
        # Wallpaper from the window's file picker: scroll down to it, type the path, Enter.
        read -r wx wy <<< "$(wait_at theme:level-up)"
        mouse_wheel "$wx" "$wy" 15
        click_at wallpaper:choose
        if wait_in 10 'swaymsg -t get_tree -r | jq -e "[.. | objects | select(.app_id? == \"xdg-desktop-portal-gtk\")] | length > 0" >/dev/null'; then
            sleep 1
            sess type "/home/$U/Pictures/lu-test-red.png"
            sleep 0.5; sess keys KEY_ENTER
            wait_in 5 'grep -q "^wallpaper=wallpaper-" ~/.config/level-up/backgrounds/backgrounds.conf' || sess keys KEY_ENTER
            if wait_in 15 'grep -q "^wallpaper=wallpaper-.*\.png$" ~/.config/level-up/backgrounds/backgrounds.conf'; then
                sleep 2
                shot appearance-wallpaper.png
                p="$(pixel "$OUT/appearance-wallpaper.png" 5 775)"
                if [[ "$p" == ff0000 && "$(in_session 'level-up-theme current')" == gruvbox ]]; then
                    pass "appearance: an image picked in the window's file picker is the wallpaper (red corner); the theme stays (appearance-wallpaper.png)"
                else
                    fail "appearance: wallpaper set, but the corner is #$p (want #ff0000)"
                fi
            else
                fail "appearance: the file picker did not set the wallpaper ($(in_session 'cat ~/.config/level-up/backgrounds/backgrounds.conf 2>&1 | tail -n2 | tr "\n" " "'))"
            fi
        else
            fail "appearance: Choose Image did not open a file picker"
        fi
    else
        fail "appearance: the window did not open on Appearance"
    fi
    in_session 'pkill -f "[s]ettings-app/main.js" || true'

    # Lock screen from Thunar's "Set as Lock Screen" (the command it runs), with a notification.
    n="$(in_session 'grep -c "<command>level-up-background \(wallpaper\|lockscreen\) %f</command>" ~/.config/Thunar/uca.xml')"
    in_session 'makoctl dismiss -a; level-up-background lockscreen ~/Pictures/lu-test-blue.png' >/dev/null 2>&1 || true
    sleep 1
    note="$(in_session 'makoctl list | sed -n 1p' 2>/dev/null || true)"
    if [[ "$n" == 2 ]] && in_session 'grep -q "^image=.*/backgrounds/lockscreen-.*\.png$" ~/.config/level-up/theme/swaylock.conf' \
        && [[ "$note" == *": Lock screen changed" ]]; then
        pass "appearance: Thunar's two actions are installed; Set as Lock Screen changes the lock screen and says so"
    else
        fail "appearance: Thunar actions $n (want 2), notification '$note', swaylock: $(in_session 'grep "^image\|^color" ~/.config/level-up/theme/swaylock.conf')"
    fi
    # swayidle is stopped here, so start the lock screen the way the menu's Lock does.
    in_session 'swaymsg -q exec "swaylock -f -C ~/.config/level-up/theme/swaylock.conf"'
    if wait_in 10 'pgrep -x swaylock'; then
        sleep 2
        sess vmshot "$OUT/appearance-lock.png" 0
        p="$(pixel "$OUT/appearance-lock.png" 10 10)"
        if [[ "$p" == 0000ff ]]; then
            pass "appearance: the lock screen shows the chosen image (appearance-lock.png)"
        else
            fail "appearance: the lock screen corner is #$p (want #0000ff)"
        fi
        sess unlock "$U"; sleep 2
    else
        fail "appearance: the screen did not lock"
    fi

    # Back to the defaults; the copies go.
    in_session 'level-up-theme wallpaper default >/dev/null 2>&1; level-up-theme lockscreen wallpaper >/dev/null 2>&1
        level-up-theme apply level-up >/dev/null 2>&1; rm -f ~/Pictures/lu-test-*.png; true'
    if [[ -z "$(in_session 'ls ~/.config/level-up/backgrounds/ | grep -v "^backgrounds.conf$" || true')" ]] \
        && in_session 'grep -q "^image=.*/wallpapers/level-up.png$" ~/.config/level-up/theme/swaylock.conf'; then
        pass "appearance: back to the theme's wallpaper and lock screen; the copies are removed"
    else
        fail "appearance: reset left $(in_session 'ls ~/.config/level-up/backgrounds/')"
    fi
    in_session 'swaymsg -q output Virtual-2 bg "#00ff00" solid_color'
fi

# ---------------------------------------------------------------- end

# A time limit: once this ssh call hung for two hours.
timeout 120 env VM_USER="$U" "$VM" ssh 'sudo ausearch -m avc -ts boot 2>/dev/null || true' < /dev/null > "$OUT/selinux-denials.txt" || echo "denied: could not read the audit log" >> "$OUT/selinux-denials.txt"
if grep -q denied "$OUT/selinux-denials.txt"; then
    fail "SELinux denials since boot (see $OUT/selinux-denials.txt)"
else
    pass "no SELinux denials since boot"
fi
in_session 'pgrep -u "$(id -u)" -x swayidle >/dev/null || swaymsg -q exec "swayidle -w -C ~/.config/level-up/settings/swayidle.conf"' || true

echo
echo "Desktop: $PASS passed, $FAIL failed. Evidence: $OUT"
(( FAIL == 0 ))
