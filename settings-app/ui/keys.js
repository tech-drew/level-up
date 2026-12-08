// Keyboard shortcuts page: click a shortcut, press the new keys. While the app
// listens, Sway is asked not to act on shortcuts (keyboard-shortcuts inhibitor).
import Adw from 'gi://Adw?version=1';
import Gdk from 'gi://Gdk?version=4.0';
import Gtk from 'gi://Gtk?version=4.0';

import * as keys from '../lib/keys.js';

const MODS = /^(Shift|Control|Alt|Super|Meta|Hyper|ISO_Level\d)_|^(Caps_Lock|Num_Lock)$/;

export class KeysPage {
    constructor(ctx) {
        this.ctx = ctx;
        this.page = new Adw.PreferencesPage();
        this.groups = [];
        this.widget = this.page;
        this.fill();
    }

    fill() {
        for (const g of this.groups) this.page.remove(g);
        this.groups = [];
        const {bindings, others, mod} = keys.read();
        Object.assign(this, {bindings, others, mod});
        const s = this.ctx.settings;

        const top = new Adw.PreferencesGroup({title: 'Keyboard shortcuts',
            description: 'Click a shortcut, then press the new keys. Super is the Windows key.'});
        const resetAll = new Gtk.Button({label: 'Reset all', valign: Gtk.Align.CENTER,
            sensitive: Object.keys(s.keys).length > 0});
        resetAll.connect('clicked', () => this.save({}));
        top.set_header_suffix(resetAll);
        this.add(top);
        if (!bindings.length) {
            top.set_description('No Level-Up keys found in ~/.config/sway/keybindings.conf.');
            return;
        }

        let group = null;
        let section = null;
        for (const b of keys.effective(bindings, s.keys, mod)) {
            if (b.section !== section || !group) {
                section = b.section;
                group = new Adw.PreferencesGroup({title: section || 'Other'});
                this.add(group);
            }
            const row = new Adw.ActionRow({title: b.label, activatable: true,
                subtitle: b.changed ? `Changed (Level-Up's key: ${keys.pretty(b.combo)})` : '',
                tooltip_text: b.command});
            const accel = keys.accel(b.now, mod);
            const shown = Gtk.accelerator_parse(accel)[0]
                ? new Gtk.ShortcutLabel({accelerator: accel, valign: Gtk.Align.CENTER})
                : new Gtk.Label({label: keys.pretty(b.now), css_classes: ['dim-label']});
            row.add_suffix(shown);
            if (b.changed) {
                const undo = new Gtk.Button({icon_name: 'edit-undo-symbolic', valign: Gtk.Align.CENTER,
                    tooltip_text: 'Back to Level-Up\'s key', css_classes: ['flat']});
                undo.connect('clicked', () => {
                    const k = {...s.keys};
                    delete k[b.combo];
                    this.save(k);
                });
                row.add_suffix(undo);
            }
            row.connect('activated', () => this.capture(b));
            group.add(row);
            this.ctx.mark(`key:${b.combo}`, row);
        }
    }

    add(g) {
        this.page.add(g);
        this.groups.push(g);
    }

    save(newKeys) {
        this.ctx.settings.keys = newKeys;
        const r = keys.apply(this.ctx.settings);
        this.ctx.toast(r.ok ? 'Shortcuts saved' : `Sway did not take it: ${r.error}`);
        this.fill();
    }

    capture(b) {
        const status = new Adw.StatusPage({icon_name: 'input-keyboard-symbolic', title: b.label,
            description: 'Press the new keys (for example Super+Y), or Esc to cancel.'});
        const view = new Adw.ToolbarView({content: status});
        view.add_top_bar(new Adw.HeaderBar());
        const dlg = new Adw.Dialog({title: 'New shortcut', content_width: 460, child: view});
        const surface = this.ctx.win.get_surface();

        const kc = new Gtk.EventControllerKey({propagation_phase: Gtk.PropagationPhase.CAPTURE});
        kc.connect('key-pressed', (_c, keyval, keycode, state) => {
            const name = Gdk.keyval_name(keyval) ?? '';
            if (MODS.test(name)) return false;
            const S = Gdk.ModifierType;
            const k = {key: this.baseKey(keycode, keyval), super: Boolean(state & S.SUPER_MASK),
                ctrl: Boolean(state & S.CONTROL_MASK), alt: Boolean(state & S.ALT_MASK),
                shift: Boolean(state & S.SHIFT_MASK)};
            if (k.key === 'Escape' && !k.super && !k.ctrl && !k.alt) {
                dlg.close();
                return true;
            }
            const combo = keys.comboFrom(k, this.mod);
            if (!keys.bindable(combo)) {
                status.set_description(`${keys.pretty(combo)} would get in the way of typing. Add Super, Ctrl or Alt.`);
                return true;
            }
            dlg.close();
            this.setCombo(b, combo);
            return true;
        });
        dlg.add_controller(kc);
        dlg.connect('closed', () => surface?.restore_system_shortcuts());
        surface?.inhibit_system_shortcuts(null);
        dlg.present(this.ctx.win);
    }

    // The key's name without Shift (Sway binds "Shift+1", not "exclam").
    baseKey(keycode, keyval) {
        const [ok, list, vals] = Gdk.Display.get_default().map_keycode(keycode);
        if (ok) {
            const i = list.findIndex(k => k.level === 0 && k.group === 0);
            if (i >= 0 && vals[i]) return Gdk.keyval_name(vals[i]);
        }
        return Gdk.keyval_name(Gdk.keyval_to_lower(keyval));
    }

    setCombo(b, combo) {
        const s = this.ctx.settings;
        const c = keys.clash(this.bindings, s.keys, this.others, b, combo, this.mod);
        if (c?.file) {
            this.ctx.toast(`${keys.pretty(combo)} is already used in ${c.file}`);
            return;
        }
        if (!c) {
            this.save(keys.setKey(this.bindings, s.keys, b, combo, this.mod));
            return;
        }
        const dlg = new Adw.AlertDialog({heading: `${keys.pretty(combo)} is taken`,
            body: `It is the key for "${c.binding.label}". Swap the two keys?`,
            close_response: 'cancel', default_response: 'swap'});
        dlg.add_response('cancel', 'Cancel');
        dlg.add_response('swap', 'Swap');
        dlg.set_response_appearance('swap', Adw.ResponseAppearance.SUGGESTED);
        dlg.connect('response', (_d, id) => {
            if (id === 'swap') this.save(keys.setKey(this.bindings, s.keys, b, combo, this.mod, c.binding));
        });
        dlg.present(this.ctx.win);
    }
}
