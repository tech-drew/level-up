# shellcheck shell=bash
# Module "maintenance" (M5): automatic updates (dnf5-automatic) and daily backups of
# /home and /etc (restic), switched in Level-Up Settings. Design: docs/maintenance.md.
# The helper is copied to /usr/local/bin (root runs it; never a file a user can edit).

LU_PKGS_MAINT=(dnf5-plugin-automatic restic jq polkit)

mod_maintenance() {
    local s="$LEVEL_UP_ROOT/system/maintenance" first=0 before
    pkg_install "${LU_PKGS_MAINT[@]}"
    # The first install turns automatic updates on; later runs leave the switch alone.
    sudo test -f /etc/dnf/automatic.conf.d/50-level-up.conf || first=1
    sudo_install_file "$s/level-up-maintenance" /usr/local/bin/level-up-maintenance 755
    sudo_install_file "$s/org.levelup.maintenance.policy" \
        /usr/share/polkit-1/actions/org.levelup.maintenance.policy 644
    sudo_install_file "$s/50-level-up.conf" /etc/dnf/automatic.conf.d/50-level-up.conf 644
    before=$LU_CHANGES
    sudo_install_file "$s/level-up-backup.service" /etc/systemd/system/level-up-backup.service 644
    sudo_install_file "$s/level-up-backup.timer" /etc/systemd/system/level-up-backup.timer 644
    if (( LU_CHANGES > before )); then
        run sudo systemctl daemon-reload
    fi
    if (( first )); then
        run sudo systemctl enable --now dnf5-automatic.timer
        changed "automatic updates on (dnf5-automatic.timer)"
    else
        ok "automatic updates: $(systemctl is-enabled dnf5-automatic.timer 2>/dev/null || true)"
    fi
    ok "backups: $(systemctl is-enabled level-up-backup.timer 2>/dev/null || true) (Level-Up Settings, Maintenance)"
}
