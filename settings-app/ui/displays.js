// Displays page: drag the screens, pick resolution, scale, rotation, Extend or
// Duplicate, workspaces per screen. Apply, then keep or go back within 15 seconds.
import Adw from 'gi://Adw?version=1';
import GLib from 'gi://GLib';
import Gtk from 'gi://Gtk?version=4.0';

import * as d from '../lib/displays.js';

const W = 620;
const H = 230;
const PAD = 16;
const SCALES = [1, 1.25, 1.5, 1.75, 2, 2.5, 3];
const ROT_LABELS = ['Normal', 'Right (90°)', 'Upside down (180°)', 'Left (270°)'];
const KEEP_SECONDS = 15;

const hz = m => `${Math.round(m.refresh / 1000)} Hz`;
const sameMode = (a, b) => a && b && a.width === b.width && a.height === b.height &&
    Math.abs(a.refresh - b.refresh) < 500;

export class DisplaysPage {
    constructor(ctx) {
        this.ctx = ctx;
        this.updating = false;
        const page = new Adw.PreferencesPage();

        const g1 = new Adw.PreferencesGroup({title: 'Screens',
            description: 'Drag the screens to match how they stand on your desk. Click one to change it.'});
        this.fixed = new Gtk.Fixed({css_classes: ['lu-arrange'], halign: Gtk.Align.CENTER});
        this.fixed.set_size_request(W, H);
        const drag = new Gtk.GestureDrag();
        drag.connect('drag-begin', (_g, x, y) => this.dragBegin(x, y));
        drag.connect('drag-update', (_g, dx, dy) => this.dragUpdate(dx, dy));
        drag.connect('drag-end', (_g, dx, dy) => this.dragEnd(dx, dy));
        this.fixed.add_controller(drag);
        g1.add(this.fixed);
        this.useRow = new Adw.ComboRow({title: 'Use the screens'});
        this.useRow.connect('notify::selected', () => this.changed(() => {
            this.mirror = this.useChoices[this.useRow.get_selected()] ?? null;
        }));
        const gUse = new Adw.PreferencesGroup();
        gUse.add(this.useRow);
        page.add(g1);
        page.add(gUse);

        this.g2 = new Adw.PreferencesGroup();
        this.onRow = new Adw.SwitchRow({title: 'On'});
        this.onRow.connect('notify::active', () => this.changed(o => {
            if (!this.onRow.get_active() && this.outs.filter(x => x.enable).length < 2) {
                this.ctx.toast('At least one screen must stay on');
                return;
            }
            o.enable = this.onRow.get_active();
            if (o.enable) [o.x, o.y] = [1e6, 0];
            d.relayout(this.outs, this.outs.find(x => x.enable && x !== o) ?? o);
        }));
        this.resRow = new Adw.ComboRow({title: 'Resolution'});
        this.resRow.connect('notify::selected', () => this.changed(o => {
            const m = this.modeList[this.resRow.get_selected()];
            o.mode = sameMode(m, o.current) ? null : m;
            d.relayout(this.outs, o);
        }));
        this.scaleRow = new Adw.ComboRow({title: 'Scale'});
        this.scaleRow.connect('notify::selected', () => this.changed(o => {
            o.scale = this.scaleList[this.scaleRow.get_selected()];
            d.relayout(this.outs, o);
        }));
        this.rotRow = new Adw.ComboRow({title: 'Rotation', model: Gtk.StringList.new(ROT_LABELS)});
        this.rotRow.connect('notify::selected', () => this.changed(o => {
            o.rotate = d.ROTATIONS[this.rotRow.get_selected()];
            d.relayout(this.outs, o);
        }));
        this.wsRow = new Adw.EntryRow({title: 'Workspaces that open on this screen (for example 1 2 3)',
            show_apply_button: true});
        this.wsRow.connect('apply', () => this.setWorkspaces());
        for (const r of [this.onRow, this.resRow, this.scaleRow, this.rotRow, this.wsRow]) this.g2.add(r);
        page.add(this.g2);

        const box = new Gtk.Box({spacing: 12, halign: Gtk.Align.END, margin_top: 8, margin_bottom: 8,
            margin_start: 12, margin_end: 12});
        this.undoBtn = new Gtk.Button({label: 'Undo changes'});
        this.undoBtn.connect('clicked', () => this.reload());
        this.applyBtn = new Gtk.Button({label: 'Apply', css_classes: ['suggested-action']});
        this.applyBtn.connect('clicked', () => this.apply());
        box.append(this.undoBtn);
        box.append(this.applyBtn);
        // Apply and Undo stay in view at the bottom, however long the page is.
        const view = new Adw.ToolbarView({content: page, bottom_bar_style: Adw.ToolbarStyle.RAISED});
        view.add_bottom_bar(box);
        ctx.mark('apply', this.applyBtn);

        this.widget = view;
        this.reload();
    }

    // Read the screens from Sway again; forget unsaved changes.
    reload() {
        try {
            this.outs = d.current();
        } catch (e) {
            this.outs = [];
            this.ctx.toast(e.message);
        }
        const saved = d.savedFor(this.ctx.settings, this.outs);
        for (const o of this.outs) {
            const p = saved?.outputs.find(s => s.name === o.name);
            if (p?.mode) o.mode = d.parseMode(p.mode);
        }
        // What to go back to: the screens exactly as they are now.
        this.before = d.toProfile(this.outs.map(o => ({...o, mode: o.current})), d.mirrorRunning());
        this.mirror = this.before.mirror;
        this.sel = Math.max(0, Math.min(this.sel ?? 0, this.outs.length - 1));
        this.setDirty(false);
        this.render();
    }

    setDirty(v) {
        this.dirty = v;
        this.applyBtn.set_sensitive(v);
        this.undoBtn.set_sensitive(v);
    }

    // Run <fn> on the selected screen after a row changed (not while we fill the rows).
    changed(fn) {
        if (this.updating || !this.outs.length) return;
        fn(this.outs[this.sel]);
        this.setDirty(true);
        this.render();
    }

    render() {
        this.updating = true;
        this.drawScreens();
        this.fillUse();
        this.fillRows();
        this.updating = false;
    }

    drawScreens() {
        for (let c = this.fixed.get_first_child(); c;) {
            const next = c.get_next_sibling();
            this.fixed.remove(c);
            c = next;
        }
        const on = this.outs.filter(o => o.enable);
        const rects = on.map(d.rectOf);
        const minX = Math.min(...rects.map(r => r.x));
        const minY = Math.min(...rects.map(r => r.y));
        let maxX = Math.max(...rects.map(r => r.x + r.w));
        const maxY = Math.max(...rects.map(r => r.y + r.h));
        const off = this.outs.filter(o => !o.enable);
        const offW = off.reduce((s, o) => s + d.logicalSize(o).w + 200, 0);
        maxX += offW;
        this.f = Math.min((W - 2 * PAD) / (maxX - minX), (H - 2 * PAD) / (maxY - minY));
        this.ox = (W - (maxX - minX) * this.f) / 2 - minX * this.f;
        this.oy = (H - (maxY - minY) * this.f) / 2 - minY * this.f;
        let offX = maxX - offW + 200;
        this.boxes = [];
        this.outs.forEach((o, i) => {
            const r = d.rectOf(o);
            if (!o.enable) {
                [r.x, r.y] = [offX, minY];
                offX += r.w + 200;
            }
            const box = new Gtk.Box({orientation: Gtk.Orientation.VERTICAL, valign: Gtk.Align.CENTER,
                css_classes: ['lu-screen'], tooltip_text: o.title || o.name});
            if (i === this.sel) box.add_css_class('selected');
            if (!o.enable) box.add_css_class('off');
            const w = Math.max(24, Math.round(r.w * this.f));
            const h = Math.max(18, Math.round(r.h * this.f));
            box.set_size_request(w, h);
            const name = new Gtk.Label({label: o.name, css_classes: ['heading'], vexpand: true,
                valign: Gtk.Align.END, ellipsize: 3});
            const size = new Gtk.Label({label: o.enable ? `${r.w} × ${r.h}` : 'off',
                css_classes: ['caption', 'dim-label'], vexpand: true, valign: Gtk.Align.START});
            box.append(name);
            if (h > 40) box.append(size);
            const px = Math.round(this.ox + r.x * this.f);
            const py = Math.round(this.oy + r.y * this.f);
            this.fixed.put(box, px, py);
            this.boxes.push({o, i, box, px, py, w, h});
            this.ctx.mark(`screen:${o.name}`, box);
        });
    }

    dragBegin(x, y) {
        const hit = this.boxes.find(b => x >= b.px && x < b.px + b.w && y >= b.py && y < b.py + b.h);
        this.drag = hit ?? null;
        if (hit && hit.i !== this.sel) {
            this.sel = hit.i;
            this.render();
            this.drag = this.boxes[hit.i];
        }
    }

    dragUpdate(dx, dy) {
        if (this.drag?.o.enable) this.fixed.move(this.drag.box, this.drag.px + dx, this.drag.py + dy);
    }

    dragEnd(dx, dy) {
        const b = this.drag;
        this.drag = null;
        if (!b?.o.enable || Math.abs(dx) + Math.abs(dy) < 4) return;
        d.drop(this.outs, b.o, b.o.x + dx / this.f, b.o.y + dy / this.f);
        this.setDirty(true);
        this.render();
    }

    fillUse() {
        const on = this.outs.filter(o => o.enable).map(o => o.name);
        this.useChoices = [null];
        const labels = ['Extend (one big desktop)'];
        for (const a of on) {
            for (const b of on) {
                if (a === b) continue;
                this.useChoices.push({source: a, target: b});
                labels.push(`Duplicate ${a} on ${b}`);
            }
        }
        this.useRow.set_model(Gtk.StringList.new(labels));
        const i = this.useChoices.findIndex(c => (c === null ? this.mirror === null
            : this.mirror && c.source === this.mirror.source && c.target === this.mirror.target));
        if (i < 0) this.mirror = null;
        this.useRow.set_selected(Math.max(0, i));
        this.useRow.set_visible(on.length > 1);
    }

    fillRows() {
        const o = this.outs[this.sel];
        this.g2.set_visible(Boolean(o));
        if (!o) return;
        this.g2.set_title(o.name);
        this.g2.set_description(o.title || null);
        this.onRow.set_active(o.enable);
        // One entry per size and refresh rate, biggest first.
        this.modeList = [...o.modes].sort((a, b) => b.width * b.height - a.width * a.height ||
            b.refresh - a.refresh);
        if (!this.modeList.length) this.modeList = [o.current];
        this.resRow.set_model(Gtk.StringList.new(this.modeList.map(m => `${m.width} × ${m.height}, ${hz(m)}`)));
        this.resRow.set_selected(Math.max(0, this.modeList.findIndex(m => sameMode(m, o.mode ?? o.current))));
        this.scaleList = SCALES.includes(o.scale) ? SCALES : [...SCALES, o.scale].sort((a, b) => a - b);
        this.scaleRow.set_model(Gtk.StringList.new(this.scaleList.map(s => `${Math.round(s * 100)} %`)));
        this.scaleRow.set_selected(this.scaleList.indexOf(o.scale));
        this.rotRow.set_selected(d.ROTATIONS.indexOf(o.rotate));
        const ws = this.ctx.settings.workspaces;
        this.wsRow.set_text(Object.keys(ws).filter(n => ws[n] === o.name).sort((a, b) => a - b).join(' '));
        for (const r of [this.resRow, this.scaleRow, this.rotRow, this.wsRow]) r.set_sensitive(o.enable);
    }

    setWorkspaces() {
        const o = this.outs[this.sel];
        const ws = this.ctx.settings.workspaces;
        try {
            const want = d.parseWorkspaceList(this.wsRow.get_text());
            for (const n of Object.keys(ws).filter(k => ws[k] === o.name && !want.includes(k))) {
                d.setWorkspace(this.ctx.settings, n, null);
            }
            for (const n of want) {
                const r = d.setWorkspace(this.ctx.settings, n, o.name);
                if (!r.ok) throw new Error(r.error);
            }
            this.ctx.toast(want.length ? `Workspaces ${want.join(' ')} open on ${o.name}` : `No workspaces fixed to ${o.name}`);
        } catch (e) {
            this.ctx.toast(e.message);
        }
    }

    apply() {
        const p = d.toProfile(this.outs, this.mirror);
        const r = d.applyLive(p);
        if (!r.ok) {
            d.applyLive(this.before);
            this.ctx.toast(`Sway did not take it: ${r.error}`);
            this.reload();
            return;
        }
        this.askKeep(p);
    }

    // "Keep these display settings?" Going back after 15 seconds without an answer.
    askKeep(p) {
        let left = KEEP_SECONDS;
        const body = () => `Going back to the old settings in ${left} seconds.`;
        const dlg = new Adw.AlertDialog({heading: 'Keep these display settings?', body: body(),
            close_response: 'revert', default_response: 'revert'});
        dlg.add_response('revert', 'Go back');
        dlg.add_response('keep', 'Keep');
        dlg.set_response_appearance('keep', Adw.ResponseAppearance.SUGGESTED);
        let done = false;
        const finish = keep => {
            if (done) return;
            done = true;
            if (timer) GLib.source_remove(timer);
            if (keep) {
                d.save(this.ctx.settings, p);
                this.ctx.toast('Display settings saved');
            } else {
                d.applyLive(this.before);
            }
            this.reload();
        };
        let timer = GLib.timeout_add_seconds(GLib.PRIORITY_DEFAULT, 1, () => {
            left -= 1;
            dlg.set_body(body());
            if (left > 0) return GLib.SOURCE_CONTINUE;
            timer = 0;
            dlg.force_close();
            finish(false);
            return GLib.SOURCE_REMOVE;
        });
        dlg.connect('response', (_d, id) => finish(id === 'keep'));
        dlg.present(this.ctx.win);
    }
}
