# Compatibility and Security Disclaimer

## Supported systems

**Level-Up (Sway edition) is made for a clean install of Fedora Server 45, x86_64.** The installer refuses other systems.

- It is tested in a virtual machine (Fedora Server 45, virtual GPU without 3D acceleration). Sway runs there with software rendering.
- Real hardware has not been fully tested yet: screen brightness, battery, laptop power profiles, several monitors, high-DPI screens and NVIDIA GPUs. Please report problems as GitHub issues.
- The older Hyprland edition (for Fedora KDE Plasma) is kept in the `archive/hyprland` branch and the `v2.3-hyprland-final` tag.

## Making a bootable USB

Use Fedora Media Writer. Other tools (Rufus, Etcher, UNetbootin) can write Fedora's hybrid ISO wrongly, which can cause boot or install failures.

## Security disclaimer

- The installer uses `sudo` to install Fedora packages and set up the login screen (greetd). It asks before it starts, and it never runs as root.
- It uses only Fedora's own repositories. The one exception is optional: if you have an NVIDIA card and choose NVIDIA's driver, RPM Fusion's `rpmfusion-nonfree-nvidia-driver` repository is turned on and stays on for driver updates (not tested on real hardware yet). The only downloads from elsewhere are LazyVim (from GitHub, when it is installed and the first time Neovim opens) and the Nerd Font symbols (from GitHub; checked against a pinned SHA-256 checksum).
- It changes your login shell to Zsh and replaces config files in `~/.config`. Files of yours it replaces are moved to `~/.local/state/level-up/backup/` first.
- There is **no guarantee** that it works on systems that are not a clean Fedora Server 45. Read the scripts before you run them: `setup.sh`, `install.sh` and `installer/`.
