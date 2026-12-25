# StayTillDone

A macOS menu bar keep-awake app. It holds one IOKit power assertion in its own process, for a set time or until you stop it, and ends the session on a battery level, Low Power Mode or a screen lock. One native Swift binary: AppKit, no SwiftUI, no runtime beside it.

Kind: desktop app in native Swift, a SwiftPM macOS menu-bar app in `apps/app` of a Bun workspace, because it calls IOKit and lives in the menu bar. Early: `LAUNCH.md` is at Stage 4 (`Build, public as a small bet`, free on GitHub Releases at `v1.1.0`, no paying user).

- `apps/app/Sources/StayCore`: the pure core, tested with no Mac. `Length` and `Session` hold a session's wall-clock end. `StopRules` and `Conditions` decide when a rule fires. `KeepAwake` is the whole state and says which assertion to hold (`AssertionKind`). `PowerReading.parse` turns one IOPS dictionary into a percent and a battery flag.
- `apps/app/Sources/StayTillDone`: the AppKit shell. `Assertion` is the only thing that keeps the Mac awake: one `IOPMAssertionCreateWithName` in this process, named "StayTillDone: ...", released on stop and on quit. `Watcher` listens for power source changes, Low Power Mode, screen lock and unlock, and wake. It listens only while a session runs. `Controller` owns the one `KeepAwake` value, reads the clock and the conditions, and renders each change. `StatusMenu` and `SettingsWindow` are built on first open.
- Sessions: indefinite, 15 minutes, 1 hour, 2 hours, and until this app quits. The end is a wall-clock date. One `Task.sleep` waits for it, and every wake re-checks it, so time asleep counts. There is no repeating timer and no polling.
- The display option swaps the assertion: `PreventUserIdleDisplaySleep` by default (the display stays on and so does the system), `PreventUserIdleSystemSleep` when the display may sleep.
- Stop rules fire on events only: battery below a level (on battery power), Low Power Mode, screen lock. "Until this app quits" ignores them. There is no closed-lid mode, which would need root.
- `-autoStart indefinite|15m|1h|2h|quit` starts a session at launch for one run. The meter and the bench use it. Every other saved key can be overridden the same way, such as `-displaySleeps YES`.
- `apps/app/Sources/StayTillDone/Signature.swift` and `Glyphs.swift` are the maker's standard, the same in each of his menubar apps, byte for byte. Change them only as part of changing that standard. `Compatibility.swift` shadows macOS 14's `activate()` so the app runs on macOS 13.
- App Sandbox is off on purpose: the app reads IOKit's power sources and its own settings and makes no network call, so the sandbox would guard nothing and would move the settings into a container. The release keeps the hardened runtime and has no entitlements.

## Commands

- Machine check: `scripts/where` (run at session start to see whether this is Antigravity, an Amp orb, Linux, or macOS)
- Run: `bun run start`
- Test: `bun run test`
- Package: `bun run bundle` builds `dist/StayTillDone.app`. `bun run install:app` also copies it to /Applications and starts it. On its first run it adds itself to Login Items.
- Benchmark: `bun run bench`. It launches the packaged app fresh several times and prints medians.
- Gate: `scripts/verify.sh`. The Linux half runs anywhere: `bash -n` on every script, the frozen offline install, the Bun supply settings, the agent files (`CLAUDE.md`, `.agents/environment.json`, `.cursor/environment.json`, `.claude/settings.json`, `scripts/where`), `scripts/swift-lint` (no `//` comment, force unwrap, `print`, GCD, detached task, unchecked `Sendable`, XCTest, open class or function over 70 lines in the app's Swift, and Approachable Concurrency on every target), the string check (each `localized("...")` key has a translation in every language), no third-party package, the Ship manifest check, the Supply download/workflow check, no known advisory in a lockfile that differs from `origin/main` (osv-scanner, which needs api.osv.dev), and the privacy, agent-commit and secret checks. The Mac half runs `swift test` and an arm64 release build. On Linux, the gate skips the Mac half automatically when no Swift or app asset files changed, and fails loudly if they did unless `VERIFY_SKIP_APP=1` is set for a Linux-only check. `.githooks/pre-push` runs it and `.githooks/commit-msg` refuses an agent in a commit; `bash .agents/setup` turns the hooks on and installs pinned Bun, gitleaks and osv-scanner.
- Score: `scripts/score --no-gate` for R1, `--device` for R2 to R5, `--versus` for R6. It prints one JSON object.
- Mutants: `scripts/mutants` breaks each model rule on purpose and checks a property test catches it. It runs anywhere with a Swift 6.2 toolchain, because the core imports only Foundation.

## Where work runs

Run `scripts/where` first and say which machine this is. Load the `arianjinx-mode` skill when this session has it. Antigravity and Amp share `.agents/setup`, `.githooks/`, `scripts/verify.sh` and `AGENTS.md`, while keeping harness-specific tooling separate so neither clashes with the other.

- **Antigravity cloud agent (Linux):** boots via `.agents/environment.json` -> `bash .agents/setup` (which installs pinned Bun, gitleaks, osv-scanner, hooks, and puts them first on `PATH` in a non-interactive `~/.bashrc`, as it does on every Linux machine). Uses `poteto-mode/references/agy-tools.md` (`invoke_subagent`, `update_steps`, project skills in `.agents/skills/`). Runs `scripts/verify.sh` directly for non-Swift work; Swift or asset edits need a Mac pass before landing (use `VERIFY_SKIP_APP=1 scripts/verify.sh` only to run the Linux checks).
- **Amp orb (Linux):** runs `bash .agents/setup`. Uses `poteto-mode/references/amp-tools.md`. Runs `scripts/verify.sh` directly for non-Swift work; export `VERIFY_SKIP_APP=1` before a push only when handing a Swift edit to a Mac pass.
- **Owner's Mac / Mac runner (macOS):** runs the full gate (`swift test` and arm64 release build), `scripts/score --device`, `bun run bench`, `bun run install:app` and `scripts/release.sh --publish`. Code that needs macOS waits for a Mac pass. The AppKit shell, the assertion, the watcher, the menu and the icon have never been compiled on Linux.

## Landing

- Work lands on `main`; there is no pull request. A push deploys nothing.
- Work in your own worktree. End every slice with `git pull --rebase && git push` (the pre-push hook runs the gate) to main.
- Keep slices small and push often. End every session with nothing unpushed.

## Deploys

There is no web deploy and no GitHub Actions deployment or release workflow (`.github/workflows/release.yml` was removed in `e792fe1`). Never add a GitHub Actions release workflow or release on a push.

The owner installs locally on his Mac with `bun run install:app`. To roll back, check out the last good commit and run `bun run install:app` again. Public releases go out from the owner's Mac with `scripts/release.sh --publish`, which builds a Developer ID signed, notarized DMG and uploads it to GitHub Releases when the app changed since the last tag, and refuses to run without the Developer ID certificate and the `notary` keychain profile. Ask the owner before signing, notarizing or publishing a public release.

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
