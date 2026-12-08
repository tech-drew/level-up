# shellcheck shell=bash
# Module "fonts": Noto Sans Mono, Noto Sans and Font Awesome 7 from Fedora, plus the
# Nerd Font "Symbols Only" font from its GitHub release (icons only, as a fallback).

LU_PKGS_FONTS=(google-noto-sans-mono-fonts google-noto-sans-fonts fontawesome-7-free-fonts fontconfig)

# Pinned release. The checksum is the one Nerd Fonts publishes in SHA-256.txt.
LU_NERD_VERSION="v3.5.1"
LU_NERD_SHA256="01172f37db8543edb102e5cb5c64101c9f4686630804d49b419aa07b23a69996"
LU_NERD_URL="https://github.com/ryanoasis/nerd-fonts/releases/download/$LU_NERD_VERSION/NerdFontsSymbolsOnly.tar.xz"

mod_fonts() {
    pkg_install "${LU_PKGS_FONTS[@]}"
    nerd_symbols
}

nerd_symbols() {
    local dir="$LU_DATA/fonts/level-up" stamp want tmp
    stamp="$dir/.level-up-version"
    want="$LU_NERD_VERSION $LU_NERD_SHA256"
    if [[ -f "$stamp" && "$(cat "$stamp")" == "$want" \
        && -f "$dir/SymbolsNerdFontMono-Regular.ttf" && -f "$dir/SymbolsNerdFont-Regular.ttf" ]]; then
        ok "Nerd Font Symbols $LU_NERD_VERSION"
        return 0
    fi
    tmp="$(mktemp -d)"
    say "    downloading Nerd Font Symbols $LU_NERD_VERSION..."
    run curl -fsSL --retry 3 -o "$tmp/symbols.tar.xz" "$LU_NERD_URL"
    if [[ "$(hash_of "$tmp/symbols.tar.xz")" != "$LU_NERD_SHA256" ]]; then
        rm -rf "$tmp"
        die "the Nerd Font download does not match its published checksum; nothing was installed."
    fi
    run tar -xJf "$tmp/symbols.tar.xz" -C "$tmp" \
        SymbolsNerdFontMono-Regular.ttf SymbolsNerdFont-Regular.ttf LICENSE
    mkdir -p "$dir"
    mv -f "$tmp/SymbolsNerdFontMono-Regular.ttf" "$tmp/SymbolsNerdFont-Regular.ttf" "$dir/"
    mv -f "$tmp/LICENSE" "$dir/LICENSE-nerd-fonts"
    printf '%s\n' "$want" > "$stamp"
    rm -rf "$tmp"
    run fc-cache -f "$dir"
    changed "installed Nerd Font Symbols $LU_NERD_VERSION in $(pretty "$dir")"
}
