# Theme Manager tests

Run them in the test VM, never on your own machine (see `tests/vm/README.md`):

```bash
tests/theme-manager/run-in-vm.sh --install   # first time: installs the M1 packages in the VM
tests/theme-manager/run-in-vm.sh             # copy the working tree in, run everything
```

| File | What it does |
|---|---|
| `run.sh` | Unit tests in a sandbox (own config folders): golden files per theme, bad palettes, apply twice, switch back, `list`/`current`, reload hooks, `sway -C`, `fuzzel --check-config`, the home-path and user-name scan, ShellCheck |
| `live.sh` | Starts a headless Sway with all 8 apps, applies `level-up`, then `daylight` while everything runs. Checks screen pixels against each palette and that no app restarted. Saves before/after screenshots. Test VM only: it replaces the user's app configs |
| `run-in-vm.sh` | Runs both in the VM from this machine and copies the screenshots back |
| `golden/<theme>/` | Expected output per theme. `@LEVEL_UP_ROOT@` stands for the Level-Up folder |
| `fixtures/config/` | Small test configs, one per app, each with its one wiring line (see `docs/theme-manager.md`) |

After changing a template, run `tests/theme-manager/run.sh --update-golden` in the VM, copy `golden/` back, and check the diff by eye before committing.

`live.sh` needs, besides the M1 apps: `grim`, `jq`, `libnotify` (`notify-send`). `run-in-vm.sh --install` installs them in the VM.
