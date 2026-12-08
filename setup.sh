#!/usr/bin/env bash
# Level-Up one-line install:
#   curl -fsSL https://raw.githubusercontent.com/tech-drew/level-up/main/setup.sh | bash
#
# Checks the system, asks once, installs git, clones or updates Level-Up in
# ${XDG_DATA_HOME:-$HOME/.local/share}/level-up, then runs its install.sh.
# Arguments are passed on to install.sh. Design: docs/installer.md
#
# Settings (environment variables):
#   LEVEL_UP_REF    branch, tag or commit to install (default: main)
#   LEVEL_UP_REPO   where to clone from (default: the GitHub repository)
#   LEVEL_UP_YES=1  do not ask to continue (needed when there is no terminal)
#
# Everything is inside main(), called on the last line, so a download that is
# cut short runs nothing.

main() {
    set -euo pipefail
    local repo="${LEVEL_UP_REPO:-https://github.com/tech-drew/level-up.git}"
    local ref="${LEVEL_UP_REF:-main}"
    local dest="${XDG_DATA_HOME:-$HOME/.local/share}/level-up"
    local rev

    say "Level-Up setup"
    [[ "${EUID:-$(id -u)}" -ne 0 ]] \
        || die "run this as your normal user, not as root. It asks for sudo when it needs it."
    check_os
    [[ "$ref" =~ ^[A-Za-z0-9][A-Za-z0-9._/-]*$ ]] || die "LEVEL_UP_REF '$ref' is not a branch, tag or commit name."
    confirm

    if ! sudo -n true 2>/dev/null; then
        say "Level-Up needs sudo to install packages and set up the login screen."
        sudo -v || die "sudo is needed; stopping."
    fi
    if ! command -v git >/dev/null 2>&1; then
        say "Installing git..."
        sudo dnf -y -q --setopt=install_weak_deps=False install git-core >/dev/null \
            || die "could not install git-core."
    fi

    if [[ -d "$dest/.git" ]]; then
        say "Updating $dest ..."
        [[ -z "$(git -C "$dest" status --porcelain)" ]] \
            || die "$dest has local changes. Move that folder away (or undo the changes), then run this again."
        [[ "$(git -C "$dest" remote get-url origin 2>/dev/null)" == "$repo" ]] \
            || git -C "$dest" remote set-url origin "$repo"
        git -C "$dest" fetch --quiet --force --prune --tags origin '+refs/heads/*:refs/remotes/origin/*' \
            || die "could not download Level-Up from $repo."
    elif [[ -e "$dest" ]]; then
        die "$dest exists but is not a Level-Up clone. Move it away, then run this again."
    else
        say "Downloading Level-Up to $dest ..."
        mkdir -p "$(dirname "$dest")"
        local filter=()
        [[ "$repo" == https://* ]] && filter=(--filter=blob:none)
        git clone --quiet --no-checkout "${filter[@]}" "$repo" "$dest" \
            || die "could not download Level-Up from $repo."
    fi

    if git -C "$dest" rev-parse -q --verify "refs/remotes/origin/$ref^{commit}" >/dev/null; then
        rev="refs/remotes/origin/$ref"
    elif git -C "$dest" rev-parse -q --verify "refs/tags/$ref^{commit}" >/dev/null; then
        rev="refs/tags/$ref"
    elif git -C "$dest" rev-parse -q --verify "$ref^{commit}" >/dev/null; then
        rev="$ref"
    else
        die "no branch, tag or commit '$ref' in $repo."
    fi
    git -C "$dest" -c advice.detachedHead=false checkout --quiet --detach "$rev" \
        || die "could not check out '$ref'."
    say "Level-Up $ref ($(git -C "$dest" rev-parse --short HEAD)) is ready. Starting the installer..."

    export LEVEL_UP_YES=1
    exec bash "$dest/install.sh" "$@"
}

say() { printf '%s\n' "$*"; }
die() { printf 'level-up: %s\n' "$*" >&2; exit 1; }

# Fedora 45 Server on x86_64, or stop. /etc/os-release is read as data, not sourced.
# LU_OS_RELEASE and LU_ARCH exist for tests.
check_os() {
    local f="${LU_OS_RELEASE:-/etc/os-release}" line id="" ver="" variant="" arch
    [[ -r "$f" ]] || die "cannot read $f; Level-Up needs Fedora Server 45."
    while IFS= read -r line || [[ -n "$line" ]]; do
        line="${line//\"/}"
        case "$line" in
            ID=*) id="${line#ID=}" ;;
            VERSION_ID=*) ver="${line#VERSION_ID=}" ;;
            VARIANT_ID=*) variant="${line#VARIANT_ID=}" ;;
        esac
    done < "$f"
    arch="${LU_ARCH:-$(uname -m)}"
    [[ "$id" == fedora && "$ver" == 45 ]] \
        || die "Level-Up needs Fedora 45 (this is ${id:-unknown} ${ver:-?})."
    [[ "$variant" == server ]] \
        || die "Level-Up needs the Fedora Server edition (this is ${variant:-no edition}). It brings its own login screen and desktop."
    [[ "$arch" == x86_64 ]] || die "Level-Up needs an x86_64 machine (this is $arch)."
}

# Ask once, on the terminal (stdin is the script itself when piped from curl).
confirm() {
    [[ "${LEVEL_UP_YES:-}" == 1 ]] && return 0
    local answer=""
    if ! { exec 3</dev/tty; } 2>/dev/null; then
        die "no terminal to ask on. To install anyway, set LEVEL_UP_YES=1."
    fi
    cat <<'EOF'

Level-Up will set up its Sway desktop on this machine:
  - install Fedora packages (desktop, terminal tools, apps) with sudo
  - make greetd + tuigreet the login screen and boot to it
  - make Zsh your login shell
  - write its configs in ~/.config (any file of yours it replaces is backed up
    to ~/.local/state/level-up/backup/)
Only Fedora's own repositories are used.

EOF
    read -r -u 3 -p "Continue? [y/N] " answer || true
    exec 3<&-
    [[ "$answer" =~ ^[Yy]([Ee][Ss])?$ ]] || die "stopped; nothing was changed."
}

main "$@"
