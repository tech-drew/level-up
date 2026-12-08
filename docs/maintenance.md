# Maintenance: automatic updates and backups

Level-Up keeps the machine up to date and backs up `/home` and `/etc` every day. Both are switched on and off in Level-Up Settings, on the **Maintenance** page. Milestone M5.

## What you get

| Feature | Default | How |
|---|---|---|
| Automatic updates | **On** | Fedora's `dnf5-plugin-automatic`. Its timer `dnf5-automatic.timer` checks once a day (06:00, plus up to an hour, or at the next boot if the machine was off) and installs all updates. It never restarts the machine: kernel and desktop updates take effect at your next restart. |
| Backups | **Off** until you turn them on | `restic` (Fedora package, written in Go). The timer `level-up-backup.timer` backs up `/home` and `/etc` once a day (or at the next boot if the machine was off). Each backup is encrypted and stores only what changed. |

Backups start off because they use disk space and you should choose where they go. With no folder chosen, they go to `/var/lib/level-up/backup` on the same disk: that protects against deleted or damaged files, not against a broken disk or a lost laptop. Choose a folder on another drive for that.

## Using it

**Level-Up Settings → Maintenance:**

- **Install updates automatically**: the switch turns `dnf5-automatic.timer` on or off. The row below shows the last check and its result.
- **Back up every day**: the switch turns `level-up-backup.timer` on or off. Turning it on the first time creates the backup in the chosen folder.
- **Backup folder**: **Change…** picks a folder (for example on a USB drive). If the folder already holds other files, the backup goes into a `level-up-backup` folder inside it.
- **Back up now** starts a backup at once; **Last backup** shows when, the result and how much was added.

Each change asks for your password (polkit, through the desktop's password prompt). Reading the state does not.

**Command line** (the same helper the window uses; changes need `sudo`):

```bash
level-up-maintenance status                       # both features, as JSON (no sudo)
sudo level-up-maintenance updates on|off
sudo level-up-maintenance backup on [FOLDER]      # create the backup if needed, start the timer
sudo level-up-maintenance backup off              # stop the timer (the backup stays)
sudo level-up-maintenance backup folder FOLDER    # use another folder
sudo level-up-maintenance backup now              # back up now (in the background)
sudo level-up-maintenance backup snapshots        # list the backups
sudo level-up-maintenance backup restore [--snapshot ID] [--path PATH]... --target DIR
sudo level-up-maintenance backup key              # print the backup password (keep it safe)
```

`level-up-settings updates [on|off]` and `level-up-settings backup [on|off|now|folder DIR]` do the same through the password prompt, for scripts in the desktop.

### Restoring files

Restore into a new folder, check the files, then copy back what you need:

```bash
sudo level-up-maintenance backup snapshots
sudo level-up-maintenance backup restore --path /home/USER/Documents/report.odt --target /var/tmp/restore
```

Restored files keep their owners and permissions. `--snapshot` defaults to the newest backup.

### The backup password

The backup is encrypted with a random password made on the machine the first time backups are turned on. It is stored in `/etc/level-up/backup.key` (readable by root only) and is never shown unless you ask (`backup key`). **Without it the backup cannot be read**: if the disk with `/etc` dies, so does the password. Save it in your password manager once backups are on.

## How it works

| File | What |
|---|---|
| `/usr/local/bin/level-up-maintenance` | The helper (bash). Root for changes; `status` works for anyone. Copied, not linked, from the Level-Up folder: root never runs code from a folder a user can edit. |
| `/usr/share/polkit-1/actions/org.levelup.maintenance.policy` | Lets Level-Up Settings run the helper through `pkexec` after your password (`auth_admin_keep`: one prompt covers five minutes). |
| `/etc/dnf/automatic.conf.d/50-level-up.conf` | dnf5-automatic settings: install the updates it finds (`apply_updates = yes`), never restart. Put your own changes in a later file (`60-mine.conf`); the installer replaces this one. |
| `/etc/systemd/system/level-up-backup.service`, `.timer` | The daily backup (`Persistent=true`, low CPU and disk priority). |
| `/etc/level-up/backup.conf` | The backup folder (`repository=...`). |
| `/etc/level-up/backup.key` | The backup password (root only, mode 600). |
| `/var/lib/level-up/backup-status.json` | The last backup's time, result, snapshot and size, for the window (readable by all; no secrets). |
| `/var/cache/level-up/restic` | restic's cache. |

**Each backup** (`level-up-maintenance backup run`, started by the timer):

1. Stops with a clear error if the folder holds no backup (for example, the USB drive is not plugged in). It never creates a new backup on its own, so it cannot fill the disk under an empty mount point.
2. `restic backup /home /etc --one-file-system --exclude-caches`, leaving out caches, the trash, container images, and the backup folder itself.
3. `restic forget --prune`, keeping 7 daily, 4 weekly and 12 monthly backups.
4. Writes the status file. The result is also in the journal: `journalctl -u level-up-backup`.

**The installer** (`maintenance` module) installs the two packages and the files above. On the first install it turns automatic updates on; after that it leaves both switches as you set them.

## Decisions

- **One root helper, called through `pkexec`** (D-022). A switch, a folder change or "Back up now" is one root action with one password prompt. The handoff's alternative (systemd's D-Bus API for the timers) works for the switches, but the folder change and the first backup still need root, so the helper is needed anyway; one path is simpler and the command line can test it.
- **Updates on, backups off by default** (D-022): updates fix security problems (NIST SP 800-53 SI-2); backups need a deliberate choice of folder (CP-9).
- **The password is made on the machine** and never leaves it unless the owner prints it. It is never in the Level-Up repository, the installer log or the window.
- **Local folders only.** restic can also back up to servers; that is not in the window.

## Packages (Fedora 45, checked with `dnf info` in the VM)

- `dnf5-plugin-automatic` 5.4.9 (updates repo; also updates `dnf5` to the same version). Pulls in no new Python: `python3-libdnf5` is already in Fedora Server's base install.
- `restic` 0.19.1 (fedora repo): one Go program, no dependencies.
- `pkexec` comes with `polkit` (already installed).

## Tests

- `tests/settings-app/unit.js`: the window's text for each state (last run, results, the same-disk warning, pkexec's "cancelled").
- `tests/installer/run.sh`: the package names, ShellCheck, the new files in the shipped-file scan.
- `tests/desktop/vm-desktop.sh --only maintenance`: the page opens; the switches go off and on through the password prompt; a backup runs from "Back up now" and from the timer (a test drop-in makes it fire within a minute); a deleted file comes back with `backup restore`.

## Not in M5

- Restoring from the window (the command line does it).
- Backups to a server (SFTP, S3) or with a passphrase you choose.
- A notification when a backup fails (the window and the journal show it).
