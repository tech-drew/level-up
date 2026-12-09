// Unit tests for the settings app's lib/ (no window, no Sway). Run from the repo:
//   gjs -m tests/settings-app/unit.js      (tests/installer/run.sh runs it)
// Prints "ok    <name>" or "FAIL  <name>: <why>" per test.
import Gio from 'gi://Gio';
import GLib from 'gi://GLib';
import System from 'system';

import * as ap from '../../settings-app/lib/appearance.js';
import * as d from '../../settings-app/lib/displays.js';
import * as idle from '../../settings-app/lib/idle.js';
import * as k from '../../settings-app/lib/keys.js';
import * as m from '../../settings-app/lib/maintenance.js';

const ROOT = GLib.path_get_dirname(GLib.path_get_dirname(GLib.path_get_dirname(
    GLib.filename_from_uri(import.meta.url)[0])));
const repoFile = p => new TextDecoder().decode(GLib.file_get_contents(`${ROOT}/${p}`)[1]);

let failed = 0;
let passed = 0;
function t(name, fn) {
    try {
        fn();
        passed++;
        print(`ok    ${name}`);
    } catch (e) {
        failed++;
        print(`FAIL  ${name}: ${e.message}`);
    }
}
function eq(got, want) {
    const [g, w] = [JSON.stringify(got), JSON.stringify(want)];
    if (g !== w) throw new Error(`got ${g}, want ${w}`);
}
function ok(cond, msg) {
    if (!cond) throw new Error(msg);
}

// Two screens like the test VM's (Sway's get_outputs, trimmed).
const mode = (width, height, refresh) => ({width, height, refresh});
const sample = () => d.fromSway([
    {name: 'Virtual-1', make: 'Red Hat, Inc.', model: 'QEMU Monitor', active: true, rect: {x: 0, y: 0},
        scale: 1, transform: 'normal', current_mode: mode(1280, 800, 60000),
        modes: [mode(1280, 800, 60000), mode(1024, 768, 60000)]},
    {name: 'Virtual-2', make: 'Red Hat, Inc.', model: 'QEMU Monitor', active: true, rect: {x: 1280, y: 0},
        scale: 2, transform: '90', current_mode: mode(2160, 3840, 50000), modes: [mode(2160, 3840, 50000)]},
]);

t('displays: Sway outputs become the model, logical size follows scale and rotation', () => {
    const [a, b] = sample();
    eq(d.logicalSize(a), {w: 1280, h: 800});
    eq([b.rotate, b.scale, b.title], [90, 2, 'Red Hat, Inc. QEMU Monitor']);
    eq(d.logicalSize(b), {w: 1920, h: 1080});
    b.mode = mode(1080, 1920, 60000);
    eq(d.logicalSize(b), {w: 960, h: 540});
});

t('displays: kanshi rotation is the reverse of Sway\'s (90 <-> 270)', () => {
    eq(d.ROTATIONS.map(d.kanshiTransform), ['normal', '270', '180', '90']);
    eq(d.ROTATIONS.map(d.swayTransform), ['normal', '90', '180', '270']);
});

t('displays: a screen dropped onto another snaps to the nearest edge', () => {
    const a = {x: 0, y: 0, w: 1280, h: 800};
    eq(d.snapRect({x: 1000, y: 30, w: 1920, h: 1080}, [a]), {x: 1280, y: 0});
    eq(d.snapRect({x: 100, y: 700, w: 1024, h: 768}, [a]), {x: 0, y: 800});
    eq(d.snapRect({x: 500, y: 700, w: 1024, h: 768}, [a]), {x: 500, y: 800});
    eq(d.snapRect({x: -1500, y: 400, w: 1024, h: 768}, [a]), {x: -1024, y: 400});
});

t('displays: drop and normalize put the left screen at 0,0, edge to edge', () => {
    const outs = sample();
    d.drop(outs, outs[1], -2000, 0);
    eq(outs.map(o => [o.x, o.y]), [[1920, 0], [0, 0]]);
    ok(d.touches(d.rectOf(outs[0]), d.rectOf(outs[1])), 'screens do not touch');
});

t('displays: rotating a screen keeps the others edge to edge', () => {
    const outs = sample();
    outs[1].rotate = 0;
    d.relayout(outs, outs[1]);
    outs[0].rotate = 90;
    d.relayout(outs, outs[0]);
    eq(outs.map(o => [o.x, o.y]), [[0, 0], [800, 0]]);
});

t('displays: kanshi profile text (positions, rotation, mode, mirror)', () => {
    const outs = sample();
    outs[0].mode = mode(1024, 768, 60000);
    const p = d.toProfile(outs, {source: 'Virtual-1', target: 'Virtual-2'});
    eq(d.kanshiProfile('x', p), 'profile x {\n' +
        '    output Virtual-1 enable mode 1024x768@60.000Hz position 0,0 scale 1 transform normal\n' +
        '    output Virtual-2 enable position 1280,0 scale 2 transform 270\n' +
        '    exec level-up-mirror start Virtual-1 Virtual-2\n}\n');
    outs[1].enable = false;
    const q = d.toProfile(outs, null);
    ok(d.kanshiProfile('x', q).includes('    output Virtual-2 disable\n    exec level-up-mirror stop\n'), 'disable/stop');
    eq(d.swayCommands(q), ['output Virtual-1 enable mode 1024x768@60.000Hz position 0 0 scale 1 transform normal',
        'output Virtual-2 disable']);
    eq(d.profileName(['Virtual-2', 'Virtual-1']), 'level-up_Virtual-1_Virtual-2');
    ok(d.kanshiConfig({b: q, a: p}).indexOf('profile a') < d.kanshiConfig({b: q, a: p}).indexOf('profile b'), 'sorted');
});

t('displays: odd screen names are refused (they go into kanshi and Sway commands)', () => {
    const outs = sample();
    outs[0].name = 'bad name;exec x';
    let threw = false;
    try {
        d.swayCommands(d.toProfile(outs, null));
    } catch {
        threw = true;
    }
    ok(threw, 'no error');
});

t('displays: workspaces per screen (text, list parsing)', () => {
    eq(d.workspacesConfig({10: 'B', 2: 'A'}).split('\n').filter(l => !l.startsWith('#')),
        ['workspace 2 output A', 'workspace 10 output B', '']);
    eq(d.parseWorkspaceList(' 1 2,3 2 '), ['1', '2', '3']);
    for (const bad of ['0', '11', 'x', '1.5']) {
        let threw = false;
        try {
            d.parseWorkspaceList(bad);
        } catch {
            threw = true;
        }
        ok(threw, `"${bad}" accepted`);
    }
    eq(d.parseMode('1920x1080@59.94Hz'), mode(1920, 1080, 59940));
});

const KB = repoFile('configs/sway/keybindings.conf');

t('keys: Level-Up\'s keybindings.conf is read (sections, no mode block, no mouse buttons)', () => {
    const b = k.parse(KB);
    ok(b.length > 60, `only ${b.length} bindings`);
    ok(!b.some(x => x.command.startsWith('resize ')), 'resize mode keys listed');
    ok(!b.some(x => /button/.test(x.combo)), 'mouse buttons listed');
    eq(b.find(x => x.combo === '$mod+t'), {section: 'Apps', flags: [], combo: '$mod+t', command: 'exec $term'});
    eq(b.find(x => x.combo === 'XF86AudioMute').flags, ['--locked']);
    eq(k.parse(KB, true).length - b.length, 2);
    eq(k.modValue(repoFile('configs/sway/config')), 'Mod4');
});

t('keys: every Level-Up key has a plain name', () => {
    const unnamed = k.parse(KB).filter(b => k.label(b.command) === b.command).map(b => b.command);
    eq(unnamed, []);
});

t('keys: key names compare the way Sway reads them', () => {
    eq(k.norm('$mod+Shift+s'), k.norm('Shift+Mod4+S'));
    ok(k.norm('$mod+s') !== k.norm('$mod+Shift+s'), 'Shift ignored');
    eq(k.norm('Ctrl+Alt+x'), k.norm('Control+Mod1+x'));
    eq(k.comboFrom({key: 'y', super: true, shift: true}), '$mod+Shift+y');
    eq(k.comboFrom({key: 'F5', ctrl: true, alt: true}), 'Ctrl+Alt+F5');
    eq([k.bindable('y'), k.bindable('Shift+y'), k.bindable('$mod+y'), k.bindable('F5'), k.bindable('Print'),
        k.bindable('$mod+Super_L')], [false, false, true, true, true, false]);
    eq(k.pretty('$mod+Shift+Return'), 'Super+Shift+Enter');
    eq(k.accel('$mod+Shift+y'), '<Super><Shift>y');
});

t('keys: a new key unbinds the old one and binds the new one', () => {
    const b = k.parse(KB);
    const term = b.find(x => x.combo === '$mod+t');
    eq(k.clash(b, {}, [], term, '$mod+y'), null);
    const keys = k.setKey(b, {}, term, '$mod+y');
    eq(keys, {'$mod+t': '$mod+y'});
    const lines = k.keysConfig(b, keys).text.split('\n').filter(l => l && !l.startsWith('#'));
    eq(lines, ['unbindsym $mod+t', 'bindsym $mod+y exec $term']);
    eq(k.effective(b, keys).find(x => x.combo === '$mod+t').now, '$mod+y');
    eq(k.setKey(b, keys, term, '$mod+t'), {});
});

t('keys: a taken key is a clash; swapping gives the other binding the old key', () => {
    const b = k.parse(KB);
    const term = b.find(x => x.combo === '$mod+t');
    const c = k.clash(b, {}, [], term, '$mod+b');
    eq(c.binding.label, 'Web browser');
    const keys = k.setKey(b, {}, term, '$mod+b', 'Mod4', c.binding);
    eq(keys, {'$mod+t': '$mod+b', '$mod+b': '$mod+t'});
    eq(k.keysConfig(b, keys).text.split('\n').filter(l => l && !l.startsWith('#')),
        ['unbindsym $mod+t', 'unbindsym $mod+b', 'bindsym $mod+b exec $term', 'bindsym $mod+t exec $browser']);
    eq(k.clash(b, {}, [{combo: 'Mod4+y', file: 'config.d/mine'}], term, '$mod+y'), {file: 'config.d/mine'});
});

t('keys: flags are kept, and a change whose Level-Up key is gone is dropped', () => {
    const b = k.parse(KB);
    const {text, dropped} = k.keysConfig(b, {'XF86AudioMute': '$mod+m', '$mod+F9': '$mod+F10'});
    eq(text.split('\n').filter(l => l && !l.startsWith('#')),
        ['unbindsym --locked XF86AudioMute', 'bindsym --locked $mod+m exec wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle']);
    eq(dropped, ['$mod+F9']);
});

t('idle: the default swayidle.conf is the installer\'s first copy, word for word', () => {
    eq(idle.swayidleConfig(idle.DEFAULTS), repoFile('configs/level-up-settings/swayidle.conf'));
});

t('displays: an empty kanshi.conf is the installer\'s first copy, word for word', () => {
    eq(d.kanshiConfig({}), repoFile('configs/level-up-settings/kanshi.conf'));
});

t('idle: "never" leaves the timeout out, the lock before sleep stays', () => {
    const t0 = idle.swayidleConfig({lock: 0, off: 3600});
    ok(!/^timeout \d+ 'swaylock/m.test(t0), 'lock timeout written');
    ok(t0.includes('timeout 3600 \'swaymsg "output * power off"\''), 'screen off missing');
    ok(t0.includes('Lock: never. Screens off: 1 hour.'), 'words');
    ok(t0.includes('before-sleep \'swaylock'), 'before-sleep missing');
    ok(!idle.swayidleConfig({lock: 60, off: 0}).includes('power off'), 'power off written');
    eq([idle.label(0), idle.label(60), idle.label(7200)], ['Never', '1 minute', '2 hours']);
});


// ---------------------------------------------------------------- maintenance (M5)

const local = (y, mo, d, h, mi) => GLib.DateTime.new_local(y, mo, d, h, mi, 0).to_unix();

t('maintenance: times read "today", "yesterday", "tomorrow" or a date', () => {
    const now = local(2026, 12, 8, 12, 0);
    eq([m.when(null, now), m.when(local(2026, 12, 8, 6, 5), now), m.when(local(2026, 12, 7, 23, 59), now),
        m.when(local(2026, 12, 9, 0, 40), now), m.when(local(2026, 12, 3, 6, 12), now),
        m.when(local(2027, 1, 1, 6, 0), local(2026, 12, 31, 20, 0))],
    ['never', 'today at 06:05', 'yesterday at 23:59', 'tomorrow at 00:40', '3 Dec at 06:12', 'tomorrow at 06:00']);
});

t('maintenance: pkexec results become one line (cancelled, refused, the helper\'s error)', () => {
    eq(m.outcome(0, 'Created a backup in /x\nBackups on: every day to /x\n'),
        {ok: true, message: 'Backups on: every day to /x'});
    eq(m.outcome(126, 'Error executing command as another user: Not authorized'),
        {ok: false, message: 'Cancelled: no password given'});
    eq(m.outcome(127, ''), {ok: false, message: 'Not allowed (polkit)'});
    eq(m.outcome(1, 'level-up-maintenance: folder not found: /run/media/x\n'),
        {ok: false, message: 'folder not found: /run/media/x'});
    eq(m.outcome(2, ''), {ok: false, message: 'Failed (2)'});
});

t('maintenance: the updates line (off, next, last result)', () => {
    const now = local(2026, 12, 8, 12, 0);
    const u = {installed: true, enabled: true, running: false, last: local(2026, 12, 8, 6, 30),
        next: local(2026, 12, 9, 6, 41), result: 'success'};
    eq(m.updatesText(u, now), 'Last check today at 06:30. Next check tomorrow at 06:41.');
    eq(m.updatesText({...u, result: 'exit-code'}, now),
        'Last check today at 06:30 (failed: journalctl -u dnf5-automatic). Next check tomorrow at 06:41.');
    eq(m.updatesText({...u, last: null}, now), 'Next check tomorrow at 06:41.');
    ok(m.updatesText({...u, enabled: false}, now).startsWith('Off'), 'off');
    ok(m.updatesText({installed: false}, now).startsWith('Not installed'), 'not installed');
});

t('maintenance: the last-backup line (none, ok, warning, failed, running)', () => {
    const now = local(2026, 12, 8, 12, 0);
    const last = {time: local(2026, 12, 8, 11, 41), result: 'ok', message: '', total_files: 17111,
        data_added: 123366454, snapshots: 3};
    eq(m.lastBackupText({last: null}, now), {text: 'No backup yet', ok: true});
    eq(m.lastBackupText({last}, now), {text: 'today at 11:41: 17,111 files, 123.4 MB new; 3 kept', ok: true});
    eq(m.lastBackupText({last: {...last, result: 'warning', message: 'some files could not be read: x'}}, now).ok, false);
    eq(m.lastBackupText({last: {time: last.time, result: 'failed', message: 'no backup found in /m (is the drive connected?)'}}, now),
        {text: 'Failed today at 11:41: no backup found in /m (is the drive connected?)', ok: false});
    eq(m.lastBackupText({running: true, last}, now).text, 'Backing up now…');
    eq(m.folderText({folder: null, default_folder: '/var/lib/level-up/backup'}), '/var/lib/level-up/backup (not chosen yet)');
});

t('maintenance: the helper\'s usage and the docs list the same backup commands', () => {
    const helper = repoFile('system/maintenance/level-up-maintenance');
    const doc = repoFile('docs/maintenance.md');
    for (const c of ['status', 'updates on|off', 'backup on [FOLDER]', 'backup off', 'backup folder FOLDER',
        'backup now', 'backup snapshots', 'backup restore [--snapshot ID]', 'backup key']) {
        ok(helper.includes(`level-up-maintenance ${c}`), `helper: ${c}`);
        ok(doc.includes(`level-up-maintenance ${c}`), `doc: ${c}`);
    }
});

// ---------------------------------------------------------------- appearance

const tmp = GLib.dir_make_tmp('lu-appearance-XXXXXX');
const put = (rel, text) => {
    const p = `${tmp}/${rel}`;
    GLib.mkdir_with_parents(GLib.path_get_dirname(p), 0o755);
    GLib.file_set_contents(p, text);
};
const palette = (name, scheme, accent) => [`# ${name}`, `name=${name}`, `gtk_scheme=${scheme}`,
    ...ap.CARD_KEYS.map(k => `${k}=${k === 'accent' ? accent : '#102030'}`)].join('\n');

t('appearance: key=value files (comments, blanks, first value wins, CR)', () => {
    eq(ap.parseConf('# c\n\nname=Nord  \r\nname=Other\nbad line\nbg=#2E3440\n'), {name: 'Nord', bg: '#2E3440'});
    eq(ap.parseConf(null), {});
});

t('appearance: themes: yours win, bad ones are left out, Level-Up first, then dark, then light', () => {
    put('shipped/level-up/palette.conf', palette('Level-Up', 'dark', '#7B5CFF'));
    put('shipped/zeta/palette.conf', palette('Zeta', 'dark', '#111111'));
    put('shipped/alpha/palette.conf', palette('Alpha', 'light', '#222222'));
    put('shipped/beta/palette.conf', palette('Beta', 'dark', '#333333'));
    put('shipped/Bad Name/palette.conf', palette('Bad', 'dark', '#444444'));
    put('shipped/broken/palette.conf', 'name=Broken\naccent=blue\n');
    put('user/zeta/palette.conf', palette('My Zeta', 'dark', '#abcdef'));
    const list = ap.themes({user: `${tmp}/user`, shipped: `${tmp}/shipped`});
    eq(list.map(x => `${x.id}:${x.name}:${x.scheme}:${x.yours}`),
        ['level-up:Level-Up:dark:false', 'beta:Beta:dark:false', 'zeta:My Zeta:dark:true', 'alpha:Alpha:light:false']);
    eq(list[0].colors.accent, '#7b5cff');
    eq(ap.themes({user: `${tmp}/none`, shipped: `${tmp}/none`}), []);
});

t('appearance: the shipped themes all load (9), Level-Up first, the light ones last', () => {
    const list = ap.themes({user: `${tmp}/none`});
    eq(list.length, 9);
    eq(list[0].id, 'level-up');
    eq(list.slice(-2).map(x => x.scheme), ['light', 'light']);
});

t('appearance: what is in use: theme, wallpaper, lock screen (yours or the theme\'s)', () => {
    put('cfg/theme/palette.conf', 'theme=nord\nsway_wallpaper=#242933 solid_color\nswaylock_wallpaper=color=242933\n');
    eq(ap.current(`${tmp}/cfg`), {theme: 'nord', wallpaper: {own: false, file: '', color: '#242933'},
        lockscreen: {own: false, file: '', color: '#242933'}});
    put('cfg/theme/palette.conf', 'theme=nord\nsway_wallpaper="/h/my pics/w.png" fill\nswaylock_wallpaper=image=/b/l.jpg\n');
    put('cfg/backgrounds/backgrounds.conf', '# x\nwallpaper=wallpaper-0123456789ab.png\nlockscreen=\n');
    eq(ap.current(`${tmp}/cfg`), {theme: 'nord', wallpaper: {own: true, file: '/h/my pics/w.png', color: ''},
        lockscreen: {own: false, file: '/b/l.jpg', color: ''}});
    eq(ap.current(`${tmp}/nothing`).theme, '');
});

t('appearance: level-up-theme results (done, reload failed, refused)', () => {
    eq(ap.outcome(0, 'Applied theme "Nord"'), {ok: true, message: ''});
    eq(ap.outcome(2, 'x').ok, true);
    eq(ap.outcome(1, 'level-up-theme: \'/x.gif\' is not a PNG or JPEG image\n'),
        {ok: false, message: '\'/x.gif\' is not a PNG or JPEG image'});
    eq(ap.outcome(1, ''), {ok: false, message: 'failed (1)'});
});

t('appearance: the theme command, its docs and the CLI path agree', () => {
    ok(GLib.file_test(ap.CLI, GLib.FileTest.IS_EXECUTABLE), `${ap.CLI} is not executable`);
    const cli = repoFile('theme-manager/bin/level-up-theme');
    const doc = repoFile('docs/theme-manager.md');
    for (const c of ['wallpaper <image|#rrggbb|default>', 'lockscreen <image|#rrggbb|wallpaper>', 'backgrounds']) {
        ok(cli.includes(`level-up-theme ${c}`), `cli: ${c}`);
        ok(doc.includes(`level-up-theme ${c}`), `doc: ${c}`);
    }
});

Gio.Subprocess.new(['rm', '-rf', '--', tmp], Gio.SubprocessFlags.NONE).wait(null);

print(`settings app unit tests: ${passed} passed, ${failed} failed`);
System.exit(failed ? 1 : 0);
