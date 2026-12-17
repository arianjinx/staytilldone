# Deviations

Intended differences from a rule in GOAL.md, with the reason.

## Apple silicon only

`dist/StayTillDone.app` holds an arm64 binary and no Intel slice, as in the maker's other menu bar apps. Intel Macs top out at macOS 26, and a Rosetta check would warn on newer macOS. To bring Intel back, add `--arch x86_64` to `scripts/bundle.sh` and test it on an Intel Mac.

## The minimum is macOS 13

`Signature.swift` calls `SMAppService` for Start at Login, which needs macOS 13. That file stays the same in every app, so StayTillDone cannot go below macOS 13 until the shared standard changes. Its macOS 14 call, `NSApp.activate()`, resolves to the shadow in `apps/app/Sources/StayTillDone/Compatibility.swift`.

## The first baseline comes from an orb

R1 ran in an orb on Linux, with Swift 6.2, because the core imports only Foundation. R2 to R6 need the packaged app and `pmset`, so their baselines wait for the first Mac pass.
