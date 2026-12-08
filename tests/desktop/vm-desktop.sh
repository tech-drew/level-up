#!/usr/bin/env bash
# shellcheck disable=SC2016 # the single-quoted commands run in the VM, which expands them
# Live desktop test (M3) in the test VM, with two screens. Nothing is installed or
# tested on this machine: it only runs virsh, ssh and ImageMagick here. The VM must
# have Level-Up installed for the user (tests/installer/vm-e2e.sh, or a snapshot).
#
# It logs the user in at the login screen, then checks (screenshots in --out):
#   session     Waybar, Mako, the polkit agent, swayidle and the battery alerts run;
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
        *)      sed -n '2,26p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 1 ;;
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
    out="$(in_session 'for p in waybar mako "polkit-mate-authentication-agent-1" "swayidle -w" level-up-battery-watch; do
            pgrep -u "$(id -u)" -f "$p" | grep -vqx "$$" || echo "not running: $p"
        done
        systemctl --user -q is-active level-up-session.target graphical-session.target || echo "graphical-session.target is not active"')"
    if [[ -z "$out" ]]; then pass "session: Waybar, Mako, polkit agent, swayidle, battery alerts run; graphical-session.target is active"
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

# ---------------------------------------------------------------- end

VM_USER="$U" "$VM" ssh 'sudo ausearch -m avc -ts boot 2>/dev/null || true' > "$OUT/selinux-denials.txt"
if grep -q denied "$OUT/selinux-denials.txt"; then
    fail "SELinux denials since boot (see $OUT/selinux-denials.txt)"
else
    pass "no SELinux denials since boot"
fi
in_session 'swaymsg -q exec "swayidle -w"' || true

echo
echo "Desktop: $PASS passed, $FAIL failed. Evidence: $OUT"
(( FAIL == 0 ))
