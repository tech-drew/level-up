# Test VM

A clean Fedora Server 45 virtual machine for testing the Level-Up installer. Everything runs as your normal user (libvirt session mode); no root needed.

## Needs

```bash
sudo dnf install virt-install virt-viewer
```

The Fedora Server 45 ISO (the netinstall is enough) from [fedoraproject.org/server](https://fedoraproject.org/server/download). Check its `CHECKSUM` file before use.

## Use

```bash
tests/vm/vm.sh create ~/Downloads/Fedora-Server-netinst-x86_64-45-1.4.iso
tests/vm/vm.sh start
tests/vm/vm.sh ssh
```

- `create` installs Fedora Server unattended (about 10-20 minutes), then takes the snapshot `clean-install`.
- `revert clean-install` puts the VM back to a fresh install in seconds. Use it before every install test.
- `snap <name>` / `snaps` take and list snapshots. `view` opens the screen (the VM has two virtual displays).
- `tests/vm/session.sh` drives a desktop session from here: `login <user>` types at the login screen, `run <user> <command>` runs a command inside the Sway session, `shot` and `vmshot` take screenshots, `keys` and `type` press keys, `unlock` and `password` type a fresh random password. See its header.
- The second virtual display only shows up in Sway when a viewer is attached, or with the kernel setting `video=Virtual-2:1280x800@60e` (`tests/desktop/vm-desktop.sh` adds it).

## What the VM is

| Setting | Default | Change with |
|---|---|---|
| Name | `level-up-test` | `VM_NAME` |
| Test user | `lvtest` (SSH key only, passwordless sudo) | `VM_USER` |
| CPUs / RAM / disk | 8 / 12 GB / 40 GB | `VM_CPUS`, `VM_RAM_MB`, `VM_DISK_GB` |
| SSH | `127.0.0.1:2222` | `VM_SSH_PORT` |
| SSH key | `~/.ssh/id_ed25519.pub`, else `~/.ssh/id_rsa.pub` | `VM_SSH_KEY` |
| Disk layout | LVM + XFS (no Btrfs), BIOS boot | `kickstart.ks.in` |

The test user deliberately has a different name from yours, so the installer is tested without any user-specific paths.

**Test only:** passwordless sudo lets scripts run unattended. Never use `kickstart.ks.in` for a real install.
