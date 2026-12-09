#!/usr/bin/env bash
# Run the Theme Manager tests in the test VM. Nothing is installed or tested on
# this machine: it copies the working tree into the VM, runs run.sh and live.sh
# there, and copies the screenshots back.
#
# Usage: tests/theme-manager/run-in-vm.sh [--install] [--unit-only] [--out <dir>]
#   --install    only install the packages M1 needs, in the VM (sudo dnf), then stop
#   --unit-only  skip the live Sway test
#   --out <dir>  where to put the screenshots
#                (default: ${XDG_STATE_HOME:-$HOME/.local/state}/level-up-test-vm/theme-manager)
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
VM="$ROOT/tests/vm/vm.sh"
OUT="${XDG_STATE_HOME:-$HOME/.local/state}/level-up-test-vm/theme-manager"
INSTALL=0
LIVE=1

# What M1 needs on a Fedora Server 45 base, and the test-only tools.
PACKAGES=(sway swaybg waybar fuzzel mako swaylock Thunar alacritty btop
    google-noto-sans-mono-fonts google-noto-sans-fonts fontawesome-7-free-fonts
    dconf gsettings-desktop-schemas mesa-dri-drivers
    papirus-icon-theme papirus-icon-theme-dark papirus-icon-theme-light)
TEST_PACKAGES=(grim jq libnotify ShellCheck)

while (( $# )); do
    case "$1" in
        --install)   INSTALL=1; shift ;;
        --unit-only) LIVE=0; shift ;;
        --out)       OUT="${2:?}"; shift 2 ;;
        *)           sed -n '2,12p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 1 ;;
    esac
done

"$VM" start
if (( INSTALL )); then
    "$VM" ssh "sudo dnf -y -q --setopt=install_weak_deps=False install ${PACKAGES[*]} ${TEST_PACKAGES[*]}"
    exit 0
fi

echo "Copying the working tree into the VM..."
git -C "$ROOT" ls-files -co --exclude-standard -z \
    | tar -C "$ROOT" --null -T - -cf - \
    | "$VM" ssh 'rm -rf ~/level-up && mkdir -p ~/level-up && tar -xf - -C ~/level-up'

rc=0
"$VM" ssh "cd ~/level-up && LEVEL_UP_FORBIDDEN_NAMES=$(printf '%q' "$(id -un)") tests/theme-manager/run.sh" || rc=1
if (( LIVE )); then
    "$VM" ssh 'cd ~/level-up && tests/theme-manager/live.sh --out ~/level-up-live' || rc=1
    mkdir -p "$OUT"
    "$VM" ssh 'tar -cf - -C ~/level-up-live .' | tar -xf - -C "$OUT"
    echo "Screenshots and results: $OUT"
fi
exit "$rc"
