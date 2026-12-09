# shellcheck shell=bash
# Module "packages": the desktop's Fedora packages. Fonts, the login screen and
# the apps have their own modules.

# The desktop, and what the Theme Manager needs (dconf, gsettings-desktop-schemas,
# swaybg, mesa-dri-drivers). sway-config-minimal: Sway's fallback config without
# extra packages (Level-Up brings its own config). Then (M3): lock and idle, the
# polkit agent, notifications from scripts, JSON for the scripts, screen sharing
# (portals), and what Waybar's buttons open (volume, Wi-Fi, Bluetooth). Then (M4): the
# settings app (GJS, GTK 4, libadwaita), screen layouts (kanshi), Duplicate (wl-mirror)
# and power modes (power-profiles-daemon; the app uses its D-Bus API, D-021).
LU_PKGS_DESKTOP=(
    sway sway-config-minimal swaybg swaylock waybar fuzzel mako
    xorg-x11-server-Xwayland mesa-dri-drivers
    dconf gsettings-desktop-schemas dbus-tools dbus-daemon xdg-user-dirs
    adwaita-icon-theme hicolor-icon-theme papirus-icon-theme papirus-icon-theme-dark papirus-icon-theme-light
    pipewire wireplumber pipewire-pulseaudio pipewire-alsa
    wl-clipboard grim slurp brightnessctl playerctl
    swayidle mate-polkit libnotify jq
    xdg-desktop-portal xdg-desktop-portal-wlr xdg-desktop-portal-gtk
    pavucontrol NetworkManager-wifi NetworkManager-tui bluez blueman
    gjs gtk4 libadwaita kanshi wl-mirror power-profiles-daemon
)

# Terminal tools. The last line is what LazyVim needs (a compiler and
# tree-sitter-cli build its syntax parsers).
LU_PKGS_TERMINAL=(
    alacritty fastfetch zsh zsh-autosuggestions zsh-syntax-highlighting tmux btop
    neovim git-core curl tar xz
    gcc make ripgrep fd-find fzf tree-sitter-cli lazygit
)

mod_packages() {
    pkg_install "${LU_PKGS_DESKTOP[@]}" "${LU_PKGS_TERMINAL[@]}"
}
