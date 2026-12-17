# Goal: StayTillDone keeps the Mac awake exactly as long as asked, says so honestly, and costs nothing while it waits

StayTillDone climbs a ladder with pstack's poteto-mode Hillclimb. Each rung has a number from `scripts/score`, measured against the model's own rules, what `pmset` reports on the same Mac, and the cost of an empty AppKit status-item app. A rung counts only on a commit where `scripts/verify.sh` passes.

| Rung | Name | Law | Score | Baseline | Frontier |
|---|---|---|---|---|---|
| R0 | Gate | All three | `scripts/verify.sh` passes: tests, an arm64 release build, no third-party package, and no secret, home path, hostname or agent in a commit | yes | yes |
| R1 | Rules | Never wrong | rules of the session model held by a seeded property test in the `Properties` suite, of the 5 below | 5/5 | 5/5 |
| R2 | Package | Never wrong | checks the packaged `dist/StayTillDone.app` passes (`--device`): it builds, its signature verifies, bundle id `me.arianpradana.staytilldone`, no Dock icon, version from `package.json`, the minimum macOS that `apps/app/Package.swift` targets | 6/6 | 6/6 |
| R3 | Assertion | Never wrong | `pmset -g assertions` (`--device`): with a session, exactly one assertion is held by the app's own pid, named StayTillDone, of the right type; the app has no child process; with no session it holds none | 5/5 | 5/5 |
| R4 | Start | Never slow | milliseconds from launch to the assertion held (`--device`), lower is better | 107 ms | under 100 ms |
| R5 | Floor | Never slow | with a session running and idle (`--device`): physical footprint under 20 MB, CPU under 0.05%, wakeups at most 0.1 a second | 12.1 MB, 0.01%, 0.30 wakeups a second (2/3) | 3/3 |
| R6 | Versus | Never slow | `--versus`: StayTillDone beside the app it replaces, holding a session, over the same idle window: footprint, idle CPU, idle wakeups, and one process against its helpers | not measured | 4/4 |
| R7 | Taste | A person | the owner signs off on the icon, the menu and the settings window in a light and a dark menu bar | manual | the owner's yes |

The Baseline column came from the first Mac pass, on 17 December 2026 at commit `9620b2c` on an Apple M4 with macOS 27.2: `scripts/score --no-gate` and `--device` with the installed app quit, and `scripts/bench` (median of 5 fresh launches, 20 s idle). It is never overwritten. Two rungs start above their frontier: R4 launches to the assertion in 107 ms (`scripts/score` read 110 ms) against under 100 ms, and R5 idles at 0.30 wakeups a second against at most 0.1. R6 is not measured: it needs the app StayTillDone replaces running a session, and none is installed.

Every rung serves one of three laws: the code is never wrong, never leaks, and is never slow. The gate holds the leak law: gitleaks over every commit, no home path or hostname in a tracked file, and no third-party package, so there is no dependency to audit. The app reads only the battery's charge and its power source, which is not personal data, and makes no network call.

Climb in order: a rung above an unmet one does not count. Speed rungs start after R1 to R3 reach their frontiers. Agents stop at R7 and hand the owner screenshots.

## The model's rules (R1)

Each rule is one `@Test` in a `@Suite struct Properties` under `apps/app/Tests/StayCoreTests/`, named exactly as below. It checks the rule over many generated inputs from a fixed seed, not one example.

1. `time left never leaves the session's own length`: for any clock, even one set back, the time left is between 0 and the session's length.
2. `a timed session ends when its length has passed on the wall clock`: a session is over exactly from its start plus its length on, so time asleep counts.
3. `one assertion holds the Mac awake while a session runs`: there is an assertion exactly while a session runs, the display type unless the display may sleep, then the system type.
4. `a stop rule fires only on its own condition`: the battery rule fires below its level on battery power, never on a charger, and Low Power Mode and screen lock each fire only on their own condition.
5. `until quit ignores the stop rules`: a session that lasts until the app quits never stops by a rule, and an indefinite session does.

## Measuring

- `scripts/score --no-gate` measures R1 in seconds and runs anywhere with Swift 6.2. `--device` adds R2 to R5: it launches the packaged app several times, so run it on an idle Mac with the installed StayTillDone quit. `--versus` adds R6 and needs the app it replaces running a session, found by `VERSUS_PIDS` (its process ids) or `VERSUS_APP` (the path to its executable).
- `scripts/mutants` proves each R1 test can fail: it breaks the model on purpose, once per rule, and a test must catch every break.
- A speed claim needs at least 6 interleaved runs through `scripts/bench`, each from a fresh `scripts/bundle.sh` of the same commit, with the commits written down. One `scripts/score --device` run is a baseline, not a claim that a change is faster.
- Where to look: for R1, the rule above and `apps/app/Sources/StayCore`. For R2, `scripts/bundle.sh`. For R3, `Assertion.swift` and `pmset -g assertions`. For R4, `main.swift` and `Controller.launch()`. For R5, `sample <pid> 5` and `footprint <pid>` on the running app. For R6, the numbers the score prints for both apps.
- Never edit `scripts/score` to raise a number.

## Sources of truth

In order of trust:

1. What macOS reports on the same Mac at the same moment: `pmset -g assertions`, `pmset -g batt`, and `top`, `footprint` and `sample` for the cost.
2. Apple's IOKit headers: `IOPMLib.h` for the assertion types, `IOPSKeys.h` for the power source keys.
3. `Signature.swift`, the menubar standard shared by the maker's menubar apps.
4. The README and `AGENTS.md`.

Every intended difference from a rule here goes in `docs/DEVIATIONS.md`, with the reason.

## Out of scope

- Closed-lid mode. It needs root and a helper that polls, which is where the other apps' worst bugs live.
- Triggers by app, display, network, drive or schedule.
- Notarizing, uploading or publishing the app. The owner does that on his Mac.
- Changing `Signature.swift` or `Glyphs.swift` on their own, without the other menubar apps.

## Direction for the maker's menu bar apps

This app is one of the maker's menu bar apps, which share a signature, a brand and a Swift guideline. The owner set their direction on 17 December 2026:

- The next apps rebuild third-party Mac apps he installs, in this order: a menu bar organizer that hides and arranges menu bar items, a window manager that snaps and resizes windows from the keyboard, a keep-awake app that keeps the Mac awake for a set time, and an audio device switcher that keeps the preferred microphone, speakers and alert-sound device selected when another device connects or takes over.
- Agents study a closed app with REA (morluto/rea) and may decompile it to learn how a feature works. They write every line themselves, copy no code or assets, and stop when the app's licence forbids looking inside it. An open-source app is read from its source instead.
- Every app, this one included, aims at two speed bars: it beats the app it replaces, side by side on the same Mac, and it starts in under 100 ms and idles under 20 MB with 0% CPU. A benchmark run stays quick.
- Every app ships free, signed and notarized, on GitHub Releases.
