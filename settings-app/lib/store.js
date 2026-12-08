// The app's folder, ~/.config/level-up/settings/: settings.json (your choices) and
// the files made from it. Nothing outside this folder is ever written.
import Gio from 'gi://Gio';
import GLib from 'gi://GLib';

export const DIR = GLib.build_filenamev([GLib.get_user_config_dir(), 'level-up', 'settings']);

export function path(name) {
    return GLib.build_filenamev([DIR, name]);
}

// The first lines of every file the app writes. <how> says where to change it.
export function header(how) {
    return '# Written by Level-Up Settings (Super+I). Changes made here are replaced.\n' +
        `# ${how}\n`;
}

export function defaults() {
    return {
        version: 1,
        displays: {},       // profile name -> {outputs: [...], mirror: {source, target} | null}
        workspaces: {},     // "1" -> output name
        keys: {},           // original key -> new key
        idle: {lock: 300, off: 600},
    };
}

export function readText(file) {
    try {
        const [, bytes] = GLib.file_get_contents(file);
        return new TextDecoder().decode(bytes);
    } catch {
        return null;
    }
}

// Write <text> to <name> in the folder in one step (temporary file, then rename).
export function writeText(name, text) {
    GLib.mkdir_with_parents(DIR, 0o755);
    Gio.File.new_for_path(path(name)).replace_contents(new TextEncoder().encode(text),
        null, false, Gio.FileCreateFlags.REPLACE_DESTINATION, null);
}

export function load() {
    const s = defaults();
    const text = readText(path('settings.json'));
    if (text) {
        try {
            const saved = JSON.parse(text);
            for (const k of Object.keys(s)) {
                if (saved[k] !== undefined) s[k] = saved[k];
            }
        } catch (e) {
            logError(e, 'settings.json is not valid JSON; starting from the defaults');
        }
    }
    return s;
}

export function save(s) {
    writeText('settings.json', `${JSON.stringify(s, null, 2)}\n`);
}
