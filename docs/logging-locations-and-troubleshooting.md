# Logs and Troubleshooting

Where Level-Up writes its logs, and what to try when something goes wrong.

## Logs

| Log | Where | What is in it |
|---|---|---|
| Installer | `~/.local/state/level-up/install-<date-time>.log` | Every command the installer ran and its full output. The newest 10 are kept. |
| Sway | `~/.local/state/level-up/sway.log` | Sway and everything it starts (Waybar, Mako) in this session. The session before is `sway.log.old`. |
| Login screen | `sudo journalctl -b -u greetd` | greetd and tuigreet, for the current boot. |
| Everything else | `journalctl -b --user` (your apps), `journalctl -b` (the system) | systemd's journal. |

## Common problems

- **The installer stopped with an error.** It prints the end of its log and the log's path. Fix the cause (often the network), then run it again: `~/.local/share/level-up/install.sh`. Steps that already worked are skipped.
- **The login screen does not appear after a restart.** Log in on another console (`Ctrl+Alt+F2`) and check `sudo journalctl -b -u greetd` and `systemctl get-default` (should say `graphical.target`).
- **You log in, but you are back at the login screen.** Sway did not start. Read `~/.local/state/level-up/sway.log` (log in on `Ctrl+Alt+F2` to see it).
- **The colors look wrong or old.** Apply the theme again: `level-up-theme apply level-up` (or your theme).
- **"you edited … so it was kept".** Compare your file with the `.level-up-new` file next to it, merge what you want, then delete the `.level-up-new` file.
