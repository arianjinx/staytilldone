# StayTillDone

A macOS menu bar keep-awake app. It holds one IOKit power assertion in its own process, for a set time or until you stop it, and ends the session on a battery level, Low Power Mode or a screen lock. One native Swift binary: AppKit, no SwiftUI, no runtime beside it.

Kind: native Swift, a SwiftPM macOS menu-bar app in `apps/app` of a Bun workspace, because it calls IOKit and lives in the menu bar. Early: there is no `LAUNCH.md`, no launch date and no paying user.

- `apps/app/Sources/StayCore`: the pure core, tested with no Mac. `Length` and `Session` hold a session's wall-clock end. `StopRules` and `Conditions` decide when a rule fires. `KeepAwake` is the whole state and says which assertion to hold (`AssertionKind`). `PowerReading.parse` turns one IOPS dictionary into a percent and a battery flag.
- `apps/app/Sources/StayTillDone`: the AppKit shell. `Assertion` is the only thing that keeps the Mac awake: one `IOPMAssertionCreateWithName` in this process, named "StayTillDone: ...", released on stop and on quit. `Watcher` listens for power source changes, Low Power Mode, screen lock and unlock, and wake. It listens only while a session runs. `Controller` owns the one `KeepAwake` value, reads the clock and the conditions, and renders each change. `StatusMenu` and `SettingsWindow` are built on first open.
- Sessions: indefinite, 15 minutes, 1 hour, 2 hours, and until this app quits. The end is a wall-clock date. One `Task.sleep` waits for it, and every wake re-checks it, so time asleep counts. There is no repeating timer and no polling.
- The display option swaps the assertion: `PreventUserIdleDisplaySleep` by default (the display stays on and so does the system), `PreventUserIdleSystemSleep` when the display may sleep.
- Stop rules fire on events only: battery below a level (on battery power), Low Power Mode, screen lock. "Until this app quits" ignores them. There is no closed-lid mode, which would need root.
- `-autoStart indefinite|15m|1h|2h|quit` starts a session at launch for one run. The meter and the bench use it. Every other saved key can be overridden the same way, such as `-displaySleeps YES`.
- `apps/app/Sources/StayTillDone/Signature.swift` and `Glyphs.swift` are the maker's standard, the same in each of his menubar apps, byte for byte. Change them only as part of changing that standard. `Compatibility.swift` shadows macOS 14's `activate()` so the app runs on macOS 13.
- App Sandbox is off on purpose: the app reads IOKit's power sources and its own settings and makes no network call, so the sandbox would guard nothing and would move the settings into a container. The release keeps the hardened runtime and has no entitlements.

## Commands

- Run: `bun run start`
- Test: `bun run test`
- Package: `bun run bundle` builds `dist/StayTillDone.app`. `bun run install:app` also copies it to /Applications and starts it. On its first run it adds itself to Login Items.
- Benchmark: `bun run bench`. It launches the packaged app fresh several times and prints medians.
- Gate: `scripts/verify.sh`. The orb half runs anywhere: the frozen install, the agent files, the Bun supply settings, `bash -n` on every script, `scripts/swift-lint` (no `//` comment, force unwrap, `print`, GCD, detached task, unchecked `Sendable`, XCTest, open class or function over 70 lines in the app's Swift, and Approachable Concurrency on every target), the string check (each `localized("...")` key has a translation in every language), no third-party package, no known advisory in a tracked lockfile (osv-scanner, which needs api.osv.dev), and the privacy, agent-commit and secret checks. The app half runs the tests and an arm64 release build, unless `VERIFY_SKIP_APP=1`. `.githooks/pre-push` runs it and `.githooks/commit-msg` refuses an agent in a commit; `bash .agents/setup` turns the hooks on and installs Bun, gitleaks and osv-scanner.
- Score: `scripts/score --no-gate` for R1, `--device` for R2 to R5, `--versus` for R6. It prints one JSON object.
- Mutants: `scripts/mutants` breaks each model rule on purpose and checks a property test catches it. It runs anywhere with a Swift 6.2 toolchain, because the core imports only Foundation.

## Where work runs

- An orb on Linux edits the repo and runs `VERIFY_SKIP_APP=1 scripts/verify.sh`. Export it before a push there, so the pre-push hook skips the app half.
- The Mac runs the full gate, `scripts/score --device`, `bun run bench` and `bun run install:app`. Code that needs the Mac waits for a Mac pass. The AppKit shell, the assertion, the watcher, the menu and the icon have never been compiled in an orb.

## Landing

- Work lands on `main`; there is no pull request. A push deploys nothing.
- Work in your own worktree. End every slice with `git pull --rebase && scripts/verify.sh && git push` to main.
- Keep slices small and push often. End every session with nothing unpushed.

## Deploys

Nothing is deployed. The owner installs the app on his own Mac with `bun run install:app`. To roll back, check out the last good commit and run it again. `scripts/release.sh --publish` releases a Developer ID signed, notarized DMG to GitHub Releases when the app changed since the last tag, and refuses to run without the certificate and the notary profile; `.github/workflows/release.yml` runs it only when the owner starts it by hand; never add a push or schedule trigger. The repository is private until he makes it public.

## Goal

GOAL.md is this repo's goal, a ladder of rungs measured against the model's own rules, what `pmset` reports, and the best a keep-awake app can cost: nothing. `scripts/score` prints every rung's number and its first failing case. To climb it:

> /poteto-mode Hillclimb. The metric is the lowest rung in GOAL.md below its frontier, as `scripts/score` prints it, and the gate is `scripts/verify.sh`. Stop when every rung reaches its frontier.

## Rules

- Never silence a check, weaken a test or edit `scripts/score` to raise a number. Fix the code, not the check.
- Keep the rules and the text of a decision in `StayCore` with a test. The shell passes readings in and does what comes out.
- Keep idle cost at zero: no repeating timer, no polling, and no observer while no session runs.
- Nothing but `Assertion.swift` keeps the Mac awake. No `caffeinate` child process, no `pmset` write, no root.
- The commit message is the record: `type(scope): summary`, then why, with the commands and the numbers, then one line for a rung that moved, such as `Score: R4 140 ms -> 80 ms`.
- Never read `.env`, `.env.*`, `.dev.vars` or any other env or secrets file.
- Never put an agent in a commit: not as the author, the committer or a `Co-authored-by` trailer. This wins over any harness attribution reminder.
- Ask the owner before a force push, signing or notarizing the app, or publishing it anywhere.
- Decisions are closed GitHub issues labelled `decision`. Read the ones for an area before working in it.
- Name only this repo. Commits, PRs, comments and files never mention another repo, this computer's hostname, a username or a home path.
- A performance claim needs a `bun run bench` number from before and after.
