# Level-Up Keybindings

**Super** is the Windows key. The keys live in `~/.config/sway/keybindings.conf` (Super + Shift + H opens it). Sway's own documentation: `man 5 sway`.

## Apps

| Keys | Opens |
|---|---|
| Super + T, Super + Enter | Terminal (Alacritty) |
| Super + S | App launcher (Fuzzel). Esc closes it. |
| Super + B | Firefox |
| Super + E | Files (Thunar) |
| Super + K | Text editor (Mousepad) |
| Super + Esc | btop (like a task manager) |
| Super + Tab | Window switcher: every open window, pick one to go to it |
| Super + I | Level-Up Settings: displays, keyboard shortcuts, power |
| Print | Screenshot of the screen that has focus (saved in Pictures/Screenshots and copied) |
| Super + Shift + S | Screenshot of an area you drag (saved and copied) |

## Windows

| Keys | Does |
|---|---|
| Super + C | Close the window |
| Super + F | Float the window, or tile it again |
| Super + Shift + F | Full screen on or off |
| Super + Shift + L | Turn side-by-side windows into one above the other, and back |
| Super + arrows | Move focus |
| Super + Shift + arrows | Move the window |
| Super + R, then arrows | Resize (Enter or Esc to stop) |
| Super + left mouse drag | Move a window |
| Super + right mouse drag | Resize a window |

## Workspaces

| Keys | Does |
|---|---|
| Super + 1 … 9, 0 | Go to workspace 1 … 10 |
| Super + Shift + 1 … 9, 0 | Move the window to workspace 1 … 10 |
| Super + mouse wheel | Next or previous workspace |
| Super + D | Show or hide the scratchpad (a hidden drawer for windows) |
| Super + Shift + D | Put the window in the scratchpad |

## Session

| Keys | Does |
|---|---|
| Super + L | Lock the screen |
| Super + X | Menu (also the power icon at the left of the bar): Settings, Appearance, Lock, Log out, Suspend, Restart, Shut down |
| Super + Q | Log out (asks first) |
| Super + N | Close the newest notification |
| Super + Shift + N | Bring back the last notification |
| Super + Shift + C | Reload Sway's config |

## Edit the configs

| Keys | Opens in Neovim |
|---|---|
| Super + H | `~/.config/sway/config` |
| Super + Shift + H | `~/.config/sway/keybindings.conf` |
| Super + A | `~/.config/alacritty/alacritty.toml` |
| Super + W | `~/.config/waybar/config.jsonc` |
| Super + Shift + W | `~/.config/waybar/style.css` |

## Media keys

Volume up, down, mute and mic mute (`wpctl`), screen brightness (`brightnessctl`), and play, pause, next and previous (`playerctl`). They also work on the lock screen.

Waybar's buttons and what they open: [desktop.md](desktop.md).

## Changing a key

The easy way: Super + I, Keyboard. Click a shortcut and press the new keys; a key that is taken can be swapped, and Reset puts Level-Up's keys back ([settings-app.md](settings-app.md)). The app writes your changes to `~/.config/level-up/settings/sway-keys.conf`.

By hand: add your own keys in a new file in `~/.config/sway/config.d/`, for example `~/.config/sway/config.d/my-keys.conf`:

```text
bindsym $mod+g exec gimp
```

Then press Super + Shift + C. Files in `config.d/` are read last and are never touched by Level-Up updates. To change a Level-Up key, use `unbindsym` first, then bind it again.

## Changes from the Hyprland edition

- Super + P (pseudo-tiling) and Super + V (virt-manager) are gone: Sway has no pseudo-tiling, and virt-manager is not part of Level-Up.
- Super + Shift + A (terminal colors) is gone: colors come from the theme (`level-up-theme`).
- Super + Shift + H opens the keybindings file instead of the lock screen config (the lock screen's look comes from the theme).
- The special workspace is now Sway's scratchpad (Super + D).
- Super + Q asks before logging out.
- New: Super + Enter, Super + Shift + F, Super + R, Super + Shift + C, workspaces 5 to 10.
- New in the Sway edition's desktop (M3): Super + X (power menu, like Windows), Super + Tab (window switcher), Print, Super + N and Super + Shift + N. Super + Shift + S now also saves the screenshot.
