#!/usr/bin/env bash
# shellcheck disable=SC2015,SC2016 # pass() never fails; the single quotes are on purpose
# Installer tests. Plain bash, no test framework.
# Run them in the test VM, never on your own machine: tests/installer/run-in-vm.sh.
# Checks that need an installed tool (sway, fuzzel, zsh, tmux, fastfetch, jq, dnf
# or ShellCheck) are skipped when it is missing.
#
# Usage: tests/installer/run.sh
#
# Environment:
#   LEVEL_UP_FORBIDDEN_NAMES  more user names the path scan must not find (space-separated)
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
PASS=0
FAIL=0
SKIP=0

pass() { PASS=$((PASS + 1)); echo "ok    $1"; }
fail() { FAIL=$((FAIL + 1)); echo "FAIL  $1"; }
skip() { SKIP=$((SKIP + 1)); echo "skip  $1"; }
have() { command -v "$1" >/dev/null 2>&1; }

# A fresh, empty home for one test.
home_for() { local h="$WORK/home-$1"; mkdir -p "$h"; echo "$h"; }

# Run bash code with installer/lib.sh loaded, in home <h>. Prints the code's
# output, then "changes=<n>".
inlib() {
    local h="$1" code="$2"
    env -u XDG_CONFIG_HOME -u XDG_DATA_HOME -u XDG_STATE_HOME -u XDG_CACHE_HOME \
        HOME="$h" LU_RUN_ID=test \
        bash -c 'set -Eeuo pipefail; source "$1/installer/lib.sh"; eval "$2"; echo "changes=$LU_CHANGES"' \
        _ "$ROOT" "$code"
}

# The files Level-Up ships (installed or run on a user's machine).
SHIPPED=(setup.sh install.sh installer configs system bin settings-app theme-manager themes docs/installer.md docs/desktop.md docs/screen-sharing.md docs/settings-app.md docs/maintenance.md)

# ---------------------------------------------------------------- lib.sh

t_install_file() {
    local h out d
    h="$(home_for install-file)"
    d="$h/.config/app/conf"
    printf 'one\n' > "$WORK/v1"; printf 'two\n' > "$WORK/v2"; printf 'three\n' > "$WORK/v3"

    out="$(inlib "$h" "install_file '$WORK/v1' '$d'")"
    [[ "$out" == *"added"* && "$out" == *changes=1 && "$(cat "$d")" == one ]] \
        && pass "install_file: a missing file is written" || fail "install_file missing: $out"

    out="$(inlib "$h" "install_file '$WORK/v1' '$d'")"
    [[ "$out" == changes=0 ]] && pass "install_file: the same file again changes nothing" \
        || fail "install_file same: $out"

    out="$(inlib "$h" "install_file '$WORK/v2' '$d'")"
    [[ "$out" == *"updated"* && "$(cat "$d")" == two ]] \
        && pass "install_file: a file you did not edit is updated" || fail "install_file update: $out"

    printf 'my edit\n' >> "$d"
    out="$(inlib "$h" "install_file '$WORK/v3' '$d'")"
    [[ "$(cat "$d")" == $'two\nmy edit' && "$(cat "$d.level-up-new")" == three && "$out" == *"you edited"* ]] \
        && pass "install_file: your edits are kept; the new version goes to .level-up-new" \
        || fail "install_file edited: $out"
    out="$(inlib "$h" "install_file '$WORK/v3' '$d'")"
    [[ "$out" == changes=0 ]] && pass "install_file: ...and the next run changes nothing" \
        || fail "install_file edited, re-run: $out"

    h="$(home_for install-file-foreign)"
    d="$h/.config/app/conf"
    mkdir -p "$(dirname "$d")"; printf 'mine\n' > "$d"
    out="$(inlib "$h" "install_file '$WORK/v1' '$d'")"
    [[ "$(cat "$d")" == one && "$(cat "$h/.local/state/level-up/backup/test/.config/app/conf")" == mine ]] \
        && pass "install_file: a file Level-Up never wrote is backed up, then replaced" \
        || fail "install_file foreign: $out"

    out="$(inlib "$h" "install_file '$WORK/v1' '$d' 755")"
    [[ "$(stat -c %a "$d")" == 755 && "$out" == *changes=1 ]] \
        && pass "install_file: a wrong file mode is fixed" || fail "install_file mode: $out"
}

t_ensure_kv_line() {
    local h f out
    h="$(home_for kv)"
    f="$h/btop.conf"
    out="$(inlib "$h" "ensure_kv_line '$f' color_theme 'color_theme = \"level-up\"'")"
    [[ "$(cat "$f")" == 'color_theme = "level-up"' && "$out" == *changes=1 ]] \
        && pass "ensure_kv_line: creates a missing file" || fail "kv missing: $out"

    printf '#? comment\ncolor_theme = "Default"\ntheme_background = True\ncolor_theme="x"\n' > "$f"
    chmod 600 "$f"
    out="$(inlib "$h" "ensure_kv_line '$f' color_theme 'color_theme = \"level-up\"'")"
    [[ "$(cat "$f")" == $'#? comment\ncolor_theme = "level-up"\ntheme_background = True' \
        && "$(stat -c %a "$f")" == 600 ]] \
        && pass "ensure_kv_line: sets the one line, drops duplicates, keeps the rest and the mode" \
        || fail "kv replace: $out / $(cat "$f")"

    out="$(inlib "$h" "ensure_kv_line '$f' color_theme 'color_theme = \"level-up\"'")"
    [[ "$out" == changes=0 ]] && pass "ensure_kv_line: a second run changes nothing" || fail "kv again: $out"
}

t_ensure_link() {
    local h l out
    h="$(home_for link)"
    l="$h/.local/bin/tool"
    out="$(inlib "$h" "ensure_link /usr/bin/true '$l'")"
    [[ "$(readlink "$l")" == /usr/bin/true && "$out" == *changes=1 ]] \
        && pass "ensure_link: makes the link" || fail "link new: $out"
    out="$(inlib "$h" "ensure_link /usr/bin/true '$l'")"
    [[ "$out" == changes=0 ]] && pass "ensure_link: a second run changes nothing" || fail "link again: $out"
    rm "$l"; printf 'mine\n' > "$l"
    out="$(inlib "$h" "ensure_link /usr/bin/true '$l'")"
    [[ -L "$l" && "$(cat "$h/.local/state/level-up/backup/test/.local/bin/tool")" == mine ]] \
        && pass "ensure_link: a file in the way is backed up first" || fail "link over file: $out"
}

# ---------------------------------------------------------------- system checks

os_fixture() {
    local f="$WORK/os-$1"
    printf 'NAME="Fedora Linux"\nID=%s\nVERSION_ID=%s\nVARIANT_ID=%s\n' "$2" "$3" "$4" > "$f"
    echo "$f"
}

t_check_os() {
    local h f out rc expect name script
    h="$(home_for os)"
    for script in lib setup; do
        while IFS='|' read -r name f expect; do
            rc=0
            if [[ "$script" == lib ]]; then
                out="$(LU_OS_RELEASE="$f" LU_ARCH="${name#*arch=}" inlib "$h" check_os 2>&1)" || rc=$?
            else
                # No terminal, so a system that passes the check stops at the question.
                out="$(env -u LEVEL_UP_YES LU_OS_RELEASE="$f" LU_ARCH="${name#*arch=}" HOME="$h" \
                    setsid -w bash "$ROOT/setup.sh" < /dev/null 2>&1)" || rc=$?
            fi
            if [[ "$expect" == accept ]]; then
                if [[ "$script" == lib && $rc -eq 0 ]] || [[ "$script" == setup && "$out" == *"no terminal to ask on"* ]]; then
                    pass "$script check_os accepts ${name%% arch=*}"
                else
                    fail "$script check_os should accept ${name%% arch=*}: $out"
                fi
            elif (( rc != 0 )) && [[ "$out" == *"$expect"* ]]; then
                pass "$script check_os refuses ${name%% arch=*}"
            else
                fail "$script check_os should refuse ${name%% arch=*} ($expect): $out"
            fi
        done <<EOF
Fedora 45 Server arch=x86_64|$(os_fixture ok fedora 45 server)|accept
Fedora 45 Workstation arch=x86_64|$(os_fixture ws fedora 45 workstation)|Server edition
Fedora 44 Server arch=x86_64|$(os_fixture f44 fedora 44 server)|needs Fedora 45
Ubuntu arch=x86_64|$(os_fixture ubuntu ubuntu 24.04 "")|needs Fedora 45
Fedora 45 Server on aarch64 arch=aarch64|$(os_fixture arm fedora 45 server)|x86_64
EOF
    done
}

t_refuse_root() {
    local out rc
    if ! sudo -n true 2>/dev/null; then skip "refuses root (no passwordless sudo here)"; return; fi
    for s in setup.sh install.sh; do
        rc=0
        out="$(sudo -n env LEVEL_UP_YES=1 bash "$ROOT/$s" < /dev/null 2>&1)" || rc=$?
        if (( rc != 0 )) && [[ "$out" == *"not as root"* ]]; then
            pass "$s refuses to run as root"
        else
            fail "$s as root: $out"
        fi
    done
}

t_install_args() {
    local out rc=0
    out="$(bash "$ROOT/install.sh" --list)"
    [[ "$out" == $'packages\nfonts\nlogin\ndesktop\ntheme\napps\nmaintenance\nnvidia' ]] \
        && pass "install.sh --list prints the modules in order" || fail "--list: $out"
    out="$(bash "$ROOT/install.sh" --only nope 2>&1)" || rc=$?
    (( rc != 0 )) && [[ "$out" == *"no module 'nope'"* ]] \
        && pass "install.sh --only refuses an unknown module" || fail "--only nope: $out"
}

# setup.sh against a small test repository, through a git bundle, piped into
# bash as the one-liner does.
t_setup_clone() {
    local src="$WORK/src" bundle="$WORK/lu.bundle" h dest out rc main_c dev_c tag_c
    if ! have git || ! sudo -n true 2>/dev/null; then
        skip "setup.sh clone and update (needs git and passwordless sudo)"
        return
    fi
    mkdir -p "$src"
    cp -r "$ROOT/install.sh" "$ROOT/installer" "$src/"
    git -C "$src" init -q -b main
    git -C "$src" -c user.name=t -c user.email=t@example.com add -A
    git -C "$src" -c user.name=t -c user.email=t@example.com commit -q -m one
    git -C "$src" tag v0
    tag_c="$(git -C "$src" rev-parse HEAD)"
    echo two > "$src/two"
    git -C "$src" -c user.name=t -c user.email=t@example.com add -A
    git -C "$src" -c user.name=t -c user.email=t@example.com commit -q -m two
    main_c="$(git -C "$src" rev-parse HEAD)"
    git -C "$src" switch -q -c dev
    echo three > "$src/three"
    git -C "$src" -c user.name=t -c user.email=t@example.com add -A
    git -C "$src" -c user.name=t -c user.email=t@example.com commit -q -m three
    dev_c="$(git -C "$src" rev-parse HEAD)"
    git -C "$src" bundle create -q "$bundle" --all 2>/dev/null

    h="$(home_for setup)"
    dest="$h/.local/share/level-up"
    setup_run() {
        env -u XDG_DATA_HOME HOME="$h" LEVEL_UP_YES=1 LEVEL_UP_REPO="$bundle" LEVEL_UP_REF="$1" \
            bash -s -- --list < "$ROOT/setup.sh" 2>&1
    }
    rc=0; out="$(setup_run main)" || rc=$?
    (( rc == 0 )) && [[ "$(git -C "$dest" rev-parse HEAD)" == "$main_c" && "$out" == *$'\npackages'* ]] \
        && pass "setup.sh (piped) clones the repository and runs install.sh" || fail "setup clone: $out"
    rc=0; out="$(setup_run dev)" || rc=$?
    (( rc == 0 )) && [[ "$(git -C "$dest" rev-parse HEAD)" == "$dev_c" ]] \
        && pass "setup.sh updates the clone to another branch (LEVEL_UP_REF)" || fail "setup branch: $out"
    rc=0; out="$(setup_run v0)" || rc=$?
    (( rc == 0 )) && [[ "$(git -C "$dest" rev-parse HEAD)" == "$tag_c" ]] \
        && pass "setup.sh checks out a tag" || fail "setup tag: $out"
    rc=0; out="$(setup_run nope)" || rc=$?
    (( rc != 0 )) && [[ "$out" == *"no branch, tag or commit 'nope'"* ]] \
        && pass "setup.sh refuses an unknown LEVEL_UP_REF" || fail "setup bad ref: $out"
    echo "local edit" >> "$dest/install.sh"
    rc=0; out="$(setup_run main)" || rc=$?
    (( rc != 0 )) && [[ "$out" == *"local changes"* ]] && grep -q "local edit" "$dest/install.sh" \
        && pass "setup.sh never overwrites a clone with local changes" || fail "setup dirty: $out"

    h="$(home_for setup-notclone)"
    mkdir -p "$h/.local/share/level-up"
    rc=0; out="$(setup_run main)" || rc=$?
    (( rc != 0 )) && [[ "$out" == *"is not a Level-Up clone"* ]] \
        && pass "setup.sh leaves a folder that is not a clone alone" || fail "setup not a clone: $out"
}

# ---------------------------------------------------------------- configs

# First line that is not a comment or empty.
first_rule() { grep -vE '^[[:space:]]*(#|//|/\*|\*|$)' "$1" | head -n 1; }

t_wiring_lines() {
    local c="$ROOT/configs" ok=1
    [[ "$(first_rule "$c/sway/config")" == "include ../level-up/theme/sway.conf" ]] || { ok=0; echo "  sway"; }
    [[ "$(first_rule "$c/waybar/style.css")" == '@import "../level-up/theme/waybar.css";' ]] || { ok=0; echo "  waybar"; }
    [[ "$(first_rule "$c/fuzzel/fuzzel.ini")" == "include=~/.config/level-up/theme/fuzzel.ini" ]] || { ok=0; echo "  fuzzel"; }
    [[ "$(first_rule "$c/mako/config")" == "include=~/.config/level-up/theme/mako.conf" ]] || { ok=0; echo "  mako"; }
    [[ "$(first_rule "$c/gtk-4.0/gtk.css")" == '@import url("../level-up/theme/gtk4.css");' ]] || { ok=0; echo "  gtk4"; }
    grep -qxF 'import = ["~/.config/level-up/theme/alacritty.toml"]' "$c/alacritty/alacritty.toml" || { ok=0; echo "  alacritty"; }
    grep -qF 'swaylock -f -C ~/.config/level-up/theme/swaylock.conf' "$c/sway/config" || { ok=0; echo "  swaylock"; }
    grep -qF 'swaylock -f -C ~/.config/level-up/theme/swaylock.conf' "$c/level-up-settings/swayidle.conf" || { ok=0; echo "  swayidle (lock)"; }
    grep -qF "'color_theme = \"level-up\"'" "$ROOT/installer/modules/theme.sh" \
        && grep -qF '"../../level-up/theme/btop.theme"' "$ROOT/installer/modules/theme.sh" || { ok=0; echo "  btop"; }
    (( ok )) && pass "every base config has its theme wiring line (8 apps, and the idle lock)" || fail "wiring lines missing (above)"
}

t_no_colors_or_fonts() {
    local hits
    hits="$(grep -rnE -e '#[0-9A-Fa-f]{6}\b' -e 'rgba?\(' \
        -e '^[[:space:]]*(font|font-family|font-size|family)[[:space:]]*[=:]' \
        -e '^[[:space:]]*(font|client\.[a-z_]+)[[:space:]]' \
        -e '^[[:space:]]*(background|foreground|text|background-color|text-color|border-color|color)[[:space:]]*[=:]' \
        -e '^[[:space:]]*output .* bg ' \
        "$ROOT/configs" || true)"
    [[ -z "$hits" ]] && pass "base configs set no colors, fonts or wallpaper (the theme does)" \
        || fail "colors or fonts in base configs:"$'\n'"$hits"
}

# A home with the base configs and the level-up theme applied, as the installer leaves it.
themed_home() {
    local h="$WORK/home-themed"
    if [[ ! -d "$h" ]]; then
        mkdir -p "$h/.config"
        cp -r "$ROOT/configs/." "$h/.config/"
        mkdir -p "$h/.config/sway/config.d"
        env -u XDG_CONFIG_HOME -u XDG_DATA_HOME -u SWAYSOCK -u DBUS_SESSION_BUS_ADDRESS \
            HOME="$h" XDG_RUNTIME_DIR="$WORK" LEVEL_UP_ROOT="$ROOT" \
            "$ROOT/theme-manager/bin/level-up-theme" apply --no-reload level-up > /dev/null
    fi
    echo "$h"
}

t_config_syntax() {
    local h out rc
    h="$(themed_home)"
    if have sway; then
        rc=0; out="$(env -u XDG_CONFIG_HOME HOME="$h" WLR_BACKENDS=headless WLR_RENDERER=pixman \
            WLR_LIBINPUT_NO_DEVICES=1 XDG_RUNTIME_DIR="$WORK" sway -C -c "$h/.config/sway/config" 2>&1)" || rc=$?
        (( rc == 0 )) && pass "sway -C accepts the Sway config and keybindings" || fail "sway -C: $out"
    else skip "sway -C (sway not installed)"; fi
    if have fuzzel; then
        rc=0; out="$(env -u XDG_CONFIG_HOME HOME="$h" fuzzel --check-config --config "$h/.config/fuzzel/fuzzel.ini" 2>&1)" || rc=$?
        (( rc == 0 )) && pass "fuzzel --check-config accepts fuzzel.ini" || fail "fuzzel: $out"
    else skip "fuzzel --check-config (not installed)"; fi
    if have zsh; then
        zsh -n "$ROOT/configs/zsh/zshrc" && pass "zsh -n accepts .zshrc" || fail "zsh -n"
        rc=0; out="$(env -u XDG_CONFIG_HOME HOME="$h" ZDOTDIR="$WORK/zdot" zsh -c "source '$ROOT/configs/zsh/zshrc'; print -r -- \$PROMPT" 2>&1)" || rc=$?
        (( rc == 0 )) && ! grep -qi 'error\|not found' <<<"$out" \
            && pass ".zshrc loads with no errors" || fail ".zshrc: $out"
    else skip "zsh checks (not installed)"; fi
    if have tmux; then
        rc=0; out="$(tmux -L "lu-test-$$" -f /dev/null new-session -d 'sleep 30' \; source-file "$ROOT/configs/tmux/tmux.conf" 2>&1)" || rc=$?
        tmux -L "lu-test-$$" kill-server 2>/dev/null || true
        (( rc == 0 )) && [[ -z "$out" ]] && pass "tmux accepts tmux.conf" || fail "tmux: $out"
    else skip "tmux (not installed)"; fi
    if have jq; then
        if grep -v '^[[:space:]]*//' "$ROOT/configs/waybar/config.jsonc" | jq empty 2>/dev/null \
            && grep -v '^[[:space:]]*//' "$ROOT/configs/fastfetch/config.jsonc" | jq empty 2>/dev/null; then
            pass "Waybar and Fastfetch configs are valid JSON(C)"
        else fail "Waybar or Fastfetch config is not valid JSON"; fi
    else skip "JSON check (jq not installed)"; fi
    if have alacritty; then
        rc=0; out="$(env -u XDG_CONFIG_HOME HOME="$h" alacritty migrate --dry-run --config-file "$h/.config/alacritty/alacritty.toml" 2>&1)" || rc=$?
        (( rc == 0 )) && pass "alacritty reads alacritty.toml and its theme import" || fail "alacritty: $out"
    else skip "alacritty check (not installed)"; fi
    if have fastfetch; then
        rc=0; out="$(env -u XDG_CONFIG_HOME HOME="$h" "$ROOT/bin/level-up-fastfetch" --pipe false \
            -c "$h/.config/fastfetch/config.jsonc" 2>&1)" || rc=$?
        (( rc == 0 )) && [[ "$out" == *"38;2;123;92;255"* ]] && [[ "$out" != *rror* ]] \
            && pass "level-up-fastfetch shows the theme's accent color (#7b5cff)" || fail "fastfetch: rc=$rc $(head -c 300 <<<"$out")"
    else skip "fastfetch (not installed)"; fi
    bash -n "$ROOT/system/level-up-session" && pass "level-up-session is valid bash" || fail "level-up-session"
    grep -qxF 'command = "tuigreet --time --remember --asterisks --greeting '"'"'Welcome to Level-Up'"'"' --cmd /usr/local/bin/level-up-session"' \
        "$ROOT/system/greetd/config.toml" && grep -qxF 'user = "greetd"' "$ROOT/system/greetd/config.toml" \
        && pass "greetd runs tuigreet, which starts level-up-session" || fail "greetd config"
}

# Every package name is a real Fedora package from Fedora's own repositories.
t_package_names() {
    local all=() names repos bad
    if ! have dnf; then skip "package names (dnf not here)"; return; fi
    for f in "$ROOT"/installer/modules/*.sh; do
        # shellcheck source=/dev/null
        source "$f"
    done
    all=("${LU_PKGS_DESKTOP[@]}" "${LU_PKGS_TERMINAL[@]}" "${LU_PKGS_FONTS[@]}" "${LU_PKGS_LOGIN[@]}" "${LU_PKGS_APPS[@]}" "${LU_PKGS_MAINT[@]}" "${LU_PKGS_NVIDIA_REPO[@]}" "${LU_PKGS_NVIDIA_SB[@]}")
    names="$(dnf -q repoquery --qf '%{name} %{repoid}\n' "${all[@]}" 2>/dev/null | sort -u)"
    bad=""
    for p in "${all[@]}"; do
        grep -q "^$p " <<<"$names" || bad+=" $p"
    done
    repos="$(awk '{print $2}' <<<"$names" | sort -u | grep -vxE 'fedora|updates|fedora-cisco-openh264|@System' || true)"
    if [[ -z "$bad" && -z "$repos" ]]; then
        pass "all ${#all[@]} package names exist, only in Fedora's repositories"
    else
        fail "unknown packages:${bad:- none}; other repositories: ${repos:-none}"
    fi
    # The NVIDIA driver packages come from RPM Fusion's NVIDIA driver repository only.
    # Its definition is Fedora's fedora-workstation-repositories (not installed by default).
    if ! grep -q "^${LU_NVIDIA_REPO}[[:space:]]" <<<"$(dnf -q repolist --all 2>/dev/null || true)"; then
        skip "NVIDIA package names (install fedora-workstation-repositories to check them)"
        return
    fi
    names="$(dnf -q repoquery --repo="$LU_NVIDIA_REPO" --qf '%{name}\n' "${LU_PKGS_NVIDIA[@]}" 2>/dev/null | sort -u)"
    bad=""
    for p in "${LU_PKGS_NVIDIA[@]}"; do
        grep -qx "$p" <<<"$names" || bad+=" $p"
    done
    [[ -z "$bad" ]] && pass "all ${#LU_PKGS_NVIDIA[@]} NVIDIA package names exist in $LU_NVIDIA_REPO" \
        || fail "not in $LU_NVIDIA_REPO:$bad"
}

# ---------------------------------------------------------------- nvidia module

# A fake PCI bus with one device. Prints its folder.
fake_pci() {
    local d="$WORK/pci-$1/0000:01:00.0"
    mkdir -p "$d"
    printf '%s\n' "$2" > "$d/vendor"
    printf '%s\n' "$3" > "$d/class"
    dirname "$d"
}

# Run bash code with lib.sh and the nvidia module loaded, in home <h>, with the
# fake PCI bus <pci>, no terminal (setsid), and rpm reporting nothing installed.
# Prints the output, then "choice=<answer> changes=<n>".
in_nvidia() {
    local h="$1" pci="$2" code="$3"
    env -u XDG_CONFIG_HOME -u XDG_DATA_HOME -u XDG_STATE_HOME -u XDG_CACHE_HOME \
        HOME="$h" LU_RUN_ID=test LU_PCI_ROOT="$pci" LU_EFIVARS="${LU_EFIVARS:-/nonexistent}" \
        setsid -w bash -c 'set -Eeuo pipefail; source "$1/installer/lib.sh"
            source "$1/installer/modules/nvidia.sh"; rpm() { return 1; }; eval "$2"
            echo "choice=${LU_NVIDIA_CHOICE:-} changes=$LU_CHANGES"' _ "$ROOT" "$code" < /dev/null 2>&1
}

t_nvidia() {
    local vga gpu3d audio other h out r
    if ! have setsid; then skip "nvidia module (setsid not here)"; return; fi
    vga="$(fake_pci vga 0x10de 0x030000)"
    gpu3d="$(fake_pci 3d 0x10de 0x030200)"
    audio="$(fake_pci audio 0x10de 0x040300)"
    other="$(fake_pci other 0x1af4 0x030000)"
    out=""
    for r in "$vga" "$gpu3d" "$audio" "$other"; do
        out+="$(in_nvidia "$(home_for nvidia-detect)" "$r" 'nvidia_gpu && echo yes || echo no' | sed -n 1p) "
    done
    [[ "$out" == "yes yes no no " ]] \
        && pass "nvidia: finds NVIDIA display cards (VGA and 3D), not NVIDIA audio or other cards" \
        || fail "nvidia detection: $out"

    out="$(in_nvidia "$(home_for nvidia-none)" "$other" 'ask_nvidia; mod_nvidia')"
    [[ "$out" == "choice= changes=0" ]] \
        && pass "nvidia: with no NVIDIA card it asks nothing and changes nothing" || fail "nvidia none: $out"

    out="$(LEVEL_UP_NVIDIA=maybe in_nvidia "$(home_for nvidia-bad)" "$vga" 'ask_nvidia')" || true
    [[ "$out" == *"must be yes or no"* && "$out" != *changes=* ]] \
        && pass "nvidia: LEVEL_UP_NVIDIA must be yes or no" || fail "nvidia bad value: $out"

    h="$(home_for nvidia-no)"
    out="$(LEVEL_UP_NVIDIA=no in_nvidia "$h" "$vga" 'ask_nvidia; mod_nvidia')"
    [[ "$out" == "choice=no changes=0" && "$(cat "$h/.local/state/level-up/nvidia-choice")" == no ]] \
        && pass "nvidia: 'no' is saved and nothing is installed" || fail "nvidia no: $out"
    out="$(in_nvidia "$h" "$vga" 'ask_nvidia; mod_nvidia')"
    [[ "$out" == "choice=no changes=0" ]] \
        && pass "nvidia: the saved answer is used next time, with no question" || fail "nvidia saved: $out"

    h="$(home_for nvidia-notty)"
    out="$(in_nvidia "$h" "$vga" 'ask_nvidia; mod_nvidia')"
    [[ "$out" == *"no terminal to ask on"*"choice=no changes=0" && ! -e "$h/.local/state/level-up/nvidia-choice" ]] \
        && pass "nvidia: with no terminal and no answer it installs nothing and says how" \
        || fail "nvidia no terminal: $out"

    # Secure Boot state: byte 5 of the SecureBoot EFI variable.
    mkdir -p "$WORK/efi-on" "$WORK/efi-off" "$WORK/efi-none"
    printf '\x07\x00\x00\x00\x01' > "$WORK/efi-on/SecureBoot-8be4df61-93ca-11d2-aa0d-00e098032b8c"
    printf '\x07\x00\x00\x00\x00' > "$WORK/efi-off/SecureBoot-8be4df61-93ca-11d2-aa0d-00e098032b8c"
    out=""
    for r in on off none; do
        out+="$(LU_EFIVARS="$WORK/efi-$r" in_nvidia "$(home_for nvidia-sb)" "$other" \
            'nvidia_secure_boot_on && echo yes || echo no' | sed -n 1p) "
    done
    [[ "$out" == "yes no no " ]] \
        && pass "nvidia: tells Secure Boot on from off (and from no EFI)" || fail "nvidia Secure Boot: $out"
}

# ---------------------------------------------------------------- desktop scripts (M3)

# A folder of fake commands. Each one logs "<name> <args>" to $WORK/calls and
# prints what $WORK/reply-<name> holds (if anything). The fake fuzzel, like the
# real one, reads its whole list first (kept in $WORK/fuzzel-in).
stubs() {
    local d="$WORK/stubs" c
    mkdir -p "$d"
    for c in "$@"; do
        cat > "$d/$c" <<STUB
#!/usr/bin/env bash
printf '%s\n' "$c \$*" >> "$WORK/calls"
[[ "$c" == fuzzel ]] && cat > "$WORK/fuzzel-in"
[[ -f "$WORK/reply-$c" ]] && cat "$WORK/reply-$c"
exit 0
STUB
        chmod +x "$d/$c"
    done
    echo "$d"
}
calls() { cat "$WORK/calls" 2>/dev/null || true; }
reset_calls() { rm -f "$WORK/calls" "$WORK"/reply-* "$WORK/fuzzel-in"; }

# A fake /sys/class/power_supply: a laptop battery, the charger, and a mouse battery.
fake_battery() {
    local r="$WORK/power"
    mkdir -p "$r/BAT0" "$r/AC" "$r/hidpp_battery_0"
    echo Battery > "$r/BAT0/type"; echo System > "$r/BAT0/scope"
    echo Mains > "$r/AC/type"
    echo Battery > "$r/hidpp_battery_0/type"; echo Device > "$r/hidpp_battery_0/scope"
    echo 3 > "$r/hidpp_battery_0/capacity"; echo Discharging > "$r/hidpp_battery_0/status"
    echo "$r"
}
set_battery() { echo "$2" > "$1/BAT0/capacity"; echo "$3" > "$1/BAT0/status"; sleep 0.6; }

t_battery_watch() {
    local s r pid out
    s="$(stubs notify-send makoctl)"
    r="$(fake_battery)"
    reset_calls
    echo 7 > "$WORK/reply-notify-send"
    set_battery "$r" 50 Discharging
    env PATH="$s:$PATH" LU_POWER_SUPPLY_ROOT="$r" LU_BATTERY_INTERVAL=0.2 SWAYSOCK= \
        bash "$ROOT/bin/level-up-battery-watch" & pid=$!
    sleep 0.6
    set_battery "$r" 19 Discharging
    set_battery "$r" 18 Discharging
    set_battery "$r" 9 Discharging
    set_battery "$r" 9 Charging
    set_battery "$r" 15 Discharging
    set_battery "$r" 4 Discharging
    kill "$pid" 2>/dev/null || true; wait "$pid" 2>/dev/null || true
    out="$(calls)"
    if [[ "$out" == "notify-send -a Level-Up -u normal -i battery-low-symbolic -p Battery low 19 % left.
notify-send -a Level-Up -u critical -i battery-caution-symbolic -p -r 7 Battery very low 9 % left. Plug in soon.
makoctl dismiss -n 7
notify-send -a Level-Up -u normal -i battery-low-symbolic -p Battery low 15 % left.
notify-send -a Level-Up -u critical -i battery-empty-symbolic -p -r 7 Battery almost empty 4 % left. Plug in now, or save your work." ]]; then
        pass "battery alerts: once at 20, 10 and 5 %, critical below 10 %, reset and closed on charging, mouse battery ignored"
    else
        fail "battery alerts:"$'\n'"$out"
    fi
    # Starting low shows only the lowest level; it stops by itself when Sway's socket is gone.
    reset_calls
    out="did not stop"
    env PATH="$s:$PATH" LU_POWER_SUPPLY_ROOT="$r" LU_BATTERY_INTERVAL=0.1 SWAYSOCK="$WORK/no-such-socket" \
        timeout 5 bash "$ROOT/bin/level-up-battery-watch" && out=stopped
    rm -rf "$r/BAT0"
    env PATH="$s:$PATH" LU_POWER_SUPPLY_ROOT="$r" LU_BATTERY_INTERVAL=0.1 SWAYSOCK="$WORK/no-such-socket" \
        timeout 5 bash "$ROOT/bin/level-up-battery-watch" || out="did not stop"
    [[ "$out" == stopped && "$(calls)" == *"Battery almost empty 4 %"* && "$(calls | wc -l)" == 1 ]] \
        && pass "battery alerts: start at 4 % gives one alert; no battery, none; they stop when Sway stops" \
        || fail "battery alerts start/stop: $out $(calls)"
}

two_outputs='[{"name":"HDMI-A-1","active":true,"rect":{"x":1920,"y":0},"current_mode":{"width":2560,"height":1440},"make":"Dell Inc.","model":"U2723QE"},
 {"name":"eDP-1","active":true,"rect":{"x":0,"y":0},"current_mode":{"width":1920,"height":1200},"make":"Unknown","model":""},
 {"name":"DP-2","active":false,"rect":{"x":0,"y":0},"current_mode":{"width":0,"height":0},"make":"X","model":"Y"}]'

t_screen_chooser() {
    local s out
    s="$(stubs swaymsg fuzzel)"
    reset_calls
    printf '%s\n' "$two_outputs" > "$WORK/reply-swaymsg"
    # Screen 1 is listed first, though the portal sent it second.
    echo 0 > "$WORK/reply-fuzzel"
    out="$(printf 'Monitor: HDMI-A-1 Dell Inc. U2723QE (HDMI-A-1)\nMonitor: eDP-1\nWindow: Notes — Mousepad (29ec0089ae)\n' | PATH="$s:$PATH" bash "$ROOT/bin/level-up-screen-chooser")"
    [[ "$out" == "Monitor: eDP-1" ]] && pass "screen chooser: prints the portal's own line for the screen picked" \
        || fail "screen chooser answer: '$out'"
    out="$(cat "$WORK/fuzzel-in")"
    [[ "$out" == $'Screen 1 (left): eDP-1, 1920x1200\nScreen 2 (right): HDMI-A-1, 2560x1440, Dell Inc. U2723QE\nWindow: Notes — Mousepad' ]] \
        && pass "screen chooser: screens first, numbered left to right, with place, size and make" \
        || fail "screen chooser labels:"$'\n'"$out"
    rm -f "$WORK/reply-fuzzel"
    out="$(printf 'Monitor: eDP-1\n' | PATH="$s:$PATH" bash "$ROOT/bin/level-up-screen-chooser"; echo "rc=$?")"
    [[ "$out" == "rc=0" ]] && pass "screen chooser: Esc prints nothing (the share is cancelled)" \
        || fail "screen chooser cancel: '$out'"
}

t_power_menu() {
    local s i out=""
    s="$(stubs fuzzel swaylock swaymsg systemctl level-up-settings)"
    for i in 0 1 2 3 4 5 6; do
        reset_calls
        echo "$i" > "$WORK/reply-fuzzel"
        env -u XDG_CONFIG_HOME HOME="$WORK/h" PATH="$s:$PATH" bash "$ROOT/bin/level-up-power-menu"
        out+="$(calls | grep -v '^fuzzel' || true)|"
    done
    reset_calls
    PATH="$s:$PATH" bash "$ROOT/bin/level-up-power-menu"
    out+="$(calls | grep -vc '^fuzzel' || true)"
    [[ "$out" == "level-up-settings |level-up-settings --page appearance|swaylock -f -C $WORK/h/.config/level-up/theme/swaylock.conf|swaymsg exit|systemctl suspend|systemctl reboot|systemctl poweroff|0" ]] \
        && pass "menu: Settings, Appearance, Lock (themed), Log out, Suspend, Restart, Shut down; Esc does nothing" \
        || fail "power menu: $out"
}

t_window_switcher() {
    local s out
    s="$(stubs swaymsg fuzzel)"
    reset_calls
    cat > "$WORK/reply-swaymsg" <<'JSON'
{"nodes":[{"name":"__i3","nodes":[{"type":"workspace","name":"__i3_scratch","nodes":[],"floating_nodes":[{"type":"floating_con","id":30,"pid":3,"app_id":"Alacritty","name":"notes"}]}]},
 {"name":"eDP-1","nodes":[{"type":"workspace","name":"1","nodes":[{"type":"con","id":10,"pid":1,"app_id":"firefox","name":"Level-Up"},
   {"type":"con","id":11,"nodes":[{"type":"con","id":12,"pid":2,"app_id":null,"window_properties":{"class":"Gimp"},"name":"GIMP"}]}],"floating_nodes":[]}]}]}
JSON
    echo 2 > "$WORK/reply-fuzzel"
    PATH="$s:$PATH" bash "$ROOT/bin/level-up-windows" > /dev/null
    out="$(cat "$WORK/fuzzel-in")|$(calls | tail -n1)"
    [[ "$out" == $'[scratchpad] Alacritty: notes\n[1] firefox: Level-Up\n[1] Gimp: GIMP|swaymsg -q [con_id=12] focus' ]] \
        && pass "window switcher: lists every window (nested, X11 and scratchpad too) and focuses the one picked" \
        || fail "window switcher: $out"
}

t_screenshot() {
    local s out h
    s="$(stubs grim slurp wl-copy notify-send swaymsg xdg-user-dir)"
    h="$WORK/home-shot"
    mkdir -p "$h"
    reset_calls
    echo "$h/Bilder" > "$WORK/reply-xdg-user-dir"
    echo '[{"name":"eDP-1","focused":false},{"name":"HDMI-A-1","focused":true}]' > "$WORK/reply-swaymsg"
    cat > "$s/grim" <<STUB
#!/usr/bin/env bash
printf '%s\n' "grim \$*" >> "$WORK/calls"
: > "\${@: -1}"
STUB
    HOME="$h" PATH="$s:$PATH" bash "$ROOT/bin/level-up-screenshot" screen
    out="$(calls)"
    [[ "$out" == *"grim -o HDMI-A-1 $h/Bilder/Screenshots/Screenshot_"*".png"* && "$out" == *"wl-copy --type image/png"* \
        && "$out" == *"notify-send -a Level-Up"* && -n "$(ls "$h/Bilder/Screenshots")" ]] \
        && pass "screenshot: the focused screen goes to Pictures/Screenshots (the user's own folder name), the clipboard and a notification" \
        || fail "screenshot screen: $out"
    reset_calls
    echo '10,10 50x50' > "$WORK/reply-slurp"
    HOME="$h" PATH="$s:$PATH" bash "$ROOT/bin/level-up-screenshot" area
    [[ "$(calls)" == *"grim -g 10,10 50x50 "* ]] && pass "screenshot: an area from slurp" || fail "screenshot area: $(calls)"
}

# Every module named in the bar has its settings, and every script a config names exists.
t_desktop_configs() {
    local c="$ROOT/configs" mods missing="" m
    if have jq; then
        mods="$(grep -v '^[[:space:]]*//' "$c/waybar/config.jsonc" | jq -r '(."modules-left" + ."modules-center" + ."modules-right")[]')"
        for m in $mods; do
            [[ "$m" == sway/mode ]] && continue
            grep -v '^[[:space:]]*//' "$c/waybar/config.jsonc" | jq -e --arg m "$m" 'has($m)' > /dev/null || missing+=" $m"
        done
        [[ -z "$missing" ]] && pass "Waybar: every module in the bar has its settings ($(wc -w <<<"$mods") modules)" \
            || fail "Waybar modules without settings:$missing"
    else skip "Waybar modules (jq not installed)"; fi
    if have xmllint; then
        xmllint --noout "$c/Thunar/uca.xml" 2>/dev/null \
            && [[ "$(grep -c '<unique-id>level-up-' "$c/Thunar/uca.xml")" == 4 ]] \
            && pass "Thunar custom actions file is valid XML with 4 actions" || fail "Thunar uca.xml"
    else skip "Thunar uca.xml (xmllint not installed)"; fi
    missing=""
    while IFS= read -r m; do
        # level-up-theme comes from theme-manager/, level-up-session(.target) from system/.
        [[ "$m" == level-up-theme || "$m" == level-up-session ]] && continue
        [[ -x "$ROOT/bin/$m" ]] && grep -qw "$m" "$ROOT/installer/modules/desktop.sh" || missing+=" $m"
    done < <(grep -ho 'level-up-[a-z-]*' "$c/sway/config" "$c/sway/keybindings.conf" \
        "$c/waybar/config.jsonc" "$c/xdg-desktop-portal-wlr/config" | sort -u)
    [[ -z "$missing" ]] && pass "every level-up-* command the configs use is in bin/ and linked by the installer" \
        || fail "commands missing from bin/ or desktop.sh:$missing"
    grep -qxF 'chooser_type=dmenu' "$c/xdg-desktop-portal-wlr/config" \
        && grep -qxF 'chooser_cmd=~/.local/bin/level-up-screen-chooser' "$c/xdg-desktop-portal-wlr/config" \
        && pass "screen sharing asks which screen through level-up-screen-chooser" || fail "xdg-desktop-portal-wlr config"
    grep -qE '^exec dbus-update-activation-environment --systemd .* && systemctl --user start level-up-session.target$' "$c/sway/config" \
        && grep -qxF 'BindsTo=graphical-session.target' "$c/systemd/user/level-up-session.target" \
        && grep -qF 'systemctl --user stop level-up-session.target graphical-session.target' "$ROOT/system/level-up-session" \
        && pass "Sway starts graphical-session.target after sharing its environment; level-up-session stops it" \
        || fail "graphical-session.target wiring (sway config, level-up-session.target, level-up-session)"
    if LC_ALL=C.UTF-8 grep -rlP '[\x{e000}-\x{f8ff}]' "$c" > "$WORK/pua" 2>/dev/null; then
        fail "icon characters written as-is (use \\uXXXX codes so they can be read and edited):"$'\n'"$(cat "$WORK/pua")"
    else
        pass "icons in the configs are written as \\uXXXX codes"
    fi
    if grep -vE '^[[:space:]]*(#|$)' "$c/level-up-settings/swayidle.conf" | grep -vqE '^(timeout [0-9]+ |before-sleep |lock |unlock |after-resume |idlehint )'; then
        fail "swayidle config has a line swayidle does not know"
    else
        pass "swayidle config uses only swayidle commands"
    fi
}

# ---------------------------------------------------------------- settings app (M4)

# The GJS unit tests (tests/settings-app/unit.js); each of their lines counts here.
t_settings_app() {
    if ! have gjs; then skip "settings app unit tests (gjs not installed)"; return; fi
    local out line
    out="$(cd "$ROOT" && gjs -m tests/settings-app/unit.js 2>&1)" || true
    while IFS= read -r line; do
        case "$line" in
            "ok    "*) pass "settings app: ${line#ok    }" ;;
            "FAIL  "*) fail "settings app: ${line#FAIL  }" ;;
        esac
    done <<< "$out"
    grep -qE "^(ok|FAIL)  " <<< "$out" || fail "settings app unit tests did not run:"$'\n'"$out"
}

# ---------------------------------------------------------------- portability, lint

t_portable() {
    local paths=() n names slug found=0
    for n in "${SHIPPED[@]}"; do paths+=("$ROOT/$n"); done
    paths+=("$HERE/run.sh" "$HERE/README.md")
    if grep -rnI -F -- "/ho""me/" "${paths[@]}" > "$WORK/scan" 2>/dev/null; then
        fail "hard-coded home paths:"$'\n'"$(cat "$WORK/scan")"
        found=1
    fi
    # The repository's own address (<owner>/level-up, read from setup.sh) is not a user name.
    slug="$(sed -n 's|.*https://github\.com/\([A-Za-z0-9-]*/level-up\)\.git.*|\1|p' "$ROOT/setup.sh" | head -n1)"
    read -r -a names <<<"$(id -un) ${LEVEL_UP_FORBIDDEN_NAMES:-}"
    for n in "${names[@]}"; do
        [[ -n "$n" ]] || continue
        if grep -rnIw -F -- "$n" "${paths[@]}" 2>/dev/null \
            | sed "s|${slug:-//}||g" | grep -w -F -- "$n" > "$WORK/scan"; then
            fail "user name '$n' found:"$'\n'"$(cat "$WORK/scan")"
            found=1
        fi
    done
    (( found )) || pass "no home paths or user names (${names[*]}) in the shipped files"
}

t_shellcheck() {
    if ! have shellcheck; then skip "ShellCheck (not installed)"; return; fi
    if (cd "$ROOT" && shellcheck -x setup.sh install.sh installer/lib.sh installer/modules/*.sh \
        system/level-up-session system/maintenance/level-up-maintenance bin/level-up-* tests/installer/*.sh tests/vm/session.sh tests/desktop/*.sh); then
        pass "ShellCheck is clean"
    else
        fail "ShellCheck found problems"
    fi
}

t_install_file
t_ensure_kv_line
t_ensure_link
t_check_os
t_refuse_root
t_install_args
t_setup_clone
t_wiring_lines
t_no_colors_or_fonts
t_config_syntax
t_package_names
t_nvidia
t_battery_watch
t_screen_chooser
t_power_menu
t_window_switcher
t_screenshot
t_desktop_configs
t_settings_app
t_portable
t_shellcheck

echo
echo "Installer tests: $PASS passed, $FAIL failed, $SKIP skipped."
(( FAIL == 0 ))
