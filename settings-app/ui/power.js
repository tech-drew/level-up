// Power page: power mode (power-profiles-daemon) and the lock and screen-off times.
import Adw from 'gi://Adw?version=1';
import Gtk from 'gi://Gtk?version=4.0';

import * as idle from '../lib/idle.js';
import * as power from '../lib/power.js';

export class PowerPage {
    constructor(ctx) {
        this.ctx = ctx;
        this.updating = false;
        const page = new Adw.PreferencesPage();

        this.modeGroup = new Adw.PreferencesGroup({title: 'Power mode'});
        this.checks = new Map();
        let first = null;
        for (const [id, title, subtitle] of power.PROFILES) {
            const check = new Gtk.CheckButton({valign: Gtk.Align.CENTER});
            if (first) check.set_group(first);
            first ??= check;
            const row = new Adw.ActionRow({title, subtitle, activatable_widget: check});
            row.add_prefix(check);
            check.connect('toggled', () => {
                if (this.updating || !check.get_active()) return;
                try {
                    power.set(id);
                    this.ctx.toast(`Power mode: ${title}`);
                } catch (e) {
                    this.ctx.toast(e.message);
                }
                this.refresh();
            });
            this.checks.set(id, {check, row});
            this.modeGroup.add(row);
        }
        page.add(this.modeGroup);

        const g2 = new Adw.PreferencesGroup({title: 'Lock and screen',
            description: 'A full-screen window (a video, a call) or the eye in the bar keeps the screen awake.'});
        this.lockRow = this.timeRow('Lock the screen after', idle.LOCK_CHOICES, 'lock');
        this.offRow = this.timeRow('Turn the screens off after', idle.OFF_CHOICES, 'off');
        g2.add(this.lockRow);
        g2.add(this.offRow);
        page.add(g2);

        page.connect('map', () => this.refresh());
        this.widget = page;
        this.refresh();
    }

    timeRow(title, choices, key) {
        const row = new Adw.ComboRow({title, model: Gtk.StringList.new(choices.map(idle.label))});
        row.connect('notify::selected', () => {
            if (this.updating) return;
            const s = this.ctx.settings;
            s.idle = {...s.idle, [key]: choices[row.get_selected()]};
            const r = idle.apply(s);
            this.ctx.toast(r.ok ? 'Saved' : `Could not restart swayidle: ${r.error}`);
        });
        row.choices = choices;
        return row;
    }

    refresh() {
        this.updating = true;
        const st = power.state();
        for (const [id, {check, row}] of this.checks) {
            row.set_sensitive(st.profiles.includes(id));
            check.set_active(st.active === id);
        }
        let note = 'How hard the computer works: more speed or more battery.';
        if (!st.available) note = `Not available: power-profiles-daemon does not answer (${st.error}).`;
        else if (st.driver === 'placeholder') {
            note = 'This computer gives Linux no power controls (no platform driver), so only ' +
                'Power saver and Balanced are offered, and they change little.';
        }
        if (st.degraded) note += ` Performance is held back now (${st.degraded}).`;
        this.modeGroup.set_description(note);
        const s = this.ctx.settings.idle;
        for (const [row, v] of [[this.lockRow, s.lock], [this.offRow, s.off]]) {
            const i = row.choices.indexOf(v);
            row.set_selected(i >= 0 ? i : row.choices.length - 1);
        }
        this.updating = false;
    }
}
