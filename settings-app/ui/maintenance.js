// Maintenance page: automatic updates (dnf5-automatic) and daily backups (restic).
// Each change runs level-up-maintenance through pkexec (one password prompt).
import Adw from 'gi://Adw?version=1';
import GLib from 'gi://GLib';
import Gtk from 'gi://Gtk?version=4.0';

import * as m from '../lib/maintenance.js';

export class MaintenancePage {
    constructor(ctx) {
        this.ctx = ctx;
        this.updating = false;
        this.busy = false;
        this.poll = 0;
        this.watch = 0;     // look again a few times after "Back up now"
        const page = new Adw.PreferencesPage();

        this.updGroup = new Adw.PreferencesGroup({title: 'Updates',
            description: 'Fedora’s updates are installed once a day. Kernel and desktop updates ' +
                'take effect when you restart.'});
        this.updRow = new Adw.SwitchRow({title: 'Install updates automatically'});
        this.updRow.connect('notify::active', () => {
            if (!this.updating) this.change(['updates', this.updRow.get_active() ? 'on' : 'off']);
        });
        this.updGroup.add(this.updRow);
        page.add(this.updGroup);

        this.bakGroup = new Adw.PreferencesGroup({title: 'Backups',
            description: 'Your files (/home) and the system settings (/etc), once a day, encrypted. ' +
                'Restore with: sudo level-up-maintenance backup restore (docs/maintenance.md).'});
        this.bakRow = new Adw.SwitchRow({title: 'Back up every day'});
        this.bakRow.connect('notify::active', () => {
            if (!this.updating) this.change(['backup', this.bakRow.get_active() ? 'on' : 'off']);
        });
        this.folderRow = new Adw.ActionRow({title: 'Backup folder', subtitle_selectable: true});
        this.folderBtn = new Gtk.Button({label: 'Change…', valign: Gtk.Align.CENTER});
        this.folderBtn.connect('clicked', () => this.chooseFolder());
        this.folderRow.add_suffix(this.folderBtn);
        this.diskRow = new Adw.ActionRow({title: 'The backup is on the same disk as your files',
            subtitle: 'It helps when files are deleted or damaged, not when the disk fails or the ' +
                'computer is lost. Choose a folder on another drive.'});
        this.diskRow.add_prefix(new Gtk.Image({icon_name: 'dialog-warning-symbolic'}));
        this.lastRow = new Adw.ActionRow({title: 'Last backup'});
        this.nowBtn = new Gtk.Button({label: 'Back up now', valign: Gtk.Align.CENTER});
        this.nowBtn.connect('clicked', () => this.change(['backup', 'now']));
        this.spinner = new Adw.Spinner({valign: Gtk.Align.CENTER, visible: false});
        this.lastRow.add_suffix(this.spinner);
        this.lastRow.add_suffix(this.nowBtn);
        for (const r of [this.bakRow, this.folderRow, this.diskRow, this.lastRow]) this.bakGroup.add(r);
        page.add(this.bakGroup);

        ctx.mark('maintenance:updates', this.updRow);
        ctx.mark('maintenance:backup', this.bakRow);
        ctx.mark('maintenance:now', this.nowBtn);
        ctx.mark('maintenance:folder', this.folderBtn);

        page.connect('map', () => this.refresh());
        page.connect('unmap', () => this.stopPoll());
        this.widget = page;
        this.refresh();
    }

    // One change at a time. While it runs (the password window, then the helper) the
    // rows are greyed out and keep what was clicked; the real state comes back after.
    change(args) {
        if (this.busy) return;
        this.busy = true;
        this.sensitivity();
        if (GLib.getenv('LEVEL_UP_SETTINGS_DEBUG')) printerr(`maintenance: ${args.join(' ')}`);
        m.run(args, r => {
            this.busy = false;
            if (r.ok && args[1] === 'now') this.watch = 5;
            this.ctx.toast(r.message);
            this.refresh();
        });
    }

    chooseFolder() {
        const dialog = new Gtk.FileDialog({title: 'Choose the backup folder', modal: true});
        dialog.select_folder(this.ctx.win, null, (d, res) => {
            let path = null;
            try {
                path = d.select_folder_finish(res)?.get_path();
            } catch {
                return;     // closed without a choice
            }
            if (path) this.change(['backup', 'folder', path]);
        });
    }

    stopPoll() {
        if (this.poll) GLib.source_remove(this.poll);
        this.poll = 0;
    }

    sensitivity() {
        const {updates: u, backup: b} = this.st;
        this.updRow.set_sensitive(!this.busy && !!u.installed);
        this.bakRow.set_sensitive(!this.busy && !!b.installed);
        this.folderBtn.set_sensitive(!this.busy && !!b.installed && !b.running);
        this.nowBtn.set_sensitive(!this.busy && !!b.folder && !b.running);
        this.spinner.set_visible(!!b.running || this.busy);
    }

    refresh() {
        if (this.busy) return;
        const st = this.st = m.state();
        const u = st.updates;
        const b = st.backup;
        this.updating = true;
        if (!st.available) {
            this.updGroup.set_description(`Not available: ${st.error}. Run the Level-Up installer again.`);
        }
        this.updRow.set_active(!!u.enabled);
        this.updRow.set_subtitle(m.updatesText(u));
        this.bakRow.set_active(!!b.enabled);
        this.bakRow.set_subtitle(m.backupSwitchText(b));
        this.folderRow.set_subtitle(st.available ? m.folderText(b) : '');
        this.diskRow.set_visible(!!b.same_disk && (b.enabled || !!b.folder));
        const last = m.lastBackupText(b);
        this.lastRow.set_subtitle(last.text);
        if (last.ok) this.lastRow.remove_css_class('error');
        else this.lastRow.add_css_class('error');
        this.sensitivity();
        this.updating = false;
        // While a backup or a check runs, look again every 2 seconds.
        if (this.watch > 0) this.watch--;
        if ((b.running || u.running || this.watch > 0) && !this.poll) {
            this.poll = GLib.timeout_add_seconds(GLib.PRIORITY_DEFAULT, 2, () => {
                this.poll = 0;
                this.refresh();
                return GLib.SOURCE_REMOVE;
            });
        }
    }
}
