// Lock and screen-off times: swayidle.conf. Pure text, no GTK.
import * as store from './store.js';
import * as sway from './sway.js';

export const DEFAULTS = {lock: 300, off: 600};
export const LOCK = 'swaylock -f -C ~/.config/level-up/theme/swaylock.conf';

function words(seconds) {
    if (!seconds) return 'never';
    const m = Math.round(seconds / 60);
    if (m >= 60 && m % 60 === 0) return m === 60 ? '1 hour' : `${m / 60} hours`;
    return m === 1 ? '1 minute' : `${m} minutes`;
}

// swayidle config for {lock, off} in seconds (0 = never). With the defaults this is
// exactly configs/level-up-settings/swayidle.conf (the installer's first copy).
export function swayidleConfig({lock, off}) {
    let t = '# Written by Level-Up Settings (Super+I > Power). Changes made here are replaced.\n' +
        `# Lock: ${words(lock)}. Screens off: ${words(off)}. The computer also locks before it\n` +
        '# sleeps (lid closed, Suspend) and on "loginctl lock-session".\n' +
        '# A full-screen window (a video, a call) or the eye in Waybar keeps the screen awake.\n';
    if (lock) t += `timeout ${lock} '${LOCK}'\n`;
    if (off) t += `timeout ${off} 'swaymsg "output * power off"' resume 'swaymsg "output * power on"'\n`;
    t += `before-sleep '${LOCK}'\n`;
    t += `lock '${LOCK}'\n`;
    return t;
}

export const LOCK_CHOICES = [60, 120, 180, 300, 600, 900, 1800, 0];
export const OFF_CHOICES = [120, 300, 600, 900, 1800, 3600, 0];
export const label = s => (s ? words(s) : 'Never').replace(/^./, c => c.toUpperCase());

// Save the times, write swayidle.conf and restart swayidle in the session.
export function apply(settings) {
    store.save(settings);
    store.writeText('swayidle.conf', swayidleConfig(settings.idle));
    sway.run(['pkill', '-x', 'swayidle']);
    return sway.swaymsg(`exec swayidle -w -C '${store.path('swayidle.conf')}'`);
}
