// Talk to Sway and run small commands. No GTK here.
import Gio from 'gi://Gio';
import GLib from 'gi://GLib';

// The repo's bin/ folder (level-up-mirror lives there).
export const BIN_DIR = GLib.build_filenamev([
    GLib.path_get_dirname(GLib.path_get_dirname(GLib.path_get_dirname(
        GLib.filename_from_uri(import.meta.url)[0]))), 'bin']);

// Run argv, wait, return {ok, out, err}. A missing program is {ok: false}.
export function run(argv) {
    try {
        const p = Gio.Subprocess.new(argv,
            Gio.SubprocessFlags.STDOUT_PIPE | Gio.SubprocessFlags.STDERR_PIPE);
        const [, out, err] = p.communicate_utf8(null, null);
        return {ok: p.get_successful(), out: out ?? '', err: err ?? ''};
    } catch (e) {
        return {ok: false, out: '', err: e.message};
    }
}

// One or more Sway commands (joined with ";"). Returns {ok, error}.
export function swaymsg(...commands) {
    const r = run(['swaymsg', '--', commands.join('; ')]);
    let error = r.ok ? '' : (r.err || r.out).trim();
    try {
        for (const res of JSON.parse(r.out)) {
            if (!res.success) error = res.error || 'Sway refused the command';
        }
    } catch {
        // no JSON: keep what swaymsg said
    }
    return {ok: r.ok && !error, error};
}

function query(type) {
    const r = run(['swaymsg', '-r', '-t', type]);
    if (!r.ok) throw new Error(`swaymsg -t ${type}: ${(r.err || r.out).trim() || 'is Sway running?'}`);
    return JSON.parse(r.out);
}

export const getOutputs = () => query('get_outputs');
export const getWorkspaces = () => query('get_workspaces');

// level-up-mirror start <src> <dst> | stop | status
export function mirror(...args) {
    return run([GLib.build_filenamev([BIN_DIR, 'level-up-mirror']), ...args]);
}
