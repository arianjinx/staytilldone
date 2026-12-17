import IOKit
import IOKit.pwr_mgt
import StayCore

/// The one power assertion, held in this process under this app's name. `pmset -g assertions` lists it
/// by this app's pid. Nothing else keeps the Mac awake: no child process and no root.
final class Assertion {
  private var id = IOPMAssertionID(0)
  private var held: AssertionKind?

  /// Makes the held assertion match `kind` and says whether it does. Nil releases it.
  func hold(_ kind: AssertionKind?) -> Bool {
    guard kind != held else { return true }
    release()
    guard let kind else { return true }
    let type = (kind == .system ? "PreventUserIdleSystemSleep" : "PreventUserIdleDisplaySleep") as CFString
    var fresh = IOPMAssertionID(0)
    let result = IOPMAssertionCreateWithName(
      type, IOPMAssertionLevel(kIOPMAssertionLevelOn), "StayTillDone: keeping this Mac awake" as CFString, &fresh)
    guard result == kIOReturnSuccess else { return false }
    id = fresh
    held = kind
    return true
  }

  func release() {
    guard held != nil else { return }
    IOPMAssertionRelease(id)
    id = IOPMAssertionID(0)
    held = nil
  }
}
