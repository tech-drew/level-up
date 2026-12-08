# shellcheck shell=bash
# Module "apps": the default apps. Weak dependencies stay off, so the plugins
# that matter are listed by name (codecs for VLC, PipeWire capture for OBS,
# the GTK look for LibreOffice, Wayland support for Qt apps, archives,
# thumbnails and phones for Thunar).

LU_PKGS_APPS=(
    firefox mozilla-openh264
    Thunar gvfs gvfs-mtp tumbler ffmpegthumbnailer thunar-archive-plugin file-roller
    mousepad gnome-calculator gnome-calendar mediawriter
    vlc vlc-plugin-ffmpeg vlc-plugin-pipewire
    gimp
    obs-studio obs-studio-plugin-pwvideo
    libreoffice-writer libreoffice-calc libreoffice-impress libreoffice-gtk3
    qt5-qtwayland qt6-qtwayland
)

mod_apps() {
    pkg_install "${LU_PKGS_APPS[@]}"
}
