// level-up-settings without the window: the same code, for scripts and tests.
// Usage: docs/settings-app.md ("Command line").
import * as displays from './lib/displays.js';
import * as idle from './lib/idle.js';
import * as keys from './lib/keys.js';
import * as maint from './lib/maintenance.js';
import * as power from './lib/power.js';
import * as store from './lib/store.js';

export const COMMANDS = ['displays', 'workspace', 'keys', 'idle', 'power', 'updates', 'backup'];

const say = t => print(t);
class UsageError extends Error {}
const need = (cond, msg) => {
    if (!cond) throw new UsageError(msg);
};

function showDisplays(settings) {
    const outs = displays.current();
    for (const o of outs) {
        const r = displays.rectOf(o);
        say(o.enable
            ? `${o.name} on ${displays.modeText(o.current)} at ${o.x},${o.y} size ${r.w}x${r.h} rotate ${o.rotate} scale ${o.scale}`
            : `${o.name} off`);
    }
    const m = displays.mirrorRunning();
    say(`mirror: ${m ? `${m.source} on ${m.target}` : 'off'}`);
    say(`saved: ${displays.savedFor(settings, outs) ? 'yes' : 'no'}`);
}

// displays set NAME key=value ... [NAME key=value ...]
function setDisplays(settings, args) {
    const outs = displays.current();
    const saved = displays.savedFor(settings, outs);
    for (const o of outs) {
        const p = saved?.outputs.find(s => s.name === o.name);
        if (p?.mode) o.mode = displays.parseMode(p.mode);
    }
    let o = null;
    let resized = null;
    let placed = false;
    for (const a of args) {
        const kv = /^(\w+)=(.*)$/.exec(a);
        if (!kv) {
            o = outs.find(x => x.name === a);
            need(o, `no screen called ${a}`);
            continue;
        }
        need(o, 'name a screen first');
        const [, k, v] = kv;
        if (k === 'x' || k === 'y') {
            o[k] = parseInt(v, 10);
            placed = true;
            continue;
        }
        resized ??= o;
        if (k === 'rotate') {
            need(displays.ROTATIONS.includes(+v), 'rotate is 0, 90, 180 or 270');
            o.rotate = +v;
        } else if (k === 'scale') {
            need(+v >= 0.5 && +v <= 4, 'scale is 0.5 to 4');
            o.scale = +v;
        } else if (k === 'mode') {
            const m = displays.parseMode(v);
            need(m, 'mode is WIDTHxHEIGHT or WIDTHxHEIGHT@HZ');
            const match = o.modes.find(x => x.width === m.width && x.height === m.height &&
                (!m.refresh || Math.abs(x.refresh - m.refresh) < 500));
            need(match, `${o.name} has no mode ${v}`);
            o.mode = {width: match.width, height: match.height, refresh: match.refresh};
        } else if (k === 'enable') o.enable = v === '1';
        else need(false, `unknown setting ${k}`);
    }
    need(outs.some(x => x.enable), 'at least one screen must stay on');
    // A new size without new positions: put the screens edge to edge again.
    if (resized && !placed) displays.relayout(outs, resized.enable ? resized : outs.find(x => x.enable));
    const mirror = saved?.mirror ?? null;
    return applyAndSave(settings, displays.toProfile(outs, mirror));
}

function applyAndSave(settings, p) {
    const r = displays.applyLive(p);
    if (!r.ok) throw new Error(r.error);
    const name = displays.save(settings, p);
    say(`saved profile ${name}`);
}

function setMirror(settings, mirror) {
    const outs = displays.current();
    if (mirror) {
        for (const n of [mirror.source, mirror.target]) need(outs.some(o => o.name === n && o.enable), `${n} is not on`);
        need(mirror.source !== mirror.target, 'pick two different screens');
    }
    const saved = displays.savedFor(settings, outs);
    const p = saved ? {...saved, mirror} : displays.toProfile(outs, mirror);
    applyAndSave(settings, p);
}

function keysCommand(settings, args) {
    const {bindings, others, mod} = keys.read();
    const eff = keys.effective(bindings, settings.keys, mod);
    const find = c => {
        const b = eff.find(x => keys.norm(x.now, mod) === keys.norm(c, mod)) ??
            eff.find(x => keys.norm(x.combo, mod) === keys.norm(c, mod));
        need(b, `no Level-Up key ${c}`);
        return b;
    };
    const [sub, a, b] = args;
    if (!sub) {
        for (const e of eff) say(`${e.now}\t${e.label}${e.changed ? `\t(was ${e.combo})` : ''}`);
        return;
    }
    if (sub === 'set') {
        need(a && b, 'keys set OLD NEW');
        const t = find(a);
        need(keys.bindable(b), `${b} would get in the way of typing; add a modifier`);
        const c = keys.clash(bindings, settings.keys, others, t, b, mod);
        need(!c?.file, `${b} is used in ${c?.file}`);
        settings.keys = keys.setKey(bindings, settings.keys, t, b, mod, c?.binding ?? null);
        if (c) say(`swapped with ${c.binding.label}`);
    } else if (sub === 'reset') {
        if (a) delete settings.keys[find(a).combo];
        else settings.keys = {};
    } else need(sub === 'refresh', `unknown keys command ${sub}`);
    const r = keys.apply(settings, sub !== 'refresh');
    for (const d of r.dropped) say(`dropped the change of ${d} (Level-Up no longer has that key)`);
    if (!r.ok) throw new Error(r.error);
}

// updates [on|off], backup [on|off|now|folder DIR]: changes go through pkexec (password prompt).
function maintenanceCommand(cmd, rest) {
    const ok = cmd === 'updates' ? ['on', 'off'] : ['on', 'off', 'now', 'folder'];
    if (rest.length) {
        need(ok.includes(rest[0]) && (rest[0] !== 'folder' || rest.length === 2),
            cmd === 'updates' ? 'updates [on|off]' : 'backup [on|off|now|folder DIR]');
        const r = maint.runSync([cmd, ...rest]);
        if (!r.ok) throw new Error(r.message);
        say(r.message);
    }
    const st = maint.state();
    if (!st.available) throw new Error(st.error);
    if (cmd === 'updates') {
        say(`updates: ${st.updates.enabled ? 'on' : 'off'}; ${maint.updatesText(st.updates)}`);
    } else {
        const b = st.backup;
        say(`backup: ${b.enabled ? 'on' : 'off'}; ${maint.backupSwitchText(b)}`);
        say(`folder: ${maint.folderText(b)}${b.same_disk ? ' (same disk as /home)' : ''}`);
        say(`last: ${maint.lastBackupText(b).text}`);
    }
}

export function main(args) {
    const settings = store.load();
    const [cmd, ...rest] = args;
    try {
        if (cmd === 'displays') {
            const [sub, ...more] = rest;
            if (!sub) showDisplays(settings);
            else if (sub === 'set') setDisplays(settings, more);
            else if (sub === 'duplicate') {
                need(more.length === 2, 'displays duplicate SOURCE TARGET');
                setMirror(settings, {source: more[0], target: more[1]});
            } else if (sub === 'extend') setMirror(settings, null);
            else need(false, `unknown displays command ${sub}`);
        } else if (cmd === 'workspace') {
            const [n, out] = rest;
            need(displays.parseWorkspaceList(n ?? '').length === 1 && out, 'workspace N SCREEN|none');
            const r = displays.setWorkspace(settings, n, out === 'none' ? null : out);
            if (!r.ok) throw new Error(r.error);
        } else if (cmd === 'keys') {
            keysCommand(settings, rest);
        } else if (cmd === 'idle') {
            const [lock, off] = rest.map(v => parseInt(v, 10));
            need(rest.length === 2 && lock >= 0 && off >= 0, 'idle LOCK_SECONDS OFF_SECONDS (0 = never)');
            settings.idle = {lock, off};
            const r = idle.apply(settings);
            if (!r.ok) throw new Error(r.error);
        } else if (cmd === 'updates' || cmd === 'backup') {
            maintenanceCommand(cmd, rest);
        } else if (cmd === 'power') {
            if (rest[0]) power.set(rest[0]);
            const s = power.state();
            if (!s.available) throw new Error(`power-profiles-daemon: ${s.error}`);
            say(`${s.active} (offered: ${s.profiles.join(' ')}; driver: ${s.driver})`);
        }
        return 0;
    } catch (e) {
        printerr(`level-up-settings: ${e.message}`);
        return e instanceof UsageError ? 2 : 1;
    }
}
