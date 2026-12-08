// Power modes from power-profiles-daemon, over D-Bus (never powerprofilesctl).
import Gio from 'gi://Gio';
import GLib from 'gi://GLib';

const NAME = 'org.freedesktop.UPower.PowerProfiles';
const PATH = '/org/freedesktop/UPower/PowerProfiles';

export const PROFILES = [
    ['power-saver', 'Power saver', 'Longer battery life, slower'],
    ['balanced', 'Balanced', 'The usual'],
    ['performance', 'Performance', 'Faster, louder and warmer'],
];

function call(method, params, type) {
    const bus = Gio.bus_get_sync(Gio.BusType.SYSTEM, null);
    return bus.call_sync(NAME, PATH, 'org.freedesktop.DBus.Properties', method, params,
        type ? new GLib.VariantType(type) : null, Gio.DBusCallFlags.NONE, 5000, null);
}

// {available, active, profiles: [names], driver, degraded, error}
export function state() {
    try {
        const all = call('GetAll', new GLib.Variant('(s)', [NAME]), '(a{sv})').recursiveUnpack()[0];
        const profiles = (all.Profiles ?? []).map(p => p.Profile);
        const driver = all.Profiles?.[0]?.Driver ?? '';
        return {available: true, active: all.ActiveProfile, profiles, driver,
            degraded: all.PerformanceDegraded ?? '', error: ''};
    } catch (e) {
        return {available: false, active: '', profiles: [], driver: '', degraded: '',
            error: e.message.replace(/^GDBus\.Error:[^:]*:\s*/, '')};
    }
}

export function set(profile) {
    call('Set', new GLib.Variant('(ssv)', [NAME, 'ActiveProfile', new GLib.Variant('s', profile)]));
}
