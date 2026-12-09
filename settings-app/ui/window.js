// The window: a header with the page switcher, the pages, and messages (toasts).
import Adw from 'gi://Adw?version=1';
import Gdk from 'gi://Gdk?version=4.0';
import GLib from 'gi://GLib';
import Gtk from 'gi://Gtk?version=4.0';

import * as store from '../lib/store.js';
import {AppearancePage} from './appearance.js';
import {DisplaysPage} from './displays.js';
import {KeysPage} from './keys.js';
import {MaintenancePage} from './maintenance.js';
import {PowerPage} from './power.js';

export const APP_ID = 'org.levelup.Settings';

const CSS = `
.lu-arrange { background: alpha(currentColor, 0.04); border-radius: 12px; }
.lu-screen { border-radius: 8px; border: 2px solid alpha(currentColor, 0.35);
             background: alpha(currentColor, 0.10); }
.lu-screen.selected { border-color: var(--accent-bg-color);
                      background: color-mix(in srgb, var(--accent-bg-color) 30%, transparent); }
.lu-screen.off { opacity: 0.5; border-style: dashed; }
.lu-theme { padding: 10px; }
.lu-theme.current { box-shadow: inset 0 0 0 3px var(--accent-bg-color); }
.lu-theme-preview, .lu-bg-preview { border-radius: 6px; }
`;

function build(app, page) {
    const css = new Gtk.CssProvider();
    css.load_from_string(CSS);
    Gtk.StyleContext.add_provider_for_display(Gdk.Display.get_default(), css,
        Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION);

    const win = new Adw.ApplicationWindow({application: app, title: 'Level-Up Settings',
        default_width: 860, default_height: 680});
    const toasts = new Adw.ToastOverlay();
    const marks = new Map();
    const ctx = {
        win,
        settings: store.load(),
        toast: msg => toasts.add_toast(new Adw.Toast({title: msg, use_markup: false, timeout: 4})),
        // Tests: where a widget is, written to $LEVEL_UP_SETTINGS_DEBUG.
        mark: (name, widget) => marks.set(name, widget),
    };

    const stack = new Adw.ViewStack();
    stack.add_titled_with_icon(new DisplaysPage(ctx).widget, 'displays', 'Displays', 'video-display-symbolic');
    stack.add_titled_with_icon(new AppearancePage(ctx).widget, 'appearance', 'Appearance',
        'preferences-desktop-appearance-symbolic');
    stack.add_titled_with_icon(new KeysPage(ctx).widget, 'keys', 'Keyboard', 'input-keyboard-symbolic');
    stack.add_titled_with_icon(new PowerPage(ctx).widget, 'power', 'Power', 'battery-good-symbolic');
    stack.add_titled_with_icon(new MaintenancePage(ctx).widget, 'maintenance', 'Maintenance',
        'emblem-system-symbolic');
    if (page) stack.set_visible_child_name(page);
    toasts.set_child(stack);

    const view = new Adw.ToolbarView();
    view.add_top_bar(new Adw.HeaderBar({
        title_widget: new Adw.ViewSwitcher({stack, policy: Adw.ViewSwitcherPolicy.WIDE}),
    }));
    view.set_content(toasts);
    win.set_content(view);

    const debug = GLib.getenv('LEVEL_UP_SETTINGS_DEBUG');
    if (debug) {
        GLib.timeout_add(GLib.PRIORITY_DEFAULT, 300, () => {
            const items = {};
            const add = (name, w) => {
                if (!w?.get_mapped()) return;
                const [ok, r] = w.compute_bounds(win);
                if (ok) items[name] = [r.get_x(), r.get_y(), r.get_width(), r.get_height()].map(Math.round);
            };
            for (const [name, w] of marks) add(name, w);
            for (const label of ['Keep', 'Go back', 'Swap']) add(`button:${label}`, findButton(win, label));
            const text = JSON.stringify({page: stack.get_visible_child_name(), items});
            GLib.file_set_contents(debug, text);
            return GLib.SOURCE_CONTINUE;
        });
    }
    return win;
}

function findButton(w, label) {
    for (let c = w.get_first_child(); c; c = c.get_next_sibling()) {
        if (c instanceof Gtk.Button && c.get_label() === label && c.get_mapped()) return c;
        const f = findButton(c, label);
        if (f) return f;
    }
    return null;
}

export function start(page) {
    const app = new Adw.Application({application_id: APP_ID});
    app.connect('activate', () => (app.get_active_window() ?? build(app, page)).present());
    return app.run([]);
}
