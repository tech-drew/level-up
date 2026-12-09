# Theme Manager

One command changes the colors and fonts of the whole desktop, live, with no logout:

```bash
level-up-theme apply daylight
```

This note is the contract every Level-Up component follows. If you add an app, read "Adding an app" at the end.

## How it works

```text
themes/<name>/palette.conf          one theme: colors, fonts, wallpaper
        |
        v   level-up-theme apply <name>   (bash + sed only)
theme-manager/adapters/<app>/*.tmpl one template per app file
        |
        v
~/.config/level-up/theme/           the generated files (one folder, owned by the theme manager)
        |
        v   each app includes its file; reload.sh tells the running app to reload
Sway, Waybar, Fuzzel, swaylock, Mako, GTK (Thunar), Alacritty, btop
```

Apps never copy colors. Their own config *includes* the generated file, so changing the theme never touches the app's config.

## The palette

`themes/<name>/palette.conf`: plain `key=value` lines. Lines starting with `#` are comments. The file is read as data, never run as a script.

| Key | What it is | Example (Level-Up) |
|---|---|---|
| `name` | Name shown to people | `Level-Up` |
| `gtk_scheme` | `dark` or `light` | `dark` |
| `icon_folders` | Folder color of the Papirus icons (optional): one of `adwaita black blue bluegrey breeze brown carmine cyan darkcyan deeporange green grey indigo magenta nordic orange palebrown paleorange pink red teal violet white yaru yellow`. Without it, the color nearest `accent` | `violet` |
| `wallpaper` | An image file name, or a solid color | `level-up.png` or `#151a21` |
| `font_mono` | Terminal, bar and launcher font | `Noto Sans Mono` |
| `font_ui` | Window titles, notifications, lock screen | `Noto Sans` |
| `font_size` | Base size in points | `11` |
| `bg` | Main background | `#1d1d20` |
| `bg_alt` | Raised surfaces: inputs, sidebars, popups | `#373b41` |
| `fg` | Main text | `#dcdcdc` |
| `fg_dim` | Secondary text, placeholders | `#8f8f99` |
| `accent` | Bar, focused window, selection | `#7b5cff` |
| `accent_hover` | Accent under the mouse | `#6a4ee0` |
| `accent_active` | Focused workspace, pressed | `#663399` |
| `accent_fg` | Text on any accent color | `#ffffff` |
| `urgent` | Errors, urgent windows | `#f14c4c` |
| `warn` | Warnings | `#e5e510` |
| `ok` | Success | `#0dbc79` |
| `border_active` | Focused window border | `#7b5cff` |
| `border_inactive` | Other window borders | `#595959` |
| `color0` .. `color15` | Terminal colors (black, red, green, yellow, blue, magenta, cyan, white, then the bright set) | from the old Alacritty theme |

Rules (checked on every apply; a bad palette changes nothing):

- Every key above is required, except `icon_folders`. Extra keys are allowed (a custom adapter may use them).
- Colors are `#rrggbb`. Templates add transparency where an app needs it.
- Font names use letters, digits, spaces, `.`, `_` and `-` only.
- `wallpaper` is a file name (no folders). It is looked up in the theme's own folder, then in `wallpapers/`.

### Where themes come from

1. `${XDG_CONFIG_HOME:-$HOME/.config}/level-up/themes/<name>/` - your own themes. A theme here wins over a shipped one with the same name.
2. `themes/<name>/` in the Level-Up folder - the shipped themes: `level-up` (the original), `midnight`, `nord`, `gruvbox`, `everforest`, `catppuccin-mocha`, `rose-pine` (dark), `daylight` and `solarized-light` (light). The six named after well-known color schemes use those schemes' colors (credits: `licenses/themes.txt`).

## Templates

Each app has a folder `theme-manager/adapters/<app>/` with:

- one or more `<file>.tmpl` templates. Each renders to `~/.config/level-up/theme/<file>` (the name without `.tmpl`). File names must be unique across adapters.
- `reload.sh`: tells the running app to use the new file (see below).

Placeholders:

| Placeholder | Gives | Use for |
|---|---|---|
| `{{key}}` | the value as written, colors as `#rrggbb` | most apps |
| `{{key.hex}}` | a color without `#`: `1d1d20` | Fuzzel, swaylock (add `ff` etc. for alpha) |
| `{{key.rgb}}` | a color as `29, 29, 32` | CSS `rgba({{bg.rgb}}, 0.9)` |

The renderer also adds these keys:

| Key | Value |
|---|---|
| `theme` | The theme's folder name, e.g. `level-up` |
| `wallpaper_file` | Full path of the wallpaper image, or empty for a solid color |
| `sway_wallpaper` | Arguments for Sway's `output * bg`: `"<path>" fill` or `#rrggbb solid_color` |
| `swaylock_wallpaper` | A full swaylock line: `image=<path>` or `color=rrggbb` |
| `gtk_theme` | `Adwaita-dark` or `Adwaita` |
| `gtk_adwaita_css` | The built-in GTK 3 stylesheet to start from: `gtk-contained-dark.css` or `gtk-contained.css` |
| `icon_base` | The Papirus variant the icons start from: `Papirus-Dark` or `Papirus-Light` (from `gtk_scheme`) |
| `icon_folders` | Added when the palette has none: the Papirus folder color nearest `accent` |

An unknown placeholder is an error, so templates and palettes can't drift apart.

## Output

`${XDG_CONFIG_HOME:-$HOME/.config}/level-up/theme/` holds only generated files:

| File | App | How the app uses it | How it reloads |
|---|---|---|---|
| `sway.conf` | Sway | `include` in the Sway config | `swaymsg reload` |
| `waybar.css` | Waybar | `@import` at the top of `style.css` | `SIGUSR2` |
| `fuzzel.ini` | Fuzzel | `include=` in `fuzzel.ini` | next launch |
| `swaylock.conf` | swaylock | `swaylock -C <file>` | next lock |
| `mako.conf` | Mako | `include=` at the top of the Mako config | `makoctl reload` |
| `gtk3.css`, `gtk4.css` | GTK 3 (Thunar), GTK 4 | GTK 3: a theme slot (below). GTK 4: `@import` in `gtk-4.0/gtk.css` | gsettings |
| `alacritty.toml` | Alacritty | `general.import` | Alacritty watches the file |
| `btop.theme` | btop | linked as `btop/themes/level-up.theme`, `color_theme = "level-up"` | `SIGUSR2` |
| `icons.conf` | GTK, Fuzzel | records the icon theme: Papirus-Dark or Papirus-Light, and the folder color. The reload step builds the icon theme from it (below) | gsettings |
| `palette.conf` | anything else | read as data (Fastfetch, the screen picker, the settings app) | - |

`palette.conf` here is the resolved palette: every key, including the added ones, one per line, sorted.

### GTK

- `gsettings` `color-scheme` is set to `prefer-dark` or `prefer-light` (GTK 4 and libadwaita apps follow it live).
- GTK 3 only reloads its theme when the theme *name* changes. So the theme manager keeps two theme folders, `Level-Up-A` and `Level-Up-B` in `${XDG_DATA_HOME:-$HOME/.local/share}/themes/`. Both point at `gtk3.css`, and each apply switches `gtk-theme` to the other one. Running GTK 3 apps such as Thunar then redraw with the new colors.
- `gtk3.css` starts from GTK's built-in Adwaita (dark or light) and recolors the main surfaces and the selection. It is a light touch, not a full theme. Every rule also covers `:backdrop` (a window without focus), or Adwaita's own backdrop colors would win.
- `gtk4.css` sets the libadwaita colors. GTK 4 reads it when an app starts.

### Icons

The icons are **Papirus** (Fedora's `papirus-icon-theme`, `-dark` and `-light`), with the folders in the theme's color. Papirus ships every folder icon in 25 colors, and its own `folder.svg` is a link to `folder-blue.svg`. The icons step (`adapters/icons/reload.sh`) builds a small icon theme in `${XDG_DATA_HOME:-$HOME/.local/share}/icons/`: an `index.theme` that inherits Papirus-Dark (or Papirus-Light for a light theme), and for each of Papirus's blue folder links, a link with the same name to the theme's color. Nothing is copied and nothing needs root. It takes about a second (one `find` over Papirus's 26,000 place icons, one `awk` to match them, the links made in parallel), and nothing is rebuilt when the current icon theme already has the same base and color (a `.level-up-stamp` file in it).

Like the GTK theme, it alternates between two names, `Level-Up-A` and `Level-Up-B`, because GTK only reloads icons when the icon theme's name changes; `gsettings` `icon-theme` is switched to the new one. `icons/Level-Up` links to the current one; Fuzzel uses that name (`icon-theme=Level-Up`).

## Applying a theme

`level-up-theme apply <name>`:

1. Reads and checks the palette. Any error stops here; nothing changes.
2. Renders every template into a temporary folder next to the output folder.
3. Checks the result: no placeholder left, and `sway -C` accepts `sway.conf` (when Sway is installed). Sway 1.12 opens a seat even for `-C`, so the check runs Sway with the headless backend, which needs no screen or seat.
4. Moves each changed file into place with `mv` (an atomic rename). `palette.conf` goes last. Files that did not change are left alone, so applying the same theme twice changes nothing.
5. Runs each adapter's `reload.sh`.

Why files are swapped one by one, not the whole folder: Alacritty watches the folder its file is in. Replacing the folder would stop Alacritty's live reload. Each file is still replaced in one step, so no app ever reads a half-written file, and reloads only start once every file is in place.

Only one apply runs at a time (`flock`).

### Reload hooks

`reload.sh` runs with `bash`, after all files are in place, with a 15-second limit. It gets:

- `LU_THEME` (folder name) and `LU_THEME_DIR` (the output folder).
- Every palette key as `LU_<KEY>` in capitals, e.g. `LU_GTK_SCHEME`, `LU_ACCENT`.

It prints one short line (`reloaded`, `not running`, ...) and exits 0 when the app is not running. A non-zero exit is reported as a failed reload.

When Sway's socket is not in `SWAYSOCK` (for example over SSH), the Sway hook uses the newest socket of the current user whose Sway process is still alive (the PID is in the socket name).

## Command

```text
level-up-theme apply [--no-reload] <name>   Apply a theme and reload running apps
level-up-theme list                         List themes; * marks the current one
level-up-theme current                      Print the current theme's name
level-up-theme wallpaper <image|#rrggbb|default>     Your own desktop wallpaper (kept across themes)
level-up-theme lockscreen <image|#rrggbb|wallpaper>  Your own lock screen (default: the wallpaper)
level-up-theme backgrounds                  Show the wallpaper and lock screen in use
level-up-theme help
```

Exit codes: `0` done; `1` error, nothing changed; `2` theme applied, but at least one running app failed to reload.

### Your own wallpaper and lock screen

- `level-up-theme wallpaper <image>` copies a PNG or JPEG (checked by its first bytes, up to 64 MB) into `${XDG_CONFIG_HOME:-$HOME/.config}/level-up/backgrounds/` as `wallpaper-<hash>.png|jpg`, records it in `backgrounds.conf` there, and applies the current theme again. `lockscreen <image>` does the same for the lock screen. A color (`#rrggbb`) works too.
- `wallpaper default` goes back to the theme's wallpaper; `lockscreen wallpaper` makes the lock screen show the wallpaper again (the default).
- Your choice stays when you change the theme: it wins over the palette's `wallpaper`. The lock screen shows the wallpaper (yours or the theme's) unless you chose one for it. `sway_wallpaper`, `swaylock_wallpaper` and `wallpaper_file` show what is used.
- Copies are kept so the picture survives when you move or delete the original; images no longer chosen are removed. If a copy goes missing, the theme's wallpaper is used and the apply still works.
- `--no-reload` works as with `apply`. Thunar's right-click **Set as Wallpaper** / **Set as Lock Screen** and Level-Up Settings, Appearance, use these commands.

Environment:

- `LEVEL_UP_ROOT`: the Level-Up folder. Default: found from the script's own location (it follows a `~/.local/bin` link).
- `XDG_CONFIG_HOME`, `XDG_DATA_HOME`, `XDG_RUNTIME_DIR`: used as usual.

## Wiring an app (done by the installer)

The base configs (Milestone M2/M3) add one line each. All paths are relative to the app's config or use `~`, so they work for any user.

| App | Line in the app's config |
|---|---|
| Sway `~/.config/sway/config` | `include ../level-up/theme/sway.conf` (first line, before anything that uses the colors) |
| Waybar `~/.config/waybar/style.css` | `@import "../level-up/theme/waybar.css";` (first line) |
| Fuzzel `~/.config/fuzzel/fuzzel.ini` | `include=~/.config/level-up/theme/fuzzel.ini` (first line) |
| swaylock | `swaylock -f -C ~/.config/level-up/theme/swaylock.conf` in the lock command |
| Mako `~/.config/mako/config` | `include=~/.config/level-up/theme/mako.conf` (first line) |
| GTK 4 `~/.config/gtk-4.0/gtk.css` | `@import url("../level-up/theme/gtk4.css");` |
| Alacritty `~/.config/alacritty/alacritty.toml` | `[general]` `import = ["~/.config/level-up/theme/alacritty.toml"]` |
| btop | link `~/.config/btop/themes/level-up.theme` to `../../level-up/theme/btop.theme`, and set `color_theme = "level-up"` in `btop.conf` |

The base configs must not set colors or fonts themselves, or they would override the theme. Layout (gaps, sizes, padding, positions) stays in the base configs.

## Tested

Tests live in `tests/theme-manager/` and run in the test VM only (`tests/theme-manager/run-in-vm.sh`; see its README).

- **Unit tests** (`run.sh`, 70 checks): golden files for each of the nine themes, the icon theme (folder links and chained links, both slots, nothing rebuilt when unchanged, no Papirus, the color from the palette or the accent), your own wallpaper and lock screen (copies, colors, back to the defaults, refused files, a deleted copy), bad palettes are refused with nothing changed, applying twice changes nothing, switching away and back gives the same files, `list` and `current`, user themes win, unknown placeholders, `sway -C`, `fuzzel --check-config`, reload hooks and their exit codes, no hard-coded home paths or user names, ShellCheck.
- **Live test** (`live.sh`, 37 checks): a headless Sway session (Fedora Server 45 VM, snapshot `m1-apps`) with Waybar, Mako, two Alacritty windows (one running btop), Thunar, Fuzzel and swaylock. It applies `level-up`, then `daylight` while everything runs, and checks screen pixels against each palette and that no app restarted. Also run for level-up → midnight, midnight → daylight and daylight → level-up.

What each app does on `apply`, as seen in the VM:

| App | Changes |
|---|---|
| Sway (borders, titles, wallpaper), Waybar, Mako, Alacritty, btop, Thunar | Live, same process |
| Fuzzel, swaylock | The next time they open |
| GTK 4 / libadwaita apps | The next time they start (no GTK 4 app is part of M1, so this is not checked yet) |

Not checked in the VM (needs real hardware): more than one real monitor, HiDPI scaling.

## Adding an app

1. Make `theme-manager/adapters/<app>/<file>.tmpl` using only palette keys.
2. Add `reload.sh`: reload the running app, print one line, exit 0 when the app is not running.
3. Add the wiring line to the table above, and to the installer.
4. Run `tests/theme-manager/run.sh --update-golden`, check the new golden files by eye, then run the tests.
