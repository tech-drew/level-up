// Displays: the layout model, snapping, kanshi and Sway text, and applying it.
// The pure functions at the top have unit tests (tests/settings-app/unit.js).
import * as sway from './sway.js';
import * as store from './store.js';

export const ROTATIONS = [0, 90, 180, 270];           // clockwise, as Sway reports it
const SAFE_NAME = /^[A-Za-z0-9_.:-]+$/;

// kanshi counts rotation the other way round (kanshi 90 shows as Sway 270).
export const kanshiTransform = r => ({0: 'normal', 90: '270', 180: '180', 270: '90'}[r]);
export const swayTransform = r => (r ? String(r) : 'normal');

export const modeText = m => `${m.width}x${m.height}@${(m.refresh / 1000).toFixed(3)}Hz`;
export function parseMode(text) {
    const m = /^(\d+)x(\d+)(?:@([\d.]+)(?:Hz)?)?$/.exec(text);
    if (!m) return null;
    return {width: +m[1], height: +m[2], refresh: m[3] ? Math.round(+m[3] * 1000) : 0};
}

// Sway's get_outputs -> the app's model.
export function fromSway(outputs) {
    return outputs.map(o => {
        const rot = parseInt(o.transform, 10);
        const mode = o.current_mode ?? o.modes?.[0] ?? {width: 1024, height: 768, refresh: 60000};
        return {
            name: o.name,
            title: [o.make, o.model].filter(v => v && v !== 'Unknown').join(' '),
            enable: o.active !== false,
            x: o.rect?.x ?? 0,
            y: o.rect?.y ?? 0,
            scale: o.scale > 0 ? o.scale : 1,
            rotate: ROTATIONS.includes(rot) ? rot : 0,
            current: {width: mode.width, height: mode.height, refresh: mode.refresh},
            mode: null,         // a mode you picked (null: leave the screen's own)
            modes: o.modes ?? [],
        };
    });
}

// The size a screen takes in the layout (logical pixels).
export function logicalSize(o) {
    const m = o.mode ?? o.current;
    let w = Math.round(m.width / o.scale);
    let h = Math.round(m.height / o.scale);
    if (o.rotate === 90 || o.rotate === 270) [w, h] = [h, w];
    return {w, h};
}

export const rectOf = o => ({x: o.x, y: o.y, ...logicalSize(o)});

export function overlaps(a, b) {
    return a.x < b.x + b.w && b.x < a.x + a.w && a.y < b.y + b.h && b.y < a.y + a.h;
}

// Do a and b share a piece of an edge?
export function touches(a, b) {
    const vert = Math.min(a.y + a.h, b.y + b.h) - Math.max(a.y, b.y);
    const horiz = Math.min(a.x + a.w, b.x + b.w) - Math.max(a.x, b.x);
    return ((a.x + a.w === b.x || b.x + b.w === a.x) && vert > 0) ||
        ((a.y + a.h === b.y || b.y + b.h === a.y) && horiz > 0);
}

const clamp = (v, lo, hi) => Math.min(Math.max(v, lo), hi);

// Line up with the other screen's start or end edge when close to it.
function align(v, size, ov, osize) {
    const near = Math.max(16, Math.round(Math.min(size, osize) / 8));
    for (const t of [ov, ov + osize - size]) {
        if (Math.abs(v - t) <= near) return t;
    }
    return v;
}

// Where rect r goes when dropped at (r.x, r.y): the nearest place that touches one of
// <others> and overlaps none of them (screens sit edge to edge, like Windows).
export function snapRect(r, others) {
    if (!others.length) return {x: 0, y: 0};
    const cands = [];
    for (const o of others) {
        const y = align(clamp(r.y, o.y - r.h + 1, o.y + o.h - 1), r.h, o.y, o.h);
        cands.push({x: o.x + o.w, y}, {x: o.x - r.w, y});
        const x = align(clamp(r.x, o.x - r.w + 1, o.x + o.w - 1), r.w, o.x, o.w);
        cands.push({x, y: o.y + o.h}, {x, y: o.y - r.h});
    }
    let best = null;
    let bestD = Infinity;
    for (const c of cands) {
        const moved = {...r, ...c};
        if (others.some(o => overlaps(moved, o))) continue;
        const d = (c.x - r.x) ** 2 + (c.y - r.y) ** 2;
        if (d < bestD) [best, bestD] = [c, d];
    }
    return best ?? {x: Math.max(...others.map(o => o.x + o.w)), y: others[0].y};
}

// Move everything so the layout starts at 0,0.
export function normalize(outs) {
    const on = outs.filter(o => o.enable);
    if (!on.length) return outs;
    const dx = Math.min(...on.map(o => o.x));
    const dy = Math.min(...on.map(o => o.y));
    for (const o of on) {
        o.x -= dx;
        o.y -= dy;
    }
    return outs;
}

// After a drop or a size change: keep <fixed> where it is and put every other screen
// back edge to edge, nearest first.
export function relayout(outs, fixed) {
    const on = outs.filter(o => o.enable);
    const first = on.includes(fixed) ? fixed : on[0];
    if (!first) return outs;
    const placed = [rectOf(first)];
    const rest = on.filter(o => o !== first).sort((a, b) =>
        Math.hypot(a.x - first.x, a.y - first.y) - Math.hypot(b.x - first.x, b.y - first.y));
    for (const o of rest) {
        const r = rectOf(o);
        const ok = placed.some(p => touches(r, p)) && !placed.some(p => overlaps(r, p));
        if (!ok) Object.assign(o, snapRect(r, placed));
        placed.push(rectOf(o));
    }
    return normalize(outs);
}

// Drop screen <o> at (x, y).
export function drop(outs, o, x, y) {
    o.x = Math.round(x);
    o.y = Math.round(y);
    const others = outs.filter(p => p !== o && p.enable).map(rectOf);
    Object.assign(o, snapRect(rectOf(o), others));
    return relayout(outs, o);
}

// --------------------------------------------------------------- profiles

export const profileName = names =>
    `level-up_${[...names].sort().join('_').replace(/[^A-Za-z0-9_-]/g, '-')}`;

// What a profile keeps for each screen.
export function toProfile(outs, mirror) {
    return {
        outputs: outs.map(o => {
            const p = {name: o.name, enable: o.enable, x: o.x, y: o.y, scale: o.scale, rotate: o.rotate};
            if (o.mode) p.mode = modeText(o.mode);
            return p;
        }),
        mirror: mirror ?? null,
    };
}

function checkName(n) {
    if (!SAFE_NAME.test(n)) throw new Error(`unexpected screen name: ${n}`);
    return n;
}

export function kanshiProfile(name, p) {
    let t = `profile ${name} {\n`;
    for (const o of p.outputs) {
        if (!o.enable) {
            t += `    output ${checkName(o.name)} disable\n`;
            continue;
        }
        t += `    output ${checkName(o.name)} enable${o.mode ? ` mode ${o.mode}` : ''}` +
            ` position ${o.x},${o.y} scale ${o.scale} transform ${kanshiTransform(o.rotate)}\n`;
    }
    t += p.mirror
        ? `    exec level-up-mirror start ${checkName(p.mirror.source)} ${checkName(p.mirror.target)}\n`
        : '    exec level-up-mirror stop\n';
    return `${t}}\n`;
}

export function kanshiConfig(profiles) {
    let t = store.header('Change it there, or add your own profiles in ~/.config/kanshi/config.');
    for (const name of Object.keys(profiles).sort()) t += `\n${kanshiProfile(name, profiles[name])}`;
    return t;
}

// The Sway commands that set this profile right now.
export function swayCommands(p) {
    return p.outputs.map(o => (o.enable
        ? `output ${checkName(o.name)} enable${o.mode ? ` mode ${o.mode}` : ''}` +
          ` position ${o.x} ${o.y} scale ${o.scale} transform ${swayTransform(o.rotate)}`
        : `output ${checkName(o.name)} disable`));
}

// --------------------------------------------------------------- workspaces

export function workspacesConfig(map) {
    let t = store.header('Change it there (Displays, "Workspaces"), or in ~/.config/sway/config.d/.');
    for (const n of Object.keys(map).sort((a, b) => a - b)) {
        t += `workspace ${n} output ${checkName(map[n])}\n`;
    }
    return t;
}

// "1 2, 3" -> ["1", "2", "3"]; only workspace numbers 1 to 10.
export function parseWorkspaceList(text) {
    const out = [];
    for (const w of text.split(/[\s,]+/).filter(Boolean)) {
        const n = parseInt(w, 10);
        if (String(n) !== w || n < 1 || n > 10) throw new Error(`"${w}" is not a workspace number (1 to 10)`);
        if (!out.includes(w)) out.push(w);
    }
    return out;
}

// --------------------------------------------------------------- live (needs Sway)

export function current() {
    return fromSway(sway.getOutputs());
}

export function mirrorRunning() {
    const r = sway.mirror('status');
    const m = /(\S+)\s+(\S+)\s*$/.exec(r.out.trim());
    return r.ok && m ? {source: m[1], target: m[2]} : null;
}

// Set profile <p> now (Sway), and start or stop the mirror.
export function applyLive(p) {
    const r = sway.swaymsg(...swayCommands(p));
    if (!r.ok) return r;
    const m = p.mirror ? sway.mirror('start', p.mirror.source, p.mirror.target) : sway.mirror('stop');
    return m.ok ? {ok: true} : {ok: false, error: m.err.trim() || 'level-up-mirror failed'};
}

// Keep profile <p> for this set of screens: settings.json, kanshi.conf, kanshi.
export function save(settings, p) {
    const name = profileName(p.outputs.map(o => o.name));
    settings.displays[name] = p;
    store.save(settings);
    store.writeText('kanshi.conf', kanshiConfig(settings.displays));
    // kanshi stops when its config can't be read; start it again if it isn't running.
    if (!sway.run(['kanshictl', 'reload']).ok) sway.swaymsg('exec kanshi');
    return name;
}

// The profile this app saved for the screens connected now, if any.
export function savedFor(settings, outs) {
    return settings.displays[profileName(outs.map(o => o.name))] ?? null;
}

// Workspace <n> on screen <out> (null: anywhere). Saves and moves it now.
export function setWorkspace(settings, n, out) {
    if (out) settings.workspaces[n] = checkName(out);
    else delete settings.workspaces[n];
    store.save(settings);
    store.writeText('sway-workspaces.conf', workspacesConfig(settings.workspaces));
    if (!out) return {ok: true};
    const r = sway.swaymsg(`workspace ${n} output ${out}`);
    if (!r.ok) return r;
    const wss = sway.getWorkspaces();
    const ws = wss.find(w => w.name === String(n));
    if (ws && ws.output !== out) {
        const focused = wss.find(w => w.focused);
        const back = focused && focused.name !== ws.name ? `workspace "${focused.name}"` : null;
        return sway.swaymsg(`workspace number ${n}`, `move workspace to output ${out}`,
            ...(back ? [back] : []));
    }
    return {ok: true};
}
