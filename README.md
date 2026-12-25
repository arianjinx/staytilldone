<p><img src="docs/icon.png" width="96" height="96" alt="StayTillDone icon"></p>

# StayTillDone

macOS menu bar app that keeps your Mac awake for a set time or until you stop it. One native Swift binary.

StayTillDone keeps your Mac awake until the job is done. Pick a length from the menu bar: indefinitely, 15 minutes, 1 hour, 2 hours, or until StayTillDone quits. The Mac stays awake and the display stays on, or you can let the display sleep.

It holds one power assertion inside its own process, so `pmset -g assertions` shows StayTillDone and nothing else keeping the Mac awake. It starts no helper process, asks for no administrator password and runs no timer that polls. The countdown follows the wall clock, so time asleep counts, and it is checked again on every wake.

## Install

1. Download `StayTillDone-<version>.dmg` from the [latest release](https://github.com/arianjinx/staytilldone/releases/latest).
2. Open the DMG and drag StayTillDone onto the Applications folder.
3. Open StayTillDone from Applications. Its cup icon appears in the menu bar.

StayTillDone needs macOS 13 or later on a Mac with Apple silicon. Each release is signed and notarized by Apple, so it opens with no warning. On its first run it adds itself to System Settings › General › Login Items & Extensions (Login Items on macOS 13 and 14), so it starts each time you log in. Turn that off with Start at Login in its menu.

## Use

Open the menu and choose a length. The icon fills while a session runs. The menu shows when it ends and how long is left, and Stop Keeping Awake ends it.

With the menu open, the keyboard works too: ⌘1 to ⌘5 pick a length from the top, ⌘. stops, and ⌘D lets the display sleep.

Settings, from the menu, holds the stop rules. A rule ends the session by itself:

| Rule | Ends the session when |
| --- | --- |
| Battery | the battery falls below 10, 15, 20, 30 or 50 percent while on battery power. On by default at 20. |
| Low Power Mode | Low Power Mode turns on. Off by default. |
| Screen lock | the screen locks. Off by default. |

"Until StayTillDone quits" ignores the rules, because you asked it to stay. The menu says why the last session ended.

StayTillDone has no closed-lid mode. Keeping a closed MacBook awake needs an administrator password, and this app asks for none.

It is in English, Indonesian, German, Spanish, French, Japanese and Simplified Chinese.

## Permissions

StayTillDone asks for no permissions. It reads the battery level, the power source, Low Power Mode and the screen lock state, and makes no network connections.

## Uninstall

1. Open the StayTillDone menu and turn off Start at Login.
2. Choose Quit StayTillDone from the same menu.
3. Drag StayTillDone from Applications to the Trash.
4. To remove its settings too, run:

   ```sh
   defaults delete me.arianpradana.staytilldone
   ```

## Build from source

You need a Mac with Apple silicon, Xcode with Swift 6.2 or later, and [Bun](https://bun.sh).

```sh
bash .agents/setup
bun run install:app
```

`bun run install:app` builds `dist/StayTillDone.app`, copies it to Applications and opens it. It needs a Developer ID or Apple Development certificate. Without one, run `scripts/bundle.sh` and open the app in `dist/`. `scripts/release.sh` builds the DMG for a release. [AGENTS.md](AGENTS.md) lists every command and how the code is laid out, [GOAL.md](GOAL.md) holds the goals the project measures itself against, and [docs/DEVIATIONS.md](docs/DEVIATIONS.md) says where StayTillDone departs from them.

## Contributing

This is a personal project. Open an issue before you send a pull request.

## License

[MIT](LICENSE), © 2026 Arian Pradana.

Made by [arianjinx](https://arianpradana.me).
