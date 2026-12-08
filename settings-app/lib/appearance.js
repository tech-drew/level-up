// Appearance: the theme, the wallpaper and the lock screen. The work is done by
// level-up-theme (docs/theme-manager.md); this file reads its files and runs it.
// No GTK here.
import Gio from 'gi://Gio';
import GLib from 'gi://GLib';

// The Level-Up folder (settings-app/lib/ is two levels down).
export const ROOT = GLib.path_get_dirname(GLib.path_get_dirname(GLib.path_get_dirname(
    GLib.filename_from_uri(import.meta.url)[0])));
export const CLI = GLib.build_filenamev([ROOT, 'theme-manager', 'bin', 'level-up-theme']);

const CONFIG = () => GLib.build_filenamev([GLib.get_user_config_dir(), 'level-up']);
const RE_ID = /^[a-z0-9][a-z0-9_-]*$/;
const RE_COLOR = /^#[0-9a-fA-F]{6}$/;
// The palette colors a theme card shows.
export const CARD_KEYS = ['bg', 'bg_alt', 'fg', 'fg_dim', 'accent', 'accent_fg', 'accent_active',
    'border_active', 'border_inactive', 'urgent', 'warn', 'ok'];

function readText(file) {
    try {
        return new TextDecoder().decode(GLib.file_get_contents(file)[1]);
    } catch {
        return null;
    }
}

// key=value lines into an object. Comments and blank lines are skipped; the
// first value of a key wins (the theme manager refuses repeats anyway).
export function parseConf(text) {
    const out = {};
    for (const raw of (text ?? '').split('\n')) {
        const line = raw.replace(/\r$/, '');
        const m = /^([a-z][a-z0-9_]*)=(.*)$/.exec(line);
        if (m && !(m[1] in out)) out[m[1]] = m[2].trimEnd();
    }
    return out;
}

function listDir(dir) {
    const names = [];
    try {
        const en = Gio.File.new_for_path(dir).enumerate_children('standard::name,standard::type',
            Gio.FileQueryInfoFlags.NONE, null);
        for (let info = en.next_file(null); info; info = en.next_file(null)) {
            if (info.get_file_type() === Gio.FileType.DIRECTORY) names.push(info.get_name());
        }
    } catch {
        // no such folder: no themes there
    }
    return names;
}

// The themes: [{id, name, scheme, colors, yours}]. Your own themes
// (~/.config/level-up/themes) win over shipped ones with the same id. Level-Up
// comes first, then dark themes, then light ones, each by name. A theme whose
// palette lacks a card color is left out (the theme manager would refuse it).
export function themes({user = GLib.build_filenamev([CONFIG(), 'themes']),
    shipped = GLib.build_filenamev([ROOT, 'themes'])} = {}) {
    const found = new Map();
    for (const [dir, yours] of [[user, true], [shipped, false]]) {
        for (const id of listDir(dir)) {
            if (!RE_ID.test(id) || found.has(id)) continue;
            const p = parseConf(readText(GLib.build_filenamev([dir, id, 'palette.conf'])));
            if (!p.name || !CARD_KEYS.every(k => RE_COLOR.test(p[k] ?? ''))) continue;
            const colors = Object.fromEntries(CARD_KEYS.map(k => [k, p[k].toLowerCase()]));
            found.set(id, {id, name: p.name, scheme: p.gtk_scheme === 'light' ? 'light' : 'dark', colors, yours});
        }
    }
    const rank = t => (t.id === 'level-up' ? 0 : t.scheme === 'dark' ? 1 : 2);
    return [...found.values()].sort((a, b) => rank(a) - rank(b) || a.name.localeCompare(b.name));
}

// One background as shown: {own, file, color}. <own> says you chose it.
function background(own, line, prefix) {
    // line: swaylock's "image=PATH" / "color=RRGGBB", or Sway's "\"PATH\" fill" / "#RRGGBB solid_color"
    if (prefix === 'swaylock') {
        if (line.startsWith('image=')) return {own, file: line.slice(6), color: ''};
        if (line.startsWith('color=')) return {own, file: '', color: `#${line.slice(6)}`};
    } else {
        let m = /^"(.*)" fill$/.exec(line);
        if (m) return {own, file: m[1], color: ''};
        m = /^(#[0-9a-fA-F]{6}) solid_color$/.exec(line);
        if (m) return {own, file: '', color: m[1]};
    }
    return {own, file: '', color: ''};
}

// What is in use now: {theme, wallpaper: {own, file, color}, lockscreen: {...}}.
// Read from the theme manager's files; theme is '' before any theme is applied.
export function current(config = CONFIG()) {
    const p = parseConf(readText(GLib.build_filenamev([config, 'theme', 'palette.conf'])));
    const b = parseConf(readText(GLib.build_filenamev([config, 'backgrounds', 'backgrounds.conf'])));
    return {
        theme: p.theme ?? '',
        wallpaper: background(!!b.wallpaper, p.sway_wallpaper ?? '', 'sway'),
        lockscreen: background(!!b.lockscreen, p.swaylock_wallpaper ?? '', 'swaylock'),
    };
}

// What a level-up-theme run means, as {ok, message}. Exit 2: applied, but a
// running app did not reload.
export function outcome(status, output) {
    const lines = (output ?? '').split('\n').map(l => l.trim()).filter(Boolean);
    if (status === 0) return {ok: true, message: ''};
    if (status === 2) return {ok: true, message: 'Applied, but an app did not reload; log out and in again to see it everywhere'};
    const err = lines.filter(l => l.startsWith('level-up-theme: ')).pop() ?? lines.pop() ?? `failed (${status})`;
    return {ok: false, message: err.replace(/^level-up-theme: /, '')};
}

// Run level-up-theme <args>; done({ok, message}) when it ends.
export function run(args, done) {
    let p;
    try {
        p = Gio.Subprocess.new([CLI, ...args], Gio.SubprocessFlags.STDOUT_PIPE | Gio.SubprocessFlags.STDERR_MERGE);
    } catch (e) {
        done({ok: false, message: e.message});
        return;
    }
    p.communicate_utf8_async(null, null, (proc, res) => {
        let out = '';
        try {
            [, out] = proc.communicate_utf8_finish(res);
        } catch (e) {
            out = e.message;
        }
        done(outcome(proc.get_exit_status(), out));
    });
}

export const applyTheme = (id, done) => run(['apply', id], done);
// <value>: an image path, '#rrggbb', or null for the default (the theme's
// wallpaper; for the lock screen, the wallpaper).
export const setWallpaper = (value, done) => run(['wallpaper', value ?? 'default'], done);
export const setLockscreen = (value, done) => run(['lockscreen', value ?? 'wallpaper'], done);
