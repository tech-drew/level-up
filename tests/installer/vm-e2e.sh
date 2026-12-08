#!/usr/bin/env bash
# shellcheck disable=SC2016 # the single-quoted commands run in the VM, which expands them
# End-to-end installer test in the test VM. Nothing is installed or tested on this
# machine. From snapshot clean-install it:
#   1. runs the one-liner as the VM user (setup.sh piped into bash)
#   2. checks that dnf only knows Fedora's repositories
#   3. runs it again and checks that nothing changed (installer says 0 changes,
#      and a fingerprint of packages, system files, home files and settings is equal)
#   4. does the same for a second, differently named user
#   5. checks that neither user's files name the other user
#   6. reboots to the login screen, logs each user in by typing at tuigreet, and
#      checks the themed Sway session (screenshots of the login screen and desktops)
#
# Usage: tests/installer/vm-e2e.sh [--github <ref>] [--out <dir>] [--login-only]
#   default        install this checkout's current branch (committed work) through a
#                  git bundle copied into the VM: LEVEL_UP_REPO=<bundle>
#   --github <ref> run the real one-liner from GitHub: setup.sh from <ref>, LEVEL_UP_REF=<ref>
#   --out <dir>    where to put screenshots and logs
#                  (default: ${XDG_STATE_HOME:-$HOME/.local/state}/level-up-test-vm/installer)
#   --login-only   skip the install (steps 1-5): test the login on the VM as it is
#
# Settings: SECOND_USER (default: qa-second). The test users get random passwords for
# the login test; they are never printed or saved.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
VM="$ROOT/tests/vm/vm.sh"
VM_NAME="${VM_NAME:-level-up-test}"
URI="qemu:///session"
OUT="${XDG_STATE_HOME:-$HOME/.local/state}/level-up-test-vm/installer"
GITHUB_REF=""
LOGIN_ONLY=0
SECOND_USER="${SECOND_USER:-qa-second}"
FIRST_USER=""
PASS=0
FAIL=0

while (( $# )); do
    case "$1" in
        --github) GITHUB_REF="${2:?}"; shift 2 ;;
        --out)    OUT="${2:?}"; shift 2 ;;
        --login-only) LOGIN_ONLY=1; shift ;;
        *)        sed -n '2,23p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 1 ;;
    esac
done

pass() { PASS=$((PASS + 1)); echo "ok    $1"; }
fail() { FAIL=$((FAIL + 1)); echo "FAIL  $1"; }
as_user() { local u="$1"; shift; VM_USER="$u" "$VM" ssh "$@"; }
first() { as_user "$FIRST_USER" "$@"; }
virsh_() { virsh -c "$URI" "$@"; }

mkdir -p "$OUT"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# ---------------------------------------------------------------- set up

install_part() {
echo "== Reverting the VM to clean-install"
"$VM" stop
"$VM" revert clean-install
"$VM" start
FIRST_USER="$("$VM" ssh 'id -un')"

if [[ -z "$GITHUB_REF" ]]; then
    branch="$(git -C "$ROOT" symbolic-ref --short HEAD)"
    git -C "$ROOT" bundle create -q "$WORK/level-up.bundle" "refs/heads/$branch"
    first 'cat > ~/level-up.bundle' < "$WORK/level-up.bundle"
    first 'cat > ~/setup.sh' < "$ROOT/setup.sh"
    echo "Installing branch $branch ($(git -C "$ROOT" rev-parse --short HEAD)) through a git bundle."
    # The one-liner, with the script and the repository coming from files instead of GitHub.
    ONE_LINER="cat ~/setup.sh | LEVEL_UP_REPO=\$HOME/level-up.bundle LEVEL_UP_REF=$branch LEVEL_UP_YES=1 bash"
    SHARE="sudo install -m 644 ~/level-up.bundle ~/setup.sh /tmp/"
else
    echo "Installing from GitHub, ref $GITHUB_REF."
    ONE_LINER="curl -fsSL https://raw.githubusercontent.com/tech-drew/level-up/$GITHUB_REF/setup.sh | LEVEL_UP_REF=$GITHUB_REF LEVEL_UP_YES=1 bash"
    SHARE="true"
fi
echo "One-liner: $ONE_LINER"

# What must not change on a second run: packages, Level-Up's system files, the
# boot target and login screen, the user's login shell, the files in the home
# folder (except Level-Up's logs and caches), and the user's settings (dconf).
fingerprint() {
    as_user "$1" 'set -e
        rpm -qa | sort | sha256sum
        sudo sha256sum /etc/greetd/config.toml /usr/local/bin/level-up-session
        systemctl get-default; readlink /etc/systemd/system/display-manager.service
        getent passwd "$(id -un)" | cut -d: -f7
        sudo stat -c "%U %a %n" /var/cache/tuigreet
        cd ~ && find . -path ./.local/state/level-up -prune -o -path ./.cache -prune \
            -o -path ./.local/share/level-up/.git -prune -o \( -type f -o -type l \) -print0 \
            | sort -z | xargs -0 sha256sum 2>/dev/null | sha256sum
        dconf dump / | sha256sum'
}

# install <user> <run-number>: run the one-liner and save its output.
install_as() {
    local u="$1" n="$2" rc=0 log="$OUT/install-$1-run$2.txt"
    as_user "$u" "$ONE_LINER" > "$log" 2>&1 || rc=$?
    if (( rc == 0 )); then
        pass "one-liner run $n as $u finished ($(grep -E '^Done:' "$log"))"
    else
        fail "one-liner run $n as $u failed (exit $rc); see $log"
        tail -n 30 "$log"
        exit 1
    fi
}

# ---------------------------------------------------------------- install, twice, two users

check_user() {
    local u="$1" a b
    install_as "$u" 1
    a="$(fingerprint "$u")"
    install_as "$u" 2
    b="$(fingerprint "$u")"
    if grep -qx 'Done: 0 changes. Everything was already up to date.' "$OUT/install-$u-run2.txt" && [[ "$a" == "$b" ]]; then
        pass "second run as $u changes nothing (installer and fingerprint agree)"
    else
        fail "second run as $u changed something"
        diff <(echo "$a") <(echo "$b") || true
    fi
}

echo "== First user: $FIRST_USER"
check_user "$FIRST_USER"

repos="$(first 'dnf repolist --enabled' | tee "$OUT/dnf-repolist.txt" | awk 'NR > 1 {print $1}' | sort | tr '\n' ' ')"
if [[ "$repos" == "fedora fedora-cisco-openh264 updates " ]]; then
    pass "dnf repolist shows only Fedora's repositories: $repos"
else
    fail "unexpected repositories: $repos"
fi

echo "== Second user: $SECOND_USER"
# Test VM only: a second user with an SSH key and passwordless sudo, like the first.
first "$SHARE; sudo useradd -m -G wheel '$SECOND_USER' \
    && echo '$SECOND_USER ALL=(ALL) NOPASSWD: ALL' | sudo tee /etc/sudoers.d/90-test-second >/dev/null \
    && sudo install -d -o '$SECOND_USER' -g '$SECOND_USER' -m 700 ~$SECOND_USER/.ssh \
    && sudo install -o '$SECOND_USER' -g '$SECOND_USER' -m 600 ~/.ssh/authorized_keys ~$SECOND_USER/.ssh/"
if [[ -z "$GITHUB_REF" ]]; then
    as_user "$SECOND_USER" 'cp /tmp/level-up.bundle /tmp/setup.sh ~/'
fi
check_user "$SECOND_USER"

# Each user's files, without the Level-Up clone itself (its test tools name the
# test users; run.sh scans the shipped files), caches and SSH keys.
scan_home() {
    first "sudo find /home/$1 -path /home/$1/.local/share/level-up -prune -o -path /home/$1/.cache -prune \
        -o -path /home/$1/.ssh -prune -o -type f -print0 | sudo xargs -0 grep -IlwF -e '$2' 2>/dev/null" || true
}
leak="$(scan_home "$SECOND_USER" "$FIRST_USER"; scan_home "$FIRST_USER" "$SECOND_USER")"
if [[ -z "$leak" ]]; then
    pass "neither user's files contain the other user's name"
else
    fail "user names leaked across homes:"$'\n'"$leak"
fi

}

if (( LOGIN_ONLY )); then
    "$VM" start
    FIRST_USER="$("$VM" ssh 'id -un')"
else
    install_part
fi

# ---------------------------------------------------------------- login screen and Sway

# Type text into the VM's console, one key at a time (letters, digits and '-').
type_text() {
    local text="$1" i ch key
    for (( i = 0; i < ${#text}; i++ )); do
        ch="${text:i:1}"
        case "$ch" in
            [a-z]) key="KEY_${ch^^}" ;;
            [0-9]) key="KEY_$ch" ;;
            -) key="KEY_MINUS" ;;
            *) echo "type_text: cannot type '$ch'" >&2; return 1 ;;
        esac
        virsh_ send-key "$VM_NAME" --codeset linux "$key" >/dev/null
        sleep 0.05
    done
}
press_enter() { virsh_ send-key "$VM_NAME" --codeset linux KEY_ENTER >/dev/null; }

screenshot_vm() {
    virsh_ screenshot "$VM_NAME" "$WORK/shot" --screen 0 >/dev/null
    magick "$WORK/shot" "$1"
}

wait_for() {
    local what="$1" cmd="$2" i
    for i in $(seq 1 60); do
        if first "$cmd" >/dev/null 2>&1; then return 0; fi
        sleep 2
    done
    fail "timed out waiting for $what"
    return 1
}

# The pixel at x,y of a PNG as rrggbb.
pixel() { magick "$1" -format "%[hex:p{$2,$3}]" info: | cut -c1-6 | tr 'A-F' 'a-f'; }
close_to() {
    local a="$1" b="$2" i d
    for i in 0 2 4; do
        d=$(( 16#${a:i:2} - 16#${b:i:2} ))
        (( d < 0 )) && d=$(( -d ))
        (( d <= 6 )) || return 1
    done
}

login_as() {
    local u="$1" pw="$2" uid rt shot accent px
    uid="$(as_user "$u" 'id -u')"
    rt="/run/user/$uid"
    wait_for "tuigreet" 'pgrep -x tuigreet'
    sleep 3
    # tuigreet remembers the last user; Esc (its "Reset" key) goes back to the user name.
    virsh_ send-key "$VM_NAME" --codeset linux KEY_ESC >/dev/null
    sleep 1
    screenshot_vm "$OUT/login-screen-$u.png"
    type_text "$u"; press_enter; sleep 1
    type_text "$pw"; press_enter
    # sudo: the first user runs this check and cannot read another user's runtime folder.
    if ! wait_for "Sway for $u" "pgrep -u $uid -x waybar && sudo sh -c 'ls $rt/wayland-? $rt/sway-ipc.*'"; then
        first "sudo cat /home/$u/.local/state/level-up/sway.log" > "$OUT/sway-$u.log" 2>&1 || true
        return 1
    fi
    pass "tuigreet logged $u in to Sway, and Waybar runs"
    sleep 4
    as_user "$u" 'export XDG_RUNTIME_DIR=/run/user/$(id -u); export WAYLAND_DISPLAY=$(basename $(ls $XDG_RUNTIME_DIR/wayland-? | head -n1))
        export SWAYSOCK=$(ls $XDG_RUNTIME_DIR/sway-ipc.* | head -n1)
        grim -o "$(swaymsg -t get_outputs -r | jq -r ".[0].name")" ~/desktop.png
        swaymsg -q exec alacritty; sleep 4
        grim -o "$(swaymsg -t get_outputs -r | jq -r ".[0].name")" ~/terminal.png
        swaymsg -q exec gnome-calculator; sleep 6
        grim -o "$(swaymsg -t get_outputs -r | jq -r ".[0].name")" ~/gtk4.png
        swaymsg -t get_tree -r > ~/tree.json
        ps -o comm= --ppid "$(pgrep -n -u "$(id -u)" -x alacritty)" > ~/alacritty-child.txt
        ps -eZ -u "$(id -u)" | grep -w sway > ~/sway-label.txt'
    as_user "$u" 'cat ~/desktop.png' > "$OUT/desktop-$u.png"
    as_user "$u" 'cat ~/terminal.png' > "$OUT/terminal-$u.png"
    as_user "$u" 'cat ~/gtk4.png' > "$OUT/gtk4-calculator-$u.png"
    as_user "$u" 'cat ~/sway-label.txt' > "$OUT/sway-selinux-$u.txt"

    accent="$(as_user "$u" 'grep "^accent=" ~/.config/level-up/theme/palette.conf' | cut -d'#' -f2)"
    shot="$OUT/desktop-$u.png"
    px="$(pixel "$shot" "$(( $(magick "$shot" -format %w info:) * 3 / 4 ))" 4)"
    if close_to "$px" "$accent"; then
        pass "$u's Waybar has the theme's accent color (#$px, theme #$accent)"
    else
        fail "$u's Waybar color #$px is not the theme's accent #$accent"
    fi
    if as_user "$u" 'grep -q "\"app_id\": \"org.gnome.Calculator\"" ~/tree.json'; then
        pass "$u: a GTK 4 app (GNOME Calculator) opens (screenshot: gtk4-calculator-$u.png)"
    else
        fail "$u: GNOME Calculator did not open"
    fi
    if as_user "$u" 'grep -q "\"app_id\": \"Alacritty\"" ~/tree.json && grep -qx zsh ~/alacritty-child.txt'; then
        pass "$u: Alacritty opens and runs Zsh after Fastfetch"
    else
        fail "$u: Alacritty or its shell is not right: $(as_user "$u" 'cat ~/alacritty-child.txt')"
    fi
    if grep -q 'unconfined_u:unconfined_r:unconfined_t' "$OUT/sway-selinux-$u.txt"; then
        pass "$u's session has the normal SELinux user context"
    else
        fail "$u's session SELinux context: $(cat "$OUT/sway-selinux-$u.txt")"
    fi
    # Log out: back to the login screen.
    as_user "$u" 'SWAYSOCK=$(ls /run/user/$(id -u)/sway-ipc.* | head -n1) swaymsg -q exit' || true
    sleep 3
}

echo "== Login screen"
random_pw() { local s; s="$(LC_ALL=C tr -dc 'a-z0-9' < <(head -c 4096 /dev/urandom))"; printf '%s' "${s:0:24}"; }
pw1="$(random_pw)"
pw2="$(random_pw)"
printf '%s:%s\n%s:%s\n' "$FIRST_USER" "$pw1" "$SECOND_USER" "$pw2" | first 'sudo chpasswd'
first 'sudo systemctl reboot' || true
sleep 10
"$VM" start >/dev/null
if [[ "$(first 'systemctl get-default; systemctl is-active greetd')" == $'graphical.target\nactive' ]]; then
    pass "the VM boots to graphical.target with greetd running"
else
    fail "greetd is not running after boot"
fi
login_as "$FIRST_USER" "$pw1" || true
login_as "$SECOND_USER" "$pw2" || true
first 'sudo journalctl -b -u greetd --no-pager' > "$OUT/greetd-journal.txt" 2>&1 || true
first 'sudo ausearch -m avc -ts boot 2>/dev/null || true' > "$OUT/selinux-denials.txt"
if [[ ! -s "$OUT/selinux-denials.txt" ]] || ! grep -q 'denied' "$OUT/selinux-denials.txt"; then
    pass "no SELinux denials since boot"
else
    fail "SELinux denials since boot (see $OUT/selinux-denials.txt)"
fi

echo
echo "End-to-end: $PASS passed, $FAIL failed. Evidence: $OUT"
(( FAIL == 0 ))
