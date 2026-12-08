// Automatic updates and backups (M5, docs/maintenance.md). The state comes from
// "level-up-maintenance status" (no password); changes run it through pkexec, so
// polkit asks for the password.
import Gio from 'gi://Gio';
import GLib from 'gi://GLib';

export const HELPER = '/usr/local/bin/level-up-maintenance';
const F = Gio.SubprocessFlags;

// {available, error, updates: {...}, backup: {...}} (the helper's JSON).
export function state() {
    try {
        const p = Gio.Subprocess.new([HELPER, 'status'], F.STDOUT_PIPE | F.STDERR_PIPE);
        const [, out, err] = p.communicate_utf8(null, null);
        if (!p.get_successful()) throw new Error(err.trim() || `exit ${p.get_exit_status()}`);
        return {available: true, error: '', ...JSON.parse(out)};
    } catch (e) {
        return {available: false, error: e.message, updates: {}, backup: {}};
    }
}

// What a pkexec run means, as one line: pkexec says 126 when the password
// window was closed and 127 when polkit refused.
export function outcome(status, output) {
    if (status === 0) return {ok: true, message: lastLine(output) || 'Done'};
    if (status === 126) return {ok: false, message: 'Cancelled: no password given'};
    if (status === 127) return {ok: false, message: 'Not allowed (polkit)'};
    return {ok: false, message: lastLine(output).replace(/^level-up-maintenance: /, '') || `Failed (${status})`};
}

const lastLine = t => (t ?? '').trim().split('\n').filter(l => l.trim()).pop() ?? '';

function spawn(args) {
    return Gio.Subprocess.new(['pkexec', HELPER, ...args], F.STDOUT_PIPE | F.STDERR_MERGE);
}

// Run a change; done({ok, message}) when it ends (the password window can take a while).
export function run(args, done) {
    const p = spawn(args);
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

export function runSync(args) {
    const p = spawn(args);
    const [, out] = p.communicate_utf8(null, null);
    return outcome(p.get_exit_status(), out);
}

// ---------------------------------------------------------------- text for the window

// "today at 14:05", "yesterday at 06:12", "tomorrow at 00:40", "3 Dec at 06:12".
export function when(t, now = Math.floor(Date.now() / 1000)) {
    if (t === null || t === undefined) return 'never';
    const d = GLib.DateTime.new_from_unix_local(t);
    const n = GLib.DateTime.new_from_unix_local(now);
    const midnight = x => GLib.DateTime.new_local(x.get_year(), x.get_month(), x.get_day_of_month(), 0, 0, 0).to_unix();
    const diff = Math.round((midnight(d) - midnight(n)) / 86400);
    const hm = d.format('%H:%M');
    if (diff === 0) return `today at ${hm}`;
    if (diff === -1) return `yesterday at ${hm}`;
    if (diff === 1) return `tomorrow at ${hm}`;
    return `${d.format('%-d %b')} at ${hm}`;
}

// "123.4 MB" (GLib puts a no-break space before the unit; a plain one here).
export const size = bytes => GLib.format_size(bytes ?? 0).replace(/\s/g, ' ');

export function updatesText(u, now) {
    if (!u.installed) return 'Not installed: run the Level-Up installer again.';
    if (u.running) return 'Checking for updates now…';
    if (!u.enabled) return 'Off: install updates yourself (sudo dnf upgrade).';
    let t = `Next check ${when(u.next, now)}.`;
    if (u.last) {
        t = `Last check ${when(u.last, now)}` +
            (u.result === 'success' ? '' : u.result ? ' (failed: journalctl -u dnf5-automatic)' : '') +
            `. ${t}`;
    }
    return t;
}

// {text, ok} for the "Last backup" row.
export function lastBackupText(b, now) {
    if (b.running) return {text: 'Backing up now…', ok: true};
    const l = b.last;
    if (!l) return {text: 'No backup yet', ok: true};
    const at = when(l.time, now);
    if (l.result === 'failed') return {text: `Failed ${at}: ${l.message}`, ok: false};
    let t = `${at}: ${(l.total_files ?? 0).toLocaleString('en-US')} files, ${size(l.data_added)} new`;
    if (l.snapshots) t += `; ${l.snapshots} kept`;
    if (l.result === 'warning') return {text: `${t}. ${l.message}`, ok: false};
    return {text: t, ok: true};
}

export function backupSwitchText(b, now) {
    if (!b.installed) return 'Not installed: run the Level-Up installer again.';
    if (!b.enabled) return 'Off. /home and /etc, encrypted; only changes are stored.';
    return `Next backup ${when(b.next, now)}.`;
}

export const folderText = b => b.folder ?? `${b.default_folder} (not chosen yet)`;
