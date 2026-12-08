// Level-Up Settings: displays, appearance, keyboard shortcuts, power, maintenance. Design: docs/settings-app.md
// Run through bin/level-up-settings (gjs -m). With a command (displays, keys, ...) it
// works without a window; otherwise it opens the window (--page displays|appearance|keys|power|maintenance).
import System from 'system';
import * as cli from './cli.js';

const args = System.programArgs;

if (cli.COMMANDS.includes(args[0])) {
    System.exit(cli.main(args));
} else if (args[0] === '--help' || args[0] === '-h') {
    print('Usage: level-up-settings [--page displays|appearance|keys|power|maintenance]\n' +
        '       level-up-settings displays|workspace|keys|idle|power|updates|backup ...  (docs/settings-app.md)');
} else {
    const i = args.indexOf('--page');
    const {start} = await import('./ui/window.js');
    System.exit(start(i >= 0 ? args[i + 1] : null));
}
