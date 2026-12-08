#!/usr/bin/env bash
# Run the installer unit tests (run.sh) in the test VM. Nothing is installed or
# tested on this machine: it copies the working tree into the VM and runs them there.
# Most config checks need the Level-Up packages in the VM, so run this after an
# install (vm-e2e.sh), or they are skipped.
#
# Usage: tests/installer/run-in-vm.sh
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
VM="$ROOT/tests/vm/vm.sh"

"$VM" start
echo "Copying the working tree into the VM..."
git -C "$ROOT" ls-files -co --exclude-standard -z \
    | tar -C "$ROOT" --null -T - -cf - \
    | "$VM" ssh 'rm -rf ~/level-up-tests && mkdir -p ~/level-up-tests && tar -xf - -C ~/level-up-tests'
"$VM" ssh "cd ~/level-up-tests && LEVEL_UP_FORBIDDEN_NAMES=$(printf '%q' "$(id -un)") tests/installer/run.sh"
