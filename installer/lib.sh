# shellcheck shell=bash disable=SC2034 # the LU_* paths are used by the modules
# Level-Up installer helpers. Sourced by install.sh and the modules; not run on its own.
# Design: docs/installer.md
#
# Every step checks first and changes only what differs. Each real change calls
# `changed`, so the summary can say how many changes a run made (0 on a re-run).

LU_STATE="${XDG_STATE_HOME:-$HOME/.local/state}/level-up"
LU_CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}"
LU_DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
LU_BIN="$HOME/.local/bin"
LU_MANIFEST="$LU_STATE/manifest"
LU_RUN_ID="${LU_RUN_ID:-$(date +%Y%m%d-%H%M%S)}"
LU_BACKUP="$LU_STATE/backup/$LU_RUN_ID"
LU_LOG="${LU_LOG:-/dev/null}"
LU_CHANGES=0
LU_NOTES=()
LU_SUDO_PID=""

# ---------------------------------------------------------------- output

# A path for people to read: $HOME shown as ~.
# shellcheck disable=SC2088 # a literal ~ is the point here
pretty() { local p="$1"; [[ "$p" == "$HOME"/* ]] && p="~/${p#"$HOME"/}"; printf '%s' "$p"; }

log()     { printf '%s\n' "$*" >> "$LU_LOG"; }
say()     { printf '%s\n' "$*"; log "$*"; }
header()  { say ""; say "==> $*"; }
ok()      { log "    ok: $*"; }
changed() { LU_CHANGES=$((LU_CHANGES + 1)); say "    + $*"; }
note()    { LU_NOTES+=("$*"); say "    ! $*"; }
die()     { printf 'level-up: %s\n' "$*" >&2; log "ERROR: $*"; exit 1; }

# Run a command with its output in the log only. On failure, show the end of
# the log and stop.
run() {
    log "+ $*"
    if ! "$@" >> "$LU_LOG" 2>&1; then
        if [[ "$LU_LOG" != /dev/null ]]; then
            printf '\n--- last lines of %s ---\n' "$(pretty "$LU_LOG")" >&2
            tail -n 25 "$LU_LOG" >&2
        fi
        die "this command failed: $*"
    fi
}

# ---------------------------------------------------------------- checks

# Print one field of an os-release file. The file is read as data, never sourced.
os_field() {
    local key="$1" file="$2" line val
    while IFS= read -r line || [[ -n "$line" ]]; do
        if [[ "$line" == "$key="* ]]; then
            val="${line#*=}"
            val="${val#\"}"; val="${val%\"}"
            val="${val#\'}"; val="${val%\'}"
            printf '%s\n' "$val"
            return 0
        fi
    done < "$file"
}

# Fedora 45 Server on x86_64, or stop. LU_OS_RELEASE and LU_ARCH exist for tests.
check_os() {
    local f="${LU_OS_RELEASE:-/etc/os-release}" id ver variant arch
    [[ -r "$f" ]] || die "cannot read $f; Level-Up needs Fedora Server 45."
    id="$(os_field ID "$f")"
    ver="$(os_field VERSION_ID "$f")"
    variant="$(os_field VARIANT_ID "$f")"
    arch="${LU_ARCH:-$(uname -m)}"
    [[ "$id" == fedora && "$ver" == 45 ]] \
        || die "Level-Up needs Fedora 45 (this is ${id:-unknown} ${ver:-?})."
    [[ "$variant" == server ]] \
        || die "Level-Up needs the Fedora Server edition (this is ${variant:-no edition}). It brings its own login screen and desktop."
    [[ "$arch" == x86_64 ]] || die "Level-Up needs an x86_64 machine (this is $arch)."
}

check_not_root() {
    [[ "${EUID:-$(id -u)}" -ne 0 ]] \
        || die "run this as your normal user, not as root. It asks for sudo when it needs it."
}

# Ask once for sudo, then keep it alive until this script ends.
sudo_start() {
    if ! sudo -n true 2>/dev/null; then
        say "Level-Up needs sudo to install packages and set up the login screen."
        sudo -v || die "sudo is needed; stopping."
    fi
    ( while kill -0 "$$" 2>/dev/null; do sudo -n true 2>/dev/null; sleep 50; done ) \
        </dev/null >/dev/null 2>&1 &
    LU_SUDO_PID=$!
}

sudo_stop() {
    [[ -n "$LU_SUDO_PID" ]] && kill "$LU_SUDO_PID" 2>/dev/null
    LU_SUDO_PID=""
    return 0
}

# ---------------------------------------------------------------- packages

# Install the packages that are missing. Names must be real package names.
# Weak dependencies stay off: every package Level-Up needs is listed.
pkg_install() {
    local p missing=()
    for p in "$@"; do
        rpm -q --quiet "$p" || missing+=("$p")
    done
    if (( ${#missing[@]} == 0 )); then
        ok "packages already installed: $*"
        return 0
    fi
    say "    installing ${#missing[@]} package(s); this can take a few minutes..."
    run sudo dnf -y --setopt=install_weak_deps=False install "${missing[@]}"
    changed "installed: ${missing[*]}"
}

# ---------------------------------------------------------------- files in your home

hash_of() { sha256sum < "$1" | cut -d' ' -f1; }

# The hash Level-Up recorded for <path> when it last wrote it, or nothing.
manifest_get() {
    local h p
    [[ -f "$LU_MANIFEST" ]] || return 0
    while IFS=$'\t' read -r h p; do
        if [[ "$p" == "$1" ]]; then printf '%s\n' "$h"; return 0; fi
    done < "$LU_MANIFEST"
}

manifest_set() {
    local path="$1" hash="$2" h p tmp
    [[ "$(manifest_get "$path")" == "$hash" ]] && return 0
    mkdir -p "$LU_STATE"
    tmp="$LU_MANIFEST.tmp.$$"
    {
        if [[ -f "$LU_MANIFEST" ]]; then
            while IFS=$'\t' read -r h p; do
                [[ "$p" == "$path" ]] || printf '%s\t%s\n' "$h" "$p"
            done < "$LU_MANIFEST"
        fi
        printf '%s\t%s\n' "$hash" "$path"
    } > "$tmp"
    mv -f "$tmp" "$LU_MANIFEST"
}

# Move <path> (a file, link or folder) into this run's backup folder.
backup_path() {
    local path="$1" rel dest
    if [[ "$path" == "$HOME"/* ]]; then rel="${path#"$HOME"/}"; else rel="${path#/}"; fi
    dest="$LU_BACKUP/$rel"
    mkdir -p "$(dirname "$dest")"
    mv "$path" "$dest"
    log "    backup: $path -> $dest"
}

# Copy <src> over <dest> in one step (rename), with <mode>.
write_file() {
    local src="$1" dest="$2" mode="$3" tmp
    mkdir -p "$(dirname "$dest")"
    tmp="$(mktemp "$dest.lu-XXXXXX")"
    cat "$src" > "$tmp"
    chmod "$mode" "$tmp"
    mv -f "$tmp" "$dest"
}

# install_file <src> <dest> [mode]: put a Level-Up config file in place.
#   missing                     -> write it
#   same as Level-Up's          -> nothing (fix the mode if needed)
#   what Level-Up wrote last    -> update it
#   edited by you since         -> keep yours, write <dest>.level-up-new
#   never written by Level-Up   -> back yours up, then write it
install_file() {
    local src="$1" dest="$2" mode="${3:-644}" new cur rec
    new="$(hash_of "$src")"
    rec="$(manifest_get "$dest")"
    if [[ ! -e "$dest" && ! -L "$dest" ]]; then
        write_file "$src" "$dest" "$mode"
        manifest_set "$dest" "$new"
        changed "added $(pretty "$dest")"
        return 0
    fi
    cur=""
    [[ -f "$dest" && ! -L "$dest" ]] && cur="$(hash_of "$dest")"
    if [[ "$cur" == "$new" ]]; then
        manifest_set "$dest" "$new"
        if [[ "$(stat -c %a "$dest")" != "$mode" ]]; then
            chmod "$mode" "$dest"
            changed "set mode $mode on $(pretty "$dest")"
        else
            ok "$(pretty "$dest")"
        fi
        return 0
    fi
    if [[ -n "$rec" && "$cur" == "$rec" ]]; then
        write_file "$src" "$dest" "$mode"
        manifest_set "$dest" "$new"
        changed "updated $(pretty "$dest")"
    elif [[ -n "$rec" ]]; then
        if [[ -f "$dest.level-up-new" ]] && [[ "$(hash_of "$dest.level-up-new")" == "$new" ]]; then
            ok "$(pretty "$dest") (yours kept; new version already in .level-up-new)"
        else
            write_file "$src" "$dest.level-up-new" "$mode"
            changed "wrote $(pretty "$dest.level-up-new")"
            note "you edited $(pretty "$dest"), so it was kept. Level-Up's new version is next to it: $(pretty "$dest.level-up-new")"
        fi
    else
        backup_path "$dest"
        write_file "$src" "$dest" "$mode"
        manifest_set "$dest" "$new"
        changed "replaced $(pretty "$dest") (yours is in $(pretty "$LU_BACKUP"))"
    fi
}

# seed_file <src> <dest>: a first copy when <dest> is missing. After that the file
# belongs to the settings app (or you): Level-Up never changes it again.
seed_file() {
    if [[ -e "$2" || -L "$2" ]]; then ok "$(pretty "$2") (kept)"; return 0; fi
    write_file "$1" "$2" 644
    changed "added $(pretty "$2")"
}

# ensure_link <target> <link>: make <link> a symlink to <target>.
# Anything else already at <link> is moved to the backup folder first.
ensure_link() {
    local target="$1" link="$2"
    if [[ -L "$link" && "$(readlink "$link")" == "$target" ]]; then
        ok "$(pretty "$link") -> $target"
        return 0
    fi
    [[ -e "$link" || -L "$link" ]] && backup_path "$link"
    mkdir -p "$(dirname "$link")"
    ln -s "$target" "$link"
    changed "linked $(pretty "$link")"
}

# ensure_dir <dir>
ensure_dir() {
    if [[ -d "$1" ]]; then ok "$(pretty "$1")/"; return 0; fi
    mkdir -p "$1"
    changed "added $(pretty "$1")/"
}

# ensure_kv_line <file> <key> <line>: keep exactly one "<key> = ..." line in
# <file>, equal to <line>. The rest of the file is left as it is.
ensure_kv_line() {
    local file="$1" key="$2" want="$3" tmp line found=0 diff=0
    if [[ ! -f "$file" ]]; then
        mkdir -p "$(dirname "$file")"
        printf '%s\n' "$want" > "$file"
        changed "added $(pretty "$file")"
        return 0
    fi
    tmp="$(mktemp "$file.lu-XXXXXX")"
    while IFS= read -r line || [[ -n "$line" ]]; do
        if [[ "$line" =~ ^[[:space:]]*"$key"[[:space:]]*= ]]; then
            if (( found )); then diff=1; continue; fi
            found=1
            if [[ "$line" != "$want" ]]; then line="$want"; diff=1; fi
        fi
        printf '%s\n' "$line"
    done < "$file" > "$tmp"
    if (( ! found )); then printf '%s\n' "$want" >> "$tmp"; diff=1; fi
    if (( diff )); then
        chmod --reference="$file" "$tmp"
        mv -f "$tmp" "$file"
        changed "set '$want' in $(pretty "$file")"
    else
        rm -f "$tmp"
        ok "$(pretty "$file"): $want"
    fi
}

# ---------------------------------------------------------------- system files

# sudo_install_file <src> <dest> <mode>: owned by root, replaced only when different.
sudo_install_file() {
    local src="$1" dest="$2" mode="$3" tmp
    if sudo test -f "$dest" && sudo cmp -s "$src" "$dest" \
        && [[ "$(sudo stat -c '%a %U %G' "$dest")" == "$mode root root" ]]; then
        ok "$dest"
        return 0
    fi
    tmp="$dest.lu-new"
    run sudo install -D -o root -g root -m "$mode" "$src" "$tmp"
    run sudo mv -f "$tmp" "$dest"
    command -v restorecon >/dev/null 2>&1 && run sudo restorecon "$dest"
    changed "installed $dest"
}

# ---------------------------------------------------------------- settings (dconf)

have_session_bus() {
    [[ -n "${DBUS_SESSION_BUS_ADDRESS:-}" || -S "${XDG_RUNTIME_DIR:-/nonexistent}/bus" ]]
}

# Run a command with a D-Bus session bus: yours if you have one (an SSH, console
# or desktop login), else a private one just for this command.
with_session_bus() {
    if have_session_bus; then
        "$@"
    else
        dbus-run-session -- "$@"
    fi
}

# gsettings_ensure <schema> <key> <value as gsettings prints it>
gsettings_ensure() {
    local schema="$1" key="$2" want="$3" cur
    cur="$(gsettings get "$schema" "$key" 2>/dev/null || true)"
    if [[ "$cur" == "$want" ]]; then ok "$schema $key $want"; return 0; fi
    run with_session_bus gsettings set "$schema" "$key" "$want"
    changed "set $key to $want"
}
