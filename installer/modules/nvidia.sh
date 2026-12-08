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
# Test hook: LU_PCI_ROOT (default /sys/bus/pci/devices).

LU_PKGS_NVIDIA_REPO=(fedora-workstation-repositories)
LU_PKGS_NVIDIA=(akmod-nvidia xorg-x11-drv-nvidia-cuda)
LU_NVIDIA_REPO=rpmfusion-nonfree-nvidia-driver
LU_NVIDIA_CHOICE=""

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

# The driver is built from source for each kernel (akmods). Build it now for
# the newest installed kernel, so the first restart already has it.
nvidia_build() {
    local kernel
    kernel="$(rpm -q --qf '%{VERSION}-%{RELEASE}.%{ARCH}\n' kernel-core | sort -V | tail -n 1)"
    if modinfo -k "$kernel" -F version nvidia >/dev/null 2>&1; then
        ok "NVIDIA driver is built for kernel $kernel"
        return 0
    fi
    say "    building the NVIDIA driver for kernel $kernel; this takes a few minutes..."
    run sudo akmods --kernels "$kernel"
    modinfo -k "$kernel" -F version nvidia >/dev/null 2>&1 \
        || die "the NVIDIA driver did not build for kernel $kernel (see the log, and /var/cache/akmods/nvidia/)"
    changed "built the NVIDIA driver for kernel $kernel"
}

# With Secure Boot on, the driver loads only after its signing key is enrolled,
# which needs you at the screen. Say how, until it is done.
nvidia_secure_boot() {
    local var cert=/etc/pki/akmods/certs/public_key.der
    var="$(compgen -G '/sys/firmware/efi/efivars/SecureBoot-*' | head -n 1 || true)"
    [[ -n "$var" ]] || return 0
    [[ "$(od -An -t u1 -j 4 -N 1 "$var" 2>/dev/null | tr -d ' ')" == 1 ]] || return 0
    if command -v mokutil >/dev/null && mokutil --test-key "$cert" 2>/dev/null | grep -q 'already enrolled'; then
        ok "Secure Boot: the driver's signing key is enrolled"
        return 0
    fi
    note "Secure Boot is on, so the NVIDIA driver needs its signing key enrolled once: run 'sudo mokutil --import $cert', pick a one-time password, restart, and choose 'Enroll MOK' on the blue screen. Until then the open driver is used."
}

mod_nvidia() {
    local before
    if ! nvidia_gpu; then
        ok "no NVIDIA graphics card found"
        return 0
    fi
    if [[ "$LU_NVIDIA_CHOICE" != yes ]]; then
        ok "NVIDIA driver not chosen; the built-in open driver (nouveau) is used"
        return 0
    fi
    before="$LU_CHANGES"
    pkg_install "${LU_PKGS_NVIDIA_REPO[@]}"
    nvidia_repo_on
    pkg_install "${LU_PKGS_NVIDIA[@]}"
    nvidia_build
    nvidia_secure_boot
    if (( LU_CHANGES > before )); then
        note "The NVIDIA driver is installed and starts after a restart. It is not tested on real hardware yet; if the screen stays black, see docs/installer.md (NVIDIA)."
    fi
}
