// Keyboard shortcuts: read Sway's bindings, give them plain names, write your changes
// as sway-keys.conf (unbindsym the old key, bindsym the new one). No GTK here.
import Gio from 'gi://Gio';
import GLib from 'gi://GLib';
import * as sway from './sway.js';
import * as store from './store.js';

const LABELS = [
    [/^exec \$term$/, 'Terminal'],
    [/^exec \$menu$/, 'App launcher'],
    [/^exec \$browser$/, 'Web browser'],
    [/^exec \$files$/, 'Files'],
    [/^exec \$editor$/, 'Text editor'],
    [/^exec \$term -e btop$/, 'System monitor'],
    [/^exec level-up-windows$/, 'Switch windows'],
    [/^exec level-up-settings$/, 'Settings'],
    [/^exec level-up-screenshot screen$/, 'Screenshot of the screen'],
    [/^exec level-up-screenshot area$/, 'Screenshot of an area'],
    [/^kill$/, 'Close window'],
    [/^floating toggle$/, 'Float or tile window'],
    [/^fullscreen toggle$/, 'Full screen'],
    [/^layout toggle split$/, 'Split sideways or down'],
    [/^focus (left|right|up|down)$/, m => `Focus the window ${m[1] === 'up' ? 'above' : m[1] === 'down' ? 'below' : `on the ${m[1]}`}`],
    [/^move (left|right|up|down)$/, m => `Move window ${m[1]}`],
    [/^mode "resize"$/, 'Resize with the arrow keys'],
    [/^workspace number (\d+)$/, m => `Go to workspace ${m[1]}`],
    [/^move container to workspace number (\d+)$/, m => `Move window to workspace ${m[1]}`],
    [/^scratchpad show$/, 'Show the scratchpad'],
    [/^move scratchpad$/, 'Move window to the scratchpad'],
    [/^exec \$lock$/, 'Lock the screen'],
    [/^exec level-up-power-menu$/, 'Power menu'],
    [/^reload$/, 'Reload Sway'],
    [/^exec swaynag .*swaymsg exit/, 'Log out'],
    [/^exec makoctl dismiss$/, 'Dismiss notification'],
    [/^exec makoctl restore$/, 'Bring back notification'],
    [/^exec \$term -e nvim (\S+)$/, m => `Edit ${m[1].replace(/^~\/\.config\//, '')}`],
    [/XF86AudioRaiseVolume|set-volume .* 5%\+$/, 'Volume up'],
    [/set-volume .* 5%-$/, 'Volume down'],
    [/set-mute @DEFAULT_AUDIO_SINK@/, 'Mute'],
    [/set-mute @DEFAULT_AUDIO_SOURCE@/, 'Mute the microphone'],
    [/brightnessctl .* 5%\+/, 'Brightness up'],
    [/brightnessctl .* 5%-/, 'Brightness down'],
    [/^exec playerctl next$/, 'Next track'],
    [/^exec playerctl previous$/, 'Previous track'],
    [/^exec playerctl play-pause$/, 'Play or pause'],
];

export function label(command) {
    for (const [re, l] of LABELS) {
        const m = re.exec(command);
        if (m) return typeof l === 'function' ? l(m) : l;
    }
    return command;
}

// The bindsym lines of a Sway file, outside `mode { }` blocks, grouped by "### " headings.
// Mouse-button bindings are left out unless <withMouse>.
export function parse(text, withMouse = false) {
    const out = [];
    let section = '';
    let depth = 0;
    for (const raw of text.split('\n')) {
        const line = raw.trim();
        const h = /^###\s+(.*)$/.exec(line);
        if (h) section = h[1].replace(/\s*\(.*\)\s*$/, '');
        if (depth === 0) {
            const m = /^bindsym\s+((?:--\S+\s+)*)(\S+)\s+(.+)$/.exec(line);
            if (m && (withMouse || !/button\d/i.test(m[2]))) {
                out.push({section, flags: m[1].trim().split(/\s+/).filter(Boolean), combo: m[2], command: m[3].trim()});
            }
        }
        if (!line.startsWith('#')) depth += (line.match(/{/g) ?? []).length - (line.match(/}/g) ?? []).length;
    }
    return out;
}

// The value of "set $mod ..." (Level-Up: Mod4, the Super key).
export function modValue(configText) {
    return /^\s*set\s+\$mod\s+(\S+)/m.exec(configText ?? '')?.[1] ?? 'Mod4';
}

const MOD_ALIASES = {super: 'mod4', mod4: 'mod4', alt: 'mod1', mod1: 'mod1', ctrl: 'ctrl', control: 'ctrl', shift: 'shift'};

// A key as one comparable string: modifiers sorted, all lower case, $mod resolved.
export function norm(combo, mod = 'Mod4') {
    const parts = combo.split('+').map(p => (p === '$mod' ? mod : p).toLowerCase());
    const key = parts.pop();
    const mods = parts.map(p => MOD_ALIASES[p] ?? p).sort();
    return [...mods, key].join('+');
}

// Sway's key name from what you pressed: {key, super, ctrl, alt, shift}.
export function comboFrom(k, mod = 'Mod4') {
    const parts = [];
    if (k.super) parts.push(mod === 'Mod4' ? '$mod' : 'Mod4');
    if (k.ctrl) parts.push('Ctrl');
    if (k.alt) parts.push(mod === 'Mod1' ? '$mod' : 'Alt');
    if (k.shift) parts.push('Shift');
    return [...parts, k.key].join('+');
}

// Is this a key you may bind? A lone letter or Enter would break typing.
export function bindable(combo) {
    const parts = combo.split('+');
    const key = parts[parts.length - 1];
    if (/^(Shift|Control|Ctrl|Alt|Super|Meta|Hyper)_[LR]$|^ISO_|^Caps_Lock$/.test(key)) return false;
    const mods = parts.slice(0, -1).filter(p => p.toLowerCase() !== 'shift');
    return mods.length > 0 || /^(F\d+|Print|XF86\w+|Pause|Scroll_Lock)$/.test(key);
}

const PRETTY = {$mod: 'Super', Mod4: 'Super', Mod1: 'Alt', Ctrl: 'Ctrl', Control: 'Ctrl', Return: 'Enter', Escape: 'Esc', Print: 'Print Screen'};
export function pretty(combo) {
    return combo.split('+').map(p => PRETTY[p] ?? (p.length === 1 ? p.toUpperCase() : p)).join('+');
}

// GTK accelerator text (for Gtk.ShortcutLabel).
export function accel(combo, mod = 'Mod4') {
    const parts = combo.split('+').map(p => (p === '$mod' ? mod : p));
    const key = parts.pop();
    const map = {mod4: '<Super>', super: '<Super>', mod1: '<Alt>', alt: '<Alt>', ctrl: '<Control>', control: '<Control>', shift: '<Shift>'};
    return parts.map(p => map[p.toLowerCase()] ?? '').join('') + key;
}

// Every binding with its key now (after your changes).
export function effective(bindings, keys, mod) {
    const changes = new Map(Object.entries(keys).map(([o, n]) => [norm(o, mod), n]));
    return bindings.map(b => {
        const now = changes.get(norm(b.combo, mod));
        return {...b, label: label(b.command), now: now ?? b.combo, changed: now !== undefined};
    });
}

// What already uses <combo>, apart from <target>: {binding} or {file}, else null.
export function clash(bindings, keys, others, target, combo, mod) {
    const n = norm(combo, mod);
    for (const b of effective(bindings, keys, mod)) {
        if (b.combo !== target.combo && norm(b.now, mod) === n) return {binding: b};
    }
    for (const o of others) {
        if (norm(o.combo, mod) === n) return {file: o.file};
    }
    return null;
}

// Give <target> the key <combo>. With <swap>, the binding that had <combo> gets
// <target>'s old key. Returns the new changes map (original key -> new key).
export function setKey(bindings, keys, target, combo, mod, swap = null) {
    const k = {...keys};
    const old = effective(bindings, keys, mod).find(b => b.combo === target.combo)?.now ?? target.combo;
    k[target.combo] = combo;
    if (swap) k[swap.combo] = old;
    for (const o of Object.keys(k)) {
        if (norm(o, mod) === norm(k[o], mod)) delete k[o];
    }
    return k;
}

// sway-keys.conf. Changes whose original key is gone are dropped (unbindsym of a
// missing key is a Sway config error). Returns {text, dropped}.
export function keysConfig(bindings, keys, mod) {
    const byKey = new Map(bindings.map(b => [norm(b.combo, mod), b]));
    const un = [];
    const bind = [];
    const dropped = [];
    for (const [o, n] of Object.entries(keys)) {
        const b = byKey.get(norm(o, mod));
        if (!b) {
            dropped.push(o);
            continue;
        }
        const f = b.flags.length ? `${b.flags.join(' ')} ` : '';
        un.push(`unbindsym ${f}${b.combo}`);
        bind.push(`bindsym ${f}${n} ${b.command}`);
    }
    const text = store.header('Change keys there (Keyboard shortcuts); your own keys go in ~/.config/sway/config.d/.') +
        [...un, ...bind].map(l => `${l}\n`).join('');
    return {text, dropped};
}

// --------------------------------------------------------------- files (live)

const CONF = GLib.build_filenamev([GLib.get_user_config_dir(), 'sway']);

function filesIn(dir) {
    const out = [];
    try {
        const en = Gio.File.new_for_path(dir).enumerate_children('standard::name,standard::type', 0, null);
        for (let i = en.next_file(null); i; i = en.next_file(null)) {
            if (i.get_file_type() === Gio.FileType.REGULAR) out.push(GLib.build_filenamev([dir, i.get_name()]));
        }
    } catch {
        // no folder
    }
    return out.sort();
}

// {bindings, others, mod}: Level-Up's bindings, and keys bound in other Sway files.
export function read() {
    const main = store.readText(GLib.build_filenamev([CONF, 'config'])) ?? '';
    const mod = modValue(main);
    const bindings = parse(store.readText(GLib.build_filenamev([CONF, 'keybindings.conf'])) ?? '');
    const others = [];
    const files = [GLib.build_filenamev([CONF, 'config']), ...filesIn('/etc/sway/config.d'),
        ...filesIn(GLib.build_filenamev([CONF, 'config.d']))];
    for (const f of files) {
        for (const b of parse(store.readText(f) ?? '', true)) others.push({combo: b.combo, file: f});
    }
    return {bindings, others, mod};
}

// Write sway-keys.conf from settings.keys and reload Sway. Returns {ok, error, dropped}.
export function apply(settings, reload = true) {
    const {bindings, mod} = read();
    const {text, dropped} = keysConfig(bindings, settings.keys, mod);
    for (const d of dropped) delete settings.keys[d];
    store.save(settings);
    store.writeText('sway-keys.conf', text);
    if (!reload) return {ok: true, dropped};
    return {...sway.swaymsg('reload'), dropped};
}
