# Installer tests

Run them in the test VM, never on your own machine (see `tests/vm/README.md`).

```bash
tests/installer/vm-e2e.sh                 # full install test from snapshot clean-install
tests/installer/run-in-vm.sh              # unit and config tests (after an install, so the tools exist)
tests/installer/vm-e2e.sh --github develop  # the real one-liner, from GitHub
```

| File | What it does |
|---|---|
| `run.sh` | Unit tests for the installer helpers (config file rules, line edits, links), the desktop scripts with fake commands and a fake battery (battery alerts, screen-share picker, power menu, window switcher, screenshots), the desktop configs (Waybar modules, Thunar actions, swayidle, the screen-share and graphical-session wiring, icon codes), the OS and root checks, `setup.sh` cloning and updating from a git bundle (piped into bash, like the one-liner), the theme wiring line in every base config, no colors or fonts in base configs, config syntax (`sway -C`, `fuzzel --check-config`, `zsh -n`, Tmux, JSON, Alacritty, Fastfetch colors), every package name against Fedora's repositories, the settings app's GJS unit tests (`tests/settings-app/unit.js`: snapping, kanshi and Sway text, keys and clashes, swayidle text; needs `gjs`, so it runs in the VM), the home-path and user-name scan, ShellCheck |
| `run-in-vm.sh` | Copies the working tree into the VM and runs `run.sh` there |
| `vm-e2e.sh` | From `clean-install`: the one-liner as the VM user (through a git bundle of the current branch, or `--github <ref>`), `dnf repolist`, a second run that must change nothing, the same for a second user with another name, a check that neither user's files name the other, then a reboot to the login screen, a typed login for each user, and checks of the themed Sway session. Saves screenshots and logs. |

`vm-e2e.sh` gives both test users a random password for the login test. It is never printed or saved; set a new one (`sudo passwd <user>` over `vm.sh ssh`) if you need to log in on the VM's screen later.

ShellCheck is not part of Level-Up; install it in the VM for the lint check (`vm.sh ssh 'sudo dnf -y install ShellCheck'`), after taking any snapshot you want to keep clean.
