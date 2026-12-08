#!/usr/bin/env bash
# Level-Up test VM helper: a clean Fedora Server 45 VM for testing installs.
# Runs as a normal user (libvirt session mode); no root needed.
#
# Usage:
#   tests/vm/vm.sh create <fedora-server-45.iso>   Unattended install, then snapshot "clean-install"
#   tests/vm/vm.sh start | stop                    Boot (waits for SSH) / shut down
#   tests/vm/vm.sh ssh [command...]                Shell or command in the VM as the test user
#   tests/vm/vm.sh snap <name>                     Take a snapshot
#   tests/vm/vm.sh revert <name>                   Go back to a snapshot
#   tests/vm/vm.sh snaps                           List snapshots
#   tests/vm/vm.sh view                            Open the VM screen (two displays)
#
# Settings (environment variables, defaults shown in the code below):
#   VM_NAME VM_USER VM_CPUS VM_RAM_MB VM_DISK_GB VM_SSH_PORT VM_SSH_KEY
set -euo pipefail

VM_NAME="${VM_NAME:-level-up-test}"
VM_USER="${VM_USER:-lvtest}"
VM_CPUS="${VM_CPUS:-8}"
VM_RAM_MB="${VM_RAM_MB:-12288}"
VM_DISK_GB="${VM_DISK_GB:-40}"
VM_SSH_PORT="${VM_SSH_PORT:-2222}"
URI="qemu:///session"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/level-up-test-vm"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

die() { echo "vm.sh: $*" >&2; exit 1; }
virsh_() { virsh -c "$URI" "$@"; }

pubkey() {
    local k
    for k in "${VM_SSH_KEY:-}" "$HOME/.ssh/id_ed25519.pub" "$HOME/.ssh/id_rsa.pub"; do
        [[ -n "$k" && -f "$k" ]] && { echo "$k"; return; }
    done
    die "no SSH public key found; set VM_SSH_KEY to a .pub file"
}

vm_ssh() {
    local key
    key="$(pubkey)"
    mkdir -p "$STATE_DIR"
    ssh -p "$VM_SSH_PORT" -i "${key%.pub}" \
        -o UserKnownHostsFile="$STATE_DIR/known_hosts" \
        -o StrictHostKeyChecking=accept-new -o ConnectTimeout=5 \
        "$VM_USER@127.0.0.1" "$@"
}

wait_ssh() {
    for _ in $(seq 1 60); do
        vm_ssh -o BatchMode=yes true 2>/dev/null && return 0
        sleep 3
    done
    die "VM did not answer on SSH port $VM_SSH_PORT"
}

cmd_create() {
    local iso="${1:-}" ks key
    [[ -f "$iso" ]] || die "usage: vm.sh create <fedora-server-45.iso>"
    virsh_ dominfo "$VM_NAME" >/dev/null 2>&1 && die "VM '$VM_NAME' already exists"
    key="$(pubkey)"
    mkdir -p "$STATE_DIR"
    WORK="$(mktemp -d)"
    trap 'rm -rf "$WORK"' EXIT
    ks="$WORK/kickstart.ks"
    sed -e "s|@VM_USER@|$VM_USER|g" \
        -e "s|@VM_HOSTNAME@|$VM_NAME|g" \
        -e "s|@SSH_PUBKEY@|$(cat "$key")|g" \
        "$HERE/kickstart.ks.in" > "$ks"

    echo "Installing Fedora Server into '$VM_NAME' (unattended, about 10-20 min)."
    echo "Log: $STATE_DIR/install.log"
    virt-install --connect "$URI" \
        --name "$VM_NAME" \
        --osinfo fedora-unknown \
        --vcpus "$VM_CPUS" --memory "$VM_RAM_MB" \
        --cpu host-passthrough \
        --boot firmware=bios \
        --disk "size=$VM_DISK_GB,format=qcow2,bus=virtio" \
        --location "$iso" \
        --initrd-inject "$ks" \
        --extra-args "inst.ks=file:/kickstart.ks inst.text console=ttyS0,115200" \
        --network "user,backend.type=passt,portForward0.proto=tcp,portForward0.range0.start=$VM_SSH_PORT,portForward0.range0.to=22" \
        --video "model.type=virtio,model.heads=2" \
        --graphics spice \
        --noautoconsole --wait -1 >"$STATE_DIR/install.log" 2>&1 \
        || die "install failed; see $STATE_DIR/install.log"

    # virt-install boots the new system once. Wait for SSH (this proves the
    # install worked and creates the SSH host keys), then shut down cleanly
    # so the snapshot keeps the same host keys every time you revert.
    cmd_start
    cmd_stop
    virsh_ snapshot-create-as "$VM_NAME" clean-install \
        "Fresh Fedora Server 45, nothing from Level-Up installed" >/dev/null
    echo "Done. Snapshot 'clean-install' taken. Next: vm.sh start"
}

cmd_start() {
    [[ "$(virsh_ domstate "$VM_NAME")" == "running" ]] || virsh_ start "$VM_NAME" >/dev/null
    wait_ssh
    echo "VM '$VM_NAME' is up: vm.sh ssh"
}

cmd_stop() {
    [[ "$(virsh_ domstate "$VM_NAME")" == "shut off" ]] && return 0
    virsh_ shutdown "$VM_NAME" >/dev/null
    for _ in $(seq 1 40); do
        [[ "$(virsh_ domstate "$VM_NAME")" == "shut off" ]] && return 0
        sleep 3
    done
    die "VM did not shut down in time"
}

cmd_revert() {
    [[ -n "${1:-}" ]] || die "usage: vm.sh revert <snapshot>"
    virsh_ snapshot-revert "$VM_NAME" "$1"
    echo "Reverted '$VM_NAME' to '$1'."
}

case "${1:-}" in
    create) shift; cmd_create "$@" ;;
    start)  cmd_start ;;
    stop)   cmd_stop ;;
    ssh)    shift; vm_ssh "$@" ;;
    snap)   [[ -n "${2:-}" ]] || die "usage: vm.sh snap <name>"
            virsh_ snapshot-create-as "$VM_NAME" "$2" >/dev/null && echo "Snapshot '$2' taken." ;;
    revert) shift; cmd_revert "$@" ;;
    snaps)  virsh_ snapshot-list "$VM_NAME" ;;
    view)   virt-viewer --connect "$URI" "$VM_NAME" & ;;
    *)      sed -n '2,17p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac
