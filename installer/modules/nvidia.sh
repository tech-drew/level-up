# shellcheck shell=bash
# Module "nvidia": NVIDIA's own driver, only when an NVIDIA graphics card is
# found and you choose it. Not tested on real hardware yet.
#
# The driver comes from RPM Fusion's narrow NVIDIA driver repository. Fedora
# ships its definition (fedora-workstation-repositories) and signing key
# (distribution-gpg-keys), turned off. Level-Up turns on that one repository and
# leaves it on, so normal system updates keep the driver in step with new
# kernels. No other RPM Fusion repository is used.
#
# Settings: LEVEL_UP_NVIDIA=yes|no answers the question (needed with no terminal).
# Test hooks: LU_PCI_ROOT (default /sys/bus/pci/devices), LU_EFIVARS
# (default /sys/firmware/efi/efivars).

LU_PKGS_NVIDIA_REPO=(fedora-workstation-repositories)
LU_PKGS_NVIDIA=(akmod-nvidia xorg-x11-drv-nvidia-cuda)
LU_PKGS_NVIDIA_SB=(akmods mokutil)   # Fedora packages, only with Secure Boot on
LU_NVIDIA_REPO=rpmfusion-nonfree-nvidia-driver
LU_NVIDIA_CERT=/etc/pki/akmods/certs/public_key.der
LU_NVIDIA_CHOICE=""
LU_NVIDIA_KERNEL=""

# True when the PCI bus has an NVIDIA display controller (VGA, 3D or other).
nvidia_gpu() {
    local d root="${LU_PCI_ROOT:-/sys/bus/pci/devices}"
    for d in "$root"/*; do
        [[ -r "$d/vendor" && -r "$d/class" ]] || continue
        [[ "$(<"$d/vendor")" == 0x10de ]] || continue
        case "$(<"$d/class")" in
            0x0300*|0x0302*|0x0380*) return 0 ;;
        esac
    done
    return 1
}

# Settle yes or no once, before any module runs, so the question comes first.
# Order: LEVEL_UP_NVIDIA, then the answer saved last time, then an installed
# driver (yes), then a question on the terminal. No terminal means no.
ask_nvidia() {
    local saved="$LU_STATE/nvidia-choice" answer=""
    nvidia_gpu || return 0
    case "${LEVEL_UP_NVIDIA:-}" in
        yes|no) LU_NVIDIA_CHOICE="$LEVEL_UP_NVIDIA" ;;
        "") ;;
        *) die "LEVEL_UP_NVIDIA must be yes or no (it is '$LEVEL_UP_NVIDIA')" ;;
    esac
    if [[ -z "$LU_NVIDIA_CHOICE" && -r "$saved" ]]; then
        LU_NVIDIA_CHOICE="$(<"$saved")"
        [[ "$LU_NVIDIA_CHOICE" == yes || "$LU_NVIDIA_CHOICE" == no ]] || LU_NVIDIA_CHOICE=""
    fi
    if [[ -z "$LU_NVIDIA_CHOICE" ]] && rpm -q --quiet akmod-nvidia; then
        LU_NVIDIA_CHOICE=yes
    fi
    if [[ -z "$LU_NVIDIA_CHOICE" ]]; then
        if { exec 3</dev/tty; } 2>/dev/null; then
            cat <<'EOF'

An NVIDIA graphics card was found. Level-Up can install NVIDIA's own driver
(better speed and power use than the built-in open driver). It comes from
RPM Fusion: Level-Up turns on RPM Fusion's NVIDIA driver repository, and only
that one, and keeps it on so the driver updates with your system.
Not tested on real hardware yet. If unsure, answer no; you can run the
installer again later with LEVEL_UP_NVIDIA=yes.

EOF
            read -r -u 3 -p "Install the NVIDIA driver? [y/N] " answer || true
            exec 3<&-
            if [[ "$answer" =~ ^[Yy]([Ee][Ss])?$ ]]; then LU_NVIDIA_CHOICE=yes; else LU_NVIDIA_CHOICE=no; fi
        else
            LU_NVIDIA_CHOICE=no
            note "NVIDIA card found, but there was no terminal to ask on. To install its driver, run the installer again with LEVEL_UP_NVIDIA=yes."
            return 0
        fi
    fi
    if [[ ! -r "$saved" || "$(<"$saved")" != "$LU_NVIDIA_CHOICE" ]]; then
        mkdir -p "$LU_STATE"
        printf '%s\n' "$LU_NVIDIA_CHOICE" > "$saved"
    fi
}

# Turn on the one RPM Fusion repository the driver needs (a dnf override in
# /etc/dnf/repos.override.d/; the repo file itself is Fedora's).
nvidia_repo_on() {
    local on
    on="$(dnf -q repolist --enabled 2>/dev/null || true)"
    if grep -q "^${LU_NVIDIA_REPO}[[:space:]]" <<<"$on"; then
        ok "repository $LU_NVIDIA_REPO is on"
        return 0
    fi
    run sudo dnf config-manager setopt "$LU_NVIDIA_REPO.enabled=1"
    changed "turned on the $LU_NVIDIA_REPO repository (keeps the NVIDIA driver updated)"
}

# The driver is built for the newest kernel, so the system must be fully up to
# date first (RPM Fusion's advice). A partial update can also break the boot
# image for a new kernel (seen in the test VM: zstd tool and library out of
# step). Only before the first driver install, so re-runs change nothing.
nvidia_update_system() {
    if rpm -q --quiet "${LU_PKGS_NVIDIA[@]}"; then
        ok "NVIDIA driver packages are installed (system update skipped)"
        return 0
    fi
    say "    updating the system first (the driver is built for the newest kernel); this can take a while..."
    run sudo dnf -y --refresh --setopt=install_weak_deps=False upgrade
    changed "updated the system before installing the NVIDIA driver"
}

# True when the machine booted with Secure Boot on.
nvidia_secure_boot_on() {
    local var
    var="$(compgen -G "${LU_EFIVARS:-/sys/firmware/efi/efivars}/SecureBoot-*" | head -n 1 || true)"
    [[ -n "$var" ]] || return 1
    [[ "$(od -An -t u1 -j 4 -N 1 "$var" 2>/dev/null | tr -d ' ')" == 1 ]]
}

# With Secure Boot on, the driver must be signed, so akmods needs its signing
# key before the first build.
nvidia_signing_key() {
    if sudo test -e "$LU_NVIDIA_CERT"; then
        ok "the driver's signing key exists"
        return 0
    fi
    run sudo kmodgenca -a
    changed "made a signing key for the NVIDIA driver (Secure Boot)"
}

# The driver is built from source for each kernel (akmods). Build it now for
# the newest installed kernel, so the first restart already has it. With Secure
# Boot on, an unsigned build is redone.
nvidia_build() {
    local sb="$1" kernel
    kernel="$(rpm -q --qf '%{VERSION}-%{RELEASE}.%{ARCH}\n' kernel-core | sort -V | tail -n 1)"
    if modinfo -k "$kernel" -F version nvidia >/dev/null 2>&1 \
        && { (( ! sb )) || [[ -n "$(modinfo -k "$kernel" -F signer nvidia 2>/dev/null)" ]]; }; then
        ok "NVIDIA driver is built for kernel $kernel"
        LU_NVIDIA_KERNEL="$kernel"
        return 0
    fi
    say "    building the NVIDIA driver for kernel $kernel; this takes a few minutes..."
    run sudo akmods --force --kernels "$kernel"
    modinfo -k "$kernel" -F version nvidia >/dev/null 2>&1 \
        || die "the NVIDIA driver did not build for kernel $kernel (see the log, and /var/cache/akmods/nvidia/)"
    changed "built the NVIDIA driver for kernel $kernel"
    LU_NVIDIA_KERNEL="$kernel"
}

# The driver only helps if the computer starts the kernel it was built for.
nvidia_default_kernel() {
    local kernel="$1" default
    default="$(sudo grubby --default-kernel 2>/dev/null || true)"
    if [[ -z "$default" || "$default" == "/boot/vmlinuz-$kernel" ]]; then
        ok "the computer starts kernel $kernel by default"
        return 0
    fi
    note "Your computer starts ${default#/boot/vmlinuz-} by default, but the NVIDIA driver is built for kernel $kernel. Check the log for a failed boot image (dracut), run 'sudo dnf upgrade', and run the installer again."
}

# The signing key must be enrolled once, which needs you at the screen.
# Say how, until it is done.
nvidia_key_enrolled() {
    if sudo mokutil --test-key "$LU_NVIDIA_CERT" 2>/dev/null | grep -q 'already enrolled'; then
        ok "Secure Boot: the driver's signing key is enrolled"
        return 0
    fi
    note "Secure Boot is on, so the NVIDIA driver's signing key must be enrolled once: run 'sudo mokutil --import $LU_NVIDIA_CERT', pick a one-time password, restart, and choose 'Enroll MOK' on the blue screen (then type that password). Until then the open driver is used."
}

mod_nvidia() {
    local before sb=0
    if ! nvidia_gpu; then
        ok "no NVIDIA graphics card found"
        return 0
    fi
    if [[ "$LU_NVIDIA_CHOICE" != yes ]]; then
        ok "NVIDIA driver not chosen; the built-in open driver (nouveau) is used"
        return 0
    fi
    before="$LU_CHANGES"
    nvidia_secure_boot_on && sb=1
    pkg_install "${LU_PKGS_NVIDIA_REPO[@]}"
    nvidia_repo_on
    nvidia_update_system
    if (( sb )); then
        pkg_install "${LU_PKGS_NVIDIA_SB[@]}"
        nvidia_signing_key
    fi
    pkg_install "${LU_PKGS_NVIDIA[@]}"
    nvidia_build "$sb"
    nvidia_default_kernel "$LU_NVIDIA_KERNEL"
    if (( sb )); then nvidia_key_enrolled; fi
    if (( LU_CHANGES > before )); then
        note "The NVIDIA driver is installed and starts after a restart. It is not tested on real hardware yet; if the screen stays black, see docs/installer.md (NVIDIA)."
    fi
}
