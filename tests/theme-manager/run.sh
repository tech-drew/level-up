#!/usr/bin/env bash
# Theme Manager tests. Plain bash, no test framework.
# Run them in the test VM: tests/theme-manager/run-in-vm.sh does it for you.
#
# Usage: tests/theme-manager/run.sh [--update-golden]
#   --update-golden  rewrite golden/<theme>/ from the current templates.
#                    Check the result with git diff before you commit it.
#
# Environment:
#   LEVEL_UP_FORBIDDEN_NAMES  more user names the path scan must not find (space-separated)
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
CLI="$ROOT/theme-manager/bin/level-up-theme"
GOLDEN="$HERE/golden"
THEMES=(level-up midnight daylight nord gruvbox everforest catppuccin-mocha rose-pine solarized-light)
UPDATE=0
[[ "${1:-}" == --update-golden ]] && UPDATE=1

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
PASS=0
FAIL=0
SKIP=0

pass() { PASS=$((PASS + 1)); echo "ok    $1"; }
fail() { FAIL=$((FAIL + 1)); echo "FAIL  $1"; }
skip() { SKIP=$((SKIP + 1)); echo "skip  $1"; }

# Run the CLI in a sandbox <box> with its own config, data and runtime folders,
# no Sway socket and no D-Bus session. LUT_ROOT / LUT_CLI point at another copy.
lut() {
    local box="$WORK/box/$1"
    shift
    mkdir -p "$box/run"
    chmod 700 "$box/run"
    env -u SWAYSOCK -u DBUS_SESSION_BUS_ADDRESS \
        XDG_CONFIG_HOME="$box/config" XDG_DATA_HOME="$box/data" XDG_RUNTIME_DIR="$box/run" \
        LEVEL_UP_ROOT="${LUT_ROOT:-$ROOT}" "${LUT_CLI:-$CLI}" "$@"
}
out_dir() { echo "$WORK/box/$1/config/level-up/theme"; }
user_themes() { echo "$WORK/box/$1/config/level-up/themes"; }
sums() {
    if [[ -d "$1" ]]; then (cd "$1" && sha256sum -- *); else echo "(no output folder)"; fi
}

# Golden files hold @LEVEL_UP_ROOT@ where the Level-Up folder's path appears.
normalize() {
    local s
    s="$(<"$1")"
    printf '%s\n' "${s//"$ROOT"/@LEVEL_UP_ROOT@}"
}

# A copy of the Level-Up folder that a test may change.
fake_root() {
    local dir="$WORK/root-$1"
    mkdir -p "$dir"
    cp -r "$ROOT/theme-manager" "$ROOT/themes" "$ROOT/wallpapers" "$dir/"
    echo "$dir"
}

t_golden() {
    local theme out f bad
    for theme in "${THEMES[@]}"; do
        if ! lut "golden-$theme" apply --no-reload "$theme" >/dev/null; then
            fail "golden $theme: apply failed"
            continue
        fi
        out="$(out_dir "golden-$theme")"
        if (( UPDATE )); then
            rm -rf "${GOLDEN:?}/$theme"
            mkdir -p "$GOLDEN/$theme"
            for f in "$out"/*; do normalize "$f" > "$GOLDEN/$theme/${f##*/}"; done
            pass "golden $theme: updated"
            continue
        fi
        bad=0
        if ! diff <(cd "$out" && ls) <(cd "$GOLDEN/$theme" && ls) >/dev/null 2>&1; then
            fail "golden $theme: the list of generated files changed"
            bad=1
        fi
        for f in "$out"/*; do
            if ! diff -u "$GOLDEN/$theme/${f##*/}" <(normalize "$f") > "$WORK/diff" 2>&1; then
                fail "golden $theme/${f##*/} differs:"
                sed -n '1,15p' "$WORK/diff"
                bad=1
            fi
        done
        local files=("$out"/*)
        (( bad )) || pass "golden $theme: all ${#files[@]} files match"
    done
}

t_no_placeholders_left() {
    local theme
    for theme in "${THEMES[@]}"; do
        if grep -rn '{{' "$(out_dir "golden-$theme")" >/dev/null; then
            fail "placeholders left in the $theme output"
        else
            pass "no placeholders left in the $theme output"
        fi
    done
}

t_idempotent() {
    local before after msg
    lut idem apply --no-reload midnight >/dev/null
    before="$(sums "$(out_dir idem)")"
    msg="$(lut idem apply --no-reload midnight)"
    after="$(sums "$(out_dir idem)")"
    if [[ "$before" == "$after" && "$msg" == *": 0 file(s) changed"* ]]; then
        pass "applying the same theme twice gives byte-identical output and changes nothing"
    else
        fail "applying the same theme twice changed something: $msg"
    fi
}

t_switch_back() {
    local first again
    lut switch apply --no-reload level-up >/dev/null
    first="$(sums "$(out_dir switch)")"
    lut switch apply --no-reload daylight >/dev/null
    lut switch apply --no-reload midnight >/dev/null
    lut switch apply --no-reload level-up >/dev/null
    again="$(sums "$(out_dir switch)")"
    if [[ "$first" == "$again" ]]; then
        pass "switching away and back gives the same files"
    else
        fail "switching away and back left different files"
    fi
}

t_current_and_list() {
    local list
    if lut cl current >/dev/null 2>&1; then
        fail "current should fail before any theme is applied"
    else
        pass "current fails before any theme is applied"
    fi
    lut cl apply --no-reload daylight >/dev/null
    if [[ "$(lut cl current)" == daylight ]]; then
        pass "current prints daylight"
    else
        fail "current printed '$(lut cl current)', not daylight"
    fi
    list="$(lut cl list)"
    if grep -q '^\* daylight .*Daylight (light)' <<<"$list" \
        && grep -q '^  level-up .*Level-Up (dark)' <<<"$list" \
        && grep -q '^  midnight .*Midnight (dark)' <<<"$list"; then
        pass "list shows the shipped themes and marks the current one"
    else
        fail "list output is wrong:"$'\n'"$list"
    fi
}

t_bad_palettes() {
    local good="$ROOT/themes/level-up/palette.conf" dir before name edit rc msg
    lut bad apply --no-reload level-up >/dev/null
    before="$(sums "$(out_dir bad)")"
    while IFS='|' read -r name edit; do
        dir="$(user_themes bad)/$name"
        mkdir -p "$dir"
        sed -e "$edit" "$good" > "$dir/palette.conf"
        rc=0
        msg="$(lut bad apply --no-reload "$name" 2>&1)" || rc=$?
        if (( rc == 1 )) && [[ "$(sums "$(out_dir bad)")" == "$before" ]]; then
            pass "bad palette '$name' is refused, nothing changed (${msg#level-up-theme: })"
        else
            fail "bad palette '$name': exit $rc, output changed or not refused: $msg"
        fi
    done <<'EOF'
missing-key|/^accent=/d
short-color|s/^accent=.*/accent=#12345/
named-color|s/^bg=.*/bg=red/
bad-scheme|s/^gtk_scheme=.*/gtk_scheme=blue/
twice|$a fg=#ffffff
not-key-value|$a this is not a setting
reserved-key|$a theme=other
bad-font|s/^font_mono=.*/font_mono=Bad"Font/
bad-size|s/^font_size=.*/font_size=big/
bad-name|s/^name=.*/name=Bad*\/Name/
no-wallpaper|s/^wallpaper=.*/wallpaper=nothing-here.png/
wallpaper-folder|s/^wallpaper=.*/wallpaper=..\/level-up.png/
bad-folders|s/^icon_folders=.*/icon_folders=purple/
folders-spaces|s/^icon_folders=.*/icon_folders=blue grey/
EOF
}

t_bad_names() {
    local args
    for args in "apply ../level-up" "apply no-such-theme" "apply" "apply level-up midnight" \
                "apply --bogus level-up" "frobnicate"; do
        # shellcheck disable=SC2086 # split on purpose
        if lut names $args >/dev/null 2>&1; then
            fail "'level-up-theme $args' should fail"
        else
            pass "'level-up-theme $args' fails"
        fi
    done
    if [[ -e "$(out_dir names)" ]]; then fail "a failed command created output"; else pass "failed commands create no output"; fi
}

t_user_theme_wins() {
    local dir
    dir="$(user_themes user)/level-up"
    mkdir -p "$dir"
    sed 's/^accent=.*/accent=#123456/' "$ROOT/themes/level-up/palette.conf" > "$dir/palette.conf"
    lut user apply --no-reload level-up >/dev/null
    if grep -q '#123456' "$(out_dir user)/sway.conf" && [[ "$(lut user list)" == *"level-up "*"[yours]"* ]]; then
        pass "your own theme wins over a shipped one with the same name"
    else
        fail "a user theme did not override the shipped one"
    fi
}

t_backgrounds() {
    local png="$WORK/pic.png" jpg="$WORK/pic one.jpg" bg out
    bg="$WORK/box/bg/config/level-up/backgrounds"
    out="$(out_dir bg)"
    cp "$ROOT/wallpapers/level-up.png" "$png"
    printf '\xff\xd8\xff\xe0fake-jpeg-body' > "$jpg"
    lut bg apply --no-reload midnight >/dev/null
    # 1. An image as the wallpaper: copied in; Sway and swaylock both use the copy.
    lut bg wallpaper --no-reload "$png" >/dev/null
    local wp
    wp="$(ls "$bg"/wallpaper-*.png 2>/dev/null)"
    if [[ -n "$wp" ]] && cmp -s "$wp" "$png" && grep -qxF "output * bg \"$wp\" fill" "$out/sway.conf" \
        && grep -qxF "image=$wp" "$out/swaylock.conf" && [[ "$(lut bg current)" == midnight ]]; then
        pass "wallpaper <png>: a copy is used by Sway and the lock screen; the theme stays"
    else
        fail "wallpaper <png>: copy '$wp', sway.conf: $(grep '^output' "$out/sway.conf")"
    fi
    # 2. A theme change keeps your wallpaper.
    lut bg apply --no-reload daylight >/dev/null
    if grep -qxF "output * bg \"$wp\" fill" "$out/sway.conf"; then
        pass "a theme change keeps your wallpaper"
    else
        fail "a theme change lost your wallpaper"
    fi
    # 3. A JPEG (name with a space) for the lock screen only.
    lut bg lockscreen --no-reload "$jpg" >/dev/null
    local lk
    lk="$(ls "$bg"/lockscreen-*.jpg 2>/dev/null)"
    if [[ -n "$lk" ]] && grep -qxF "image=$lk" "$out/swaylock.conf" && grep -qxF "output * bg \"$wp\" fill" "$out/sway.conf" \
        && [[ "$(lut bg backgrounds)" == "wallpaper: $wp"$'\n'"lockscreen: $lk" ]]; then
        pass "lockscreen <jpg>: only the lock screen changes; backgrounds shows both"
    else
        fail "lockscreen <jpg>: $(grep '^image\|^color' "$out/swaylock.conf"); backgrounds: $(lut bg backgrounds | tr '\n' ' ')"
    fi
    # 4. Colors, then back to the defaults; old copies are removed.
    lut bg wallpaper --no-reload "#ABCDEF" >/dev/null
    lut bg lockscreen --no-reload "#123456" >/dev/null
    if grep -qxF "output * bg #abcdef solid_color" "$out/sway.conf" && grep -qxF "color=123456" "$out/swaylock.conf" \
        && [[ -z "$(ls "$bg"/wallpaper-* "$bg"/lockscreen-* 2>/dev/null)" ]]; then
        pass "colors work for both; images no longer used are removed"
    else
        fail "colors: $(grep '^output' "$out/sway.conf"), $(grep '^color' "$out/swaylock.conf"), left: $(ls "$bg")"
    fi
    lut bg wallpaper --no-reload default >/dev/null
    lut bg lockscreen --no-reload wallpaper >/dev/null
    if grep -qxF "output * bg #dfe3e8 solid_color" "$out/sway.conf" && grep -qxF "color=dfe3e8" "$out/swaylock.conf"; then
        pass "default / wallpaper: back to the theme's wallpaper on both"
    else
        fail "defaults: $(grep '^output' "$out/sway.conf"), $(grep '^color\|^image' "$out/swaylock.conf")"
    fi
    # 5. Not an image, a missing file, a bad color: refused, nothing changes.
    local before rc
    before="$(sums "$out")"
    printf 'hello\n' > "$WORK/not-image.png"
    for args in "wallpaper $WORK/not-image.png" "wallpaper $WORK/missing.png" "lockscreen #12345" "wallpaper"; do
        rc=0
        # shellcheck disable=SC2086 # split on purpose
        lut bg $args >/dev/null 2>&1 || rc=$?
        if (( rc == 1 )) && [[ "$(sums "$out")" == "$before" ]]; then
            pass "'$args' is refused and changes nothing"
        else
            fail "'$args': exit $rc, output changed: $([[ "$(sums "$out")" == "$before" ]] && echo no || echo yes)"
        fi
    done
    # 6. Your image deleted by hand: the theme still applies, with its own wallpaper.
    lut bg wallpaper --no-reload "$png" >/dev/null
    rm -f "$bg"/wallpaper-*
    rc=0
    lut bg apply --no-reload level-up >/dev/null 2>&1 || rc=$?
    if (( rc == 0 )) && grep -q "^output \* bg \".*/wallpapers/level-up.png\" fill$" "$out/sway.conf"; then
        pass "a deleted wallpaper image falls back to the theme's"
    else
        fail "deleted image: exit $rc, $(grep '^output' "$out/sway.conf")"
    fi
}

t_template_errors() {
    local root msg rc
    root="$(fake_root tmpl)"
    mkdir -p "$root/theme-manager/adapters/zz"
    printf 'color = {{nope}}\n' > "$root/theme-manager/adapters/zz/zz.conf.tmpl"
    rc=0
    msg="$(LUT_ROOT="$root" LUT_CLI="$root/theme-manager/bin/level-up-theme" lut tmpl apply --no-reload level-up 2>&1)" || rc=$?
    if (( rc == 1 )) && [[ "$msg" == *"{{nope}}"* && ! -e "$(out_dir tmpl)" ]]; then
        pass "an unknown placeholder is an error, nothing written"
    else
        fail "unknown placeholder not caught (exit $rc): $msg"
    fi
    rm "$root/theme-manager/adapters/zz/zz.conf.tmpl"
    printf 'x\n' > "$root/theme-manager/adapters/zz/sway.conf.tmpl"
    rc=0
    msg="$(LUT_ROOT="$root" LUT_CLI="$root/theme-manager/bin/level-up-theme" lut tmpl apply --no-reload level-up 2>&1)" || rc=$?
    if (( rc == 1 )) && [[ "$msg" == *"two templates make 'sway.conf'"* ]]; then
        pass "two templates making the same file is an error"
    else
        fail "duplicate output name not caught (exit $rc): $msg"
    fi
}

t_sway_validation() {
    local root msg rc theme ok=1
    if ! command -v sway >/dev/null 2>&1; then
        skip "Sway checks (sway not installed)"
        return
    fi
    for theme in "${THEMES[@]}"; do
        if ! WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 \
                XDG_RUNTIME_DIR="$WORK" sway -C -c "$(out_dir "golden-$theme")/sway.conf" >/dev/null 2>&1; then
            fail "sway -C rejects the $theme sway.conf"
            ok=0
        fi
    done
    (( ok )) && pass "sway -C accepts sway.conf of all themes"
    root="$(fake_root sway)"
    printf 'client.focused {{accent}}\nnot_a_sway_command\n' >> "$root/theme-manager/adapters/sway/sway.conf.tmpl"
    rc=0
    msg="$(LUT_ROOT="$root" LUT_CLI="$root/theme-manager/bin/level-up-theme" lut sway apply --no-reload level-up 2>&1)" || rc=$?
    if (( rc == 1 )) && [[ "$msg" == *"Sway rejects"* && ! -e "$(out_dir sway)" ]]; then
        pass "a sway.conf that Sway rejects stops the apply, nothing written"
    else
        fail "bad sway.conf not caught (exit $rc): $msg"
    fi
}

t_fuzzel_config() {
    local theme ok=1
    if ! command -v fuzzel >/dev/null 2>&1; then
        skip "Fuzzel check (fuzzel not installed)"
        return
    fi
    for theme in "${THEMES[@]}"; do
        printf 'include=%s\n' "$(out_dir "golden-$theme")/fuzzel.ini" > "$WORK/fuzzel.ini"
        if ! fuzzel --check-config --config="$WORK/fuzzel.ini" >/dev/null 2>&1; then
            fail "fuzzel --check-config rejects the $theme fuzzel.ini"
            ok=0
        fi
    done
    (( ok )) && pass "fuzzel --check-config accepts fuzzel.ini of all themes"
}

t_hooks() {
    local root msg rc
    if pgrep -u "$(id -u)" -x "sway|waybar|mako|btop" >/dev/null; then
        skip "reload hook tests (Sway or a themed app is running; stop it first)"
        return
    fi
    rc=0
    msg="$(lut hooks apply level-up 2>&1)" || rc=$?
    if (( rc == 0 )) && [[ $(grep -c '^  [a-z]' <<<"$msg") == 9 ]]; then
        pass "apply with no apps running: exit 0, all 9 reload hooks report"
    else
        fail "apply with no apps running (exit $rc):"$'\n'"$msg"
    fi
    root="$(fake_root hooks)"
    mkdir -p "$root/theme-manager/adapters/zz"
    printf 'probe\n' > "$root/theme-manager/adapters/zz/zz.txt.tmpl"
    # shellcheck disable=SC2016 # the hook expands these, not this script
    printf '#!/usr/bin/env bash\necho "$LU_THEME $LU_ACCENT $LU_GTK_SCHEME $(basename "$LU_THEME_DIR")"\n' \
        > "$root/theme-manager/adapters/zz/reload.sh"
    rc=0
    msg="$(LUT_ROOT="$root" LUT_CLI="$root/theme-manager/bin/level-up-theme" lut hooks2 apply level-up 2>&1)" || rc=$?
    if (( rc == 0 )) && [[ "$msg" =~ zz\ +level-up\ \#7b5cff\ dark\ theme ]]; then
        pass "reload hooks get the palette as LU_* variables"
    else
        fail "hook environment is wrong (exit $rc):"$'\n'"$msg"
    fi
    printf '#!/usr/bin/env bash\necho "app said no"\nexit 3\n' > "$root/theme-manager/adapters/zz/reload.sh"
    rc=0
    msg="$(LUT_ROOT="$root" LUT_CLI="$root/theme-manager/bin/level-up-theme" lut hooks2 apply midnight 2>&1)" || rc=$?
    if (( rc == 2 )) && [[ "$msg" == *"FAILED: app said no"* ]] \
        && [[ "$(LUT_ROOT="$root" LUT_CLI="$root/theme-manager/bin/level-up-theme" lut hooks2 current)" == midnight ]]; then
        pass "a failed reload gives exit 2, and the theme is still applied"
    else
        fail "failed hook not reported (exit $rc):"$'\n'"$msg"
    fi
}

t_icons() {
    local src="$WORK/papirus" data="$WORK/box/icons/data" hook p c msg dir a b
    hook="$ROOT/theme-manager/adapters/icons/reload.sh"
    # A small Papirus: like the real one, folder.svg is a link to folder-blue.svg.
    for p in 16x16 48x48; do
        mkdir -p "$src/Papirus/$p/places"
        for c in blue violet; do
            touch "$src/Papirus/$p/places/"{"folder-$c.svg","folder-$c-documents.svg","user-$c-home.svg","folder-$c-video.svg"}
        done
        ln -s folder-blue.svg "$src/Papirus/$p/places/folder.svg"
        ln -s folder-blue-documents.svg "$src/Papirus/$p/places/folder-documents.svg"
        ln -s user-blue-home.svg "$src/Papirus/$p/places/user-home.svg"
        ln -s folder-blue-video.svg "$src/Papirus/$p/places/folder-video.svg"
        ln -s folder-video.svg "$src/Papirus/$p/places/folder-videos.svg"
    done
    rm "$src/Papirus/16x16/places/user-violet-home.svg"
    printf '%s\n' '[Icon Theme]' 'Name=Papirus' 'Directories=16x16/places,48x48/apps,48x48/places' '' \
        '[16x16/places]' 'Size=16' 'Type=Fixed' '' '[48x48/apps]' 'Size=48' 'Type=Fixed' '' \
        '[48x48/places]' 'Size=48' 'Type=Fixed' > "$src/Papirus/index.theme"
    icons() {
        mkdir -p "$data"
        env -u DBUS_SESSION_BUS_ADDRESS XDG_RUNTIME_DIR=/nonexistent XDG_DATA_HOME="$data" \
            LU_ICON_SOURCE="${ICON_SRC:-$src}" LU_ICON_BASE="$1" LU_ICON_FOLDERS="$2" bash "$hook" 2>&1
    }
    msg="$(icons Papirus-Dark violet)" || true
    dir="$data/icons/Level-Up-A"
    a="$src/Papirus/48x48/places"
    if [[ "$(readlink "$data/icons/Level-Up")" == Level-Up-A \
        && "$(readlink "$dir/48x48/places/folder.svg")" == "$a/folder-violet.svg" \
        && "$(readlink "$dir/48x48/places/folder-documents.svg")" == "$a/folder-violet-documents.svg" \
        && "$(readlink "$dir/48x48/places/folder-videos.svg")" == "$a/folder-violet-video.svg" \
        && "$(readlink "$dir/16x16/places/folder.svg")" == "$src/Papirus/16x16/places/folder-violet.svg" \
        && ! -e "$dir/16x16/places/user-home.svg" ]] \
        && grep -qx 'Inherits=Papirus-Dark,Papirus,hicolor' "$dir/index.theme" \
        && grep -qx 'Directories=16x16/places,48x48/places' "$dir/index.theme" \
        && grep -qx '\[48x48/places\]' "$dir/index.theme" && ! grep -q 'apps' "$dir/index.theme" \
        && [[ "$msg" == *"no D-Bus session"* ]]; then
        pass "icons: Papirus-Dark with violet folders in Level-Up-A (links followed); a missing color is left to Papirus"
    else
        fail "icons: Level-Up-A is wrong ($msg)"
    fi
    msg="$(icons Papirus-Light blue)" || true
    b="$data/icons/Level-Up-B"
    if [[ "$(readlink "$data/icons/Level-Up")" == Level-Up-B && -d "$dir" \
        && "$(readlink "$b/48x48/places/folder.svg")" == "$a/folder-blue.svg" ]] \
        && grep -qx 'Inherits=Papirus-Light,Papirus,hicolor' "$b/index.theme" \
        && [[ -z "$(find "$data/icons" -maxdepth 1 -name '.lu-icons-*')" ]]; then
        pass "icons: the next apply builds Level-Up-B (GTK reloads on a new name); no temporary folders left"
    else
        fail "icons: the second slot is wrong ($msg)"
    fi
    msg="$(icons Papirus-Dark violet)" || true
    if [[ "$(readlink "$data/icons/Level-Up")" == Level-Up-A ]]; then
        pass "icons: and the one after that goes back to Level-Up-A"
    else
        fail "icons: did not switch back to Level-Up-A ($msg)"
    fi
    msg="$(icons Papirus-Dark violet)" || true
    if [[ "$(readlink "$data/icons/Level-Up")" == Level-Up-A && "$msg" == *"(unchanged)"* ]]; then
        pass "icons: the same base and color again: nothing is rebuilt"
    else
        fail "icons: same colors rebuilt or switched ($msg)"
    fi
    msg="$(ICON_SRC="$WORK/none" icons Papirus-Dark violet)" || true
    if [[ "$msg" == *"Papirus is not installed; skipped"* ]]; then
        pass "icons: without Papirus the step is skipped"
    else
        fail "icons: without Papirus: $msg"
    fi
    # Folder color: the palette's icon_folders=, else the one nearest the accent.
    dir="$(user_themes iconpal)"
    mkdir -p "$dir/orangey" "$dir/greyish"
    sed -e '/^icon_folders=/d' -e 's/^accent=.*/accent=#fe8019/' "$ROOT/themes/level-up/palette.conf" > "$dir/orangey/palette.conf"
    sed -e '/^icon_folders=/d' -e 's/^accent=.*/accent=#8a8a90/' "$ROOT/themes/level-up/palette.conf" > "$dir/greyish/palette.conf"
    lut iconpal apply --no-reload orangey >/dev/null && a="$(cat "$(out_dir iconpal)/icons.conf")"
    lut iconpal apply --no-reload greyish >/dev/null && b="$(cat "$(out_dir iconpal)/icons.conf")"
    if [[ "$a" == *$'\nfolders=orange'* && "$b" == *$'\nfolders=grey'* && "$a" == *$'\nbase=Papirus-Dark'* ]] \
        && grep -qx 'folders=violet' "$GOLDEN/level-up/icons.conf" \
        && grep -qx 'base=Papirus-Light' "$GOLDEN/daylight/icons.conf"; then
        pass "icons: the palette's icon_folders, else the color nearest the accent (orange, grey)"
    else
        fail "icons: folder color from the palette: [$a] [$b]"
    fi
}

t_portable() {
    local paths=() n names found=0
    paths=("$ROOT/theme-manager" "$ROOT/themes" "$HERE" "$ROOT/docs/theme-manager.md")
    if grep -rnI -F -- "/ho""me/" "${paths[@]}" > "$WORK/scan" 2>/dev/null; then
        fail "hard-coded home paths:"$'\n'"$(cat "$WORK/scan")"
        found=1
    fi
    read -r -a names <<<"$(id -un) ${LEVEL_UP_FORBIDDEN_NAMES:-}"
    for n in "${names[@]}"; do
        [[ -n "$n" ]] || continue
        if grep -rnIw -F -- "$n" "${paths[@]}" > "$WORK/scan" 2>/dev/null; then
            fail "user name '$n' found:"$'\n'"$(cat "$WORK/scan")"
            found=1
        fi
    done
    (( found )) || pass "no home paths or user names (${names[*]}) in the shipped files"
}

t_shellcheck() {
    if ! command -v shellcheck >/dev/null 2>&1; then
        skip "ShellCheck (not installed)"
        return
    fi
    if shellcheck -x "$CLI" "$ROOT"/theme-manager/adapters/*/reload.sh "$HERE"/*.sh; then
        pass "ShellCheck is clean"
    else
        fail "ShellCheck found problems"
    fi
}

t_golden
if (( UPDATE )); then
    echo "Golden files updated: $PASS. Check them with git diff."
    exit 0
fi
t_no_placeholders_left
t_idempotent
t_switch_back
t_current_and_list
t_bad_palettes
t_bad_names
t_user_theme_wins
t_backgrounds
t_template_errors
t_sway_validation
t_fuzzel_config
t_hooks
t_icons
t_portable
t_shellcheck

echo
echo "Theme Manager tests: $PASS passed, $FAIL failed, $SKIP skipped."
(( FAIL == 0 ))
