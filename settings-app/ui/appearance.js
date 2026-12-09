// Appearance page: pick a theme (a card per theme, drawn from its colors), and your
// own wallpaper and lock-screen image. Changes apply at once, through level-up-theme.
import Adw from 'gi://Adw?version=1';
import Gio from 'gi://Gio';
import GLib from 'gi://GLib';
import Gtk from 'gi://Gtk?version=4.0';
import Pango from 'gi://Pango';

import * as ap from '../lib/appearance.js';

const rgb = hex => [1, 3, 5].map(i => parseInt(hex.slice(i, i + 2), 16) / 255);

// A small picture of the desktop in a theme's colors: the bar with the focused
// workspace, a focused window with text, and an unfocused one.
function drawPreview(cr, w, h, c) {
    const fill = (color, x, y, rw, rh) => {
        cr.setSourceRGB(...rgb(color));
        cr.rectangle(x, y, rw, rh);
        cr.fill();
    };
    const frame = (color, x, y, rw, rh) => {
        cr.setSourceRGB(...rgb(color));
        cr.setLineWidth(2);
        cr.rectangle(x + 1, y + 1, rw - 2, rh - 2);
        cr.stroke();
    };
    const bar = Math.round(h * 0.14);
    fill(c.bg, 0, 0, w, h);
    fill(c.accent, 0, 0, w, bar);
    fill(c.accent_active, w * 0.44, 0, w * 0.12, bar);
    fill(c.accent_fg, w * 0.04, bar * 0.4, w * 0.16, bar * 0.2);
    // focused window
    const [x1, y1, w1, h1] = [w * 0.06, bar + h * 0.1, w * 0.54, h - bar - h * 0.18];
    fill(c.bg_alt, x1, y1, w1, h1);
    frame(c.border_active, x1, y1, w1, h1);
    for (const [i, color, len] of [[0, c.fg, 0.7], [1, c.fg_dim, 0.5], [2, c.fg, 0.6], [3, c.accent, 0.35]]) {
        fill(color, x1 + w1 * 0.1, y1 + h1 * (0.18 + i * 0.18), w1 * len, Math.max(2, h1 * 0.07));
    }
    // unfocused window with three status dots
    const [x2, y2, w2, h2] = [w * 0.64, bar + h * 0.1, w * 0.3, h - bar - h * 0.18];
    fill(c.bg, x2, y2, w2, h2);
    frame(c.border_inactive, x2, y2, w2, h2);
    [c.urgent, c.warn, c.ok].forEach((color, i) => {
        cr.setSourceRGB(...rgb(color));
        cr.arc(x2 + w2 * (0.25 + i * 0.25), y2 + h2 * 0.5, Math.min(w2, h2) * 0.09, 0, 2 * Math.PI);
        cr.fill();
    });
}

export class AppearancePage {
    constructor(ctx) {
        this.ctx = ctx;
        this.busy = false;
        this.cards = new Map();
        const page = new Adw.PreferencesPage();

        // Themes
        const tg = new Adw.PreferencesGroup({title: 'Theme',
            description: 'Colors for the bar, windows, menus, terminal, notifications and the lock screen. ' +
                'Click one to use it now.'});
        this.flow = new Gtk.FlowBox({selection_mode: Gtk.SelectionMode.NONE, homogeneous: true,
            min_children_per_line: 2, max_children_per_line: 3, column_spacing: 12, row_spacing: 12});
        tg.add(this.flow);
        page.add(tg);

        // Wallpaper and lock screen
        this.wall = this.backgroundGroup(page, {
            title: 'Wallpaper',
            description: 'The picture behind your windows. Your choice stays when you change the theme.',
            kind: 'wallpaper', resetLabel: 'Use the theme’s', set: ap.setWallpaper,
        });
        this.lock = this.backgroundGroup(page, {
            title: 'Lock screen',
            description: 'The picture behind the password circle when the screen is locked.',
            kind: 'lockscreen', resetLabel: 'Use the wallpaper', set: ap.setLockscreen,
        });
        const tip = new Adw.PreferencesGroup({description:
            'Tip: in the file manager, right-click an image and choose Set as Wallpaper or Set as Lock Screen.'});
        page.add(tip);

        page.connect('map', () => this.refresh());
        this.widget = page;
        this.loadThemes();
        this.refresh();
    }

    loadThemes() {
        for (let c = this.flow.get_first_child(); c; c = this.flow.get_first_child()) this.flow.remove(c);
        this.cards.clear();
        for (const t of ap.themes()) {
            const area = new Gtk.DrawingArea({content_width: 144, content_height: 82});
            area.set_draw_func((_a, cr, w, h) => {
                drawPreview(cr, w, h, t.colors);
                cr.$dispose();
            });
            const check = new Gtk.Image({icon_name: 'object-select-symbolic', visible: false});
            const name = new Gtk.Label({label: t.name, xalign: 0, hexpand: true, ellipsize: Pango.EllipsizeMode.END});
            const kind = new Gtk.Label({label: t.yours ? `${t.scheme}, yours` : t.scheme, xalign: 0,
                css_classes: ['dim-label', 'caption']});
            const text = new Gtk.Box({orientation: Gtk.Orientation.VERTICAL});
            text.append(name);
            text.append(kind);
            const row = new Gtk.Box({spacing: 6});
            row.append(text);
            row.append(check);
            const box = new Gtk.Box({orientation: Gtk.Orientation.VERTICAL, spacing: 8});
            const frame = new Gtk.Frame({child: area, css_classes: ['lu-theme-preview']});
            box.append(frame);
            box.append(row);
            const button = new Gtk.Button({child: box, css_classes: ['card', 'lu-theme'],
                tooltip_text: `Use the ${t.name} theme`});
            button.connect('clicked', () => this.pickTheme(t));
            this.flow.append(button);
            this.cards.set(t.id, {button, check});
            this.ctx.mark(`theme:${t.id}`, button);
        }
    }

    backgroundGroup(page, {title, description, kind, resetLabel, set}) {
        const group = new Adw.PreferencesGroup({title, description});
        const stack = new Gtk.Stack({width_request: 112, height_request: 63, valign: Gtk.Align.CENTER,
            css_classes: ['lu-bg-preview']});
        const picture = new Gtk.Picture({content_fit: Gtk.ContentFit.COVER, can_shrink: true});
        const swatch = new Gtk.DrawingArea();
        stack.add_named(picture, 'image');
        stack.add_named(swatch, 'color');
        const row = new Adw.ActionRow({title: kind === 'wallpaper' ? 'Desktop' : 'Locked screen'});
        row.add_prefix(stack);
        const choose = new Gtk.Button({label: 'Choose Image…', valign: Gtk.Align.CENTER});
        const reset = new Gtk.Button({label: resetLabel, valign: Gtk.Align.CENTER, css_classes: ['flat']});
        row.add_suffix(reset);
        row.add_suffix(choose);
        group.add(row);
        page.add(group);
        choose.connect('clicked', () => this.chooseImage(title, set));
        reset.connect('clicked', () => this.change(set, null, `${title}: ${resetLabel.toLowerCase()}`));
        this.ctx.mark(`${kind}:choose`, choose);
        this.ctx.mark(`${kind}:reset`, reset);
        const ui = {row, stack, picture, swatch, reset, color: '#000000'};
        swatch.set_draw_func((_a, cr, w, h) => {
            cr.setSourceRGB(...rgb(ui.color));
            cr.rectangle(0, 0, w, h);
            cr.fill();
            cr.$dispose();
        });
        return ui;
    }

    showBackground(ui, bg, fallback) {
        if (bg.file) {
            ui.picture.set_filename(bg.file);
            ui.stack.set_visible_child_name('image');
        } else {
            ui.color = bg.color || '#000000';
            ui.swatch.queue_draw();
            ui.stack.set_visible_child_name('color');
        }
        // Your own images are kept as wallpaper-<hash>.png and lockscreen-<hash>.jpg.
        const base = bg.file ? GLib.path_get_basename(bg.file) : '';
        const what = !bg.file ? bg.color : /^(wallpaper|lockscreen)-[0-9a-f]{12}\.(png|jpg)$/.test(base) ? 'your image' : base;
        // The lock screen without a choice of its own just says so (no file name: it wraps).
        const theirs = fallback ? `${fallback}: ${what}` : 'Same as wallpaper';
        ui.row.set_subtitle(bg.own ? (bg.file ? 'Your image' : `Your color ${bg.color}`) : theirs);
        ui.reset.set_sensitive(bg.own && !this.busy);
    }

    refresh() {
        const cur = ap.current();
        for (const [id, {button, check}] of this.cards) {
            check.set_visible(id === cur.theme);
            if (id === cur.theme) button.add_css_class('current');
            else button.remove_css_class('current');
            button.set_sensitive(!this.busy);
        }
        this.showBackground(this.wall, cur.wallpaper, 'The theme’s');
        this.showBackground(this.lock, cur.lockscreen, '');
    }

    setBusy(on) {
        this.busy = on;
        this.widget.set_sensitive(!on);
    }

    // Run one change; toast what happened; show the new state.
    change(fn, value, done) {
        if (this.busy) return;
        this.setBusy(true);
        fn(value, r => {
            this.setBusy(false);
            this.ctx.toast(r.ok ? (r.message || done) : `Not changed: ${r.message}`);
            this.refresh();
        });
    }

    pickTheme(t) {
        if (ap.current().theme === t.id) return;
        this.change((v, cb) => ap.applyTheme(v, cb), t.id, `Theme: ${t.name}`);
    }

    chooseImage(title, set) {
        const filter = new Gtk.FileFilter({name: 'Images (PNG, JPEG)'});
        for (const m of ['image/png', 'image/jpeg']) filter.add_mime_type(m);
        const filters = new Gio.ListStore({item_type: Gtk.FileFilter});
        filters.append(filter);
        const pictures = GLib.get_user_special_dir(GLib.UserDirectory.DIRECTORY_PICTURES);
        const dialog = new Gtk.FileDialog({title: `${title}: choose an image`, modal: true, filters,
            default_filter: filter});
        if (pictures) dialog.set_initial_folder(Gio.File.new_for_path(pictures));
        dialog.open(this.ctx.win, null, (d, res) => {
            let file;
            try {
                file = d.open_finish(res);
            } catch {
                return; // cancelled
            }
            const path = file?.get_path();
            if (!path) {
                this.ctx.toast('Choose a file on this computer');
                return;
            }
            this.change(set, path, `${title}: ${GLib.path_get_basename(path)}`);
        });
    }
}
