import Foundation

/// Which power assertion holds the Mac awake.
public enum AssertionKind: Equatable, Sendable {
  /// The system stays awake and the display may sleep.
  case system
  /// The display stays on, which keeps the system awake too.
  case display
}

/// The whole keep-awake state: the session, the stop rules and the display option. It reads no clock
/// and no event; the shell passes in the time and the conditions.
public struct KeepAwake: Sendable {
  public private(set) var session: Session?
  public var rules: StopRules
  public var displaySleeps: Bool

  public init(rules: StopRules = .standard, displaySleeps: Bool = false) {
    self.rules = rules
    self.displaySleeps = displaySleeps
  }

  /// The one assertion to hold now, or nil while there is no session.
  public var assertionKind: AssertionKind? {
    guard session != nil else { return nil }
    return displaySleeps ? .system : .display
  }

  /// When the shell must look again: the end of a timed session.
  public var deadline: Date? { session?.endsAt }

  /// Starts a session, replacing the one that runs.
  public mutating func start(_ length: Length, at now: Date) {
    session = Session(length: length, startedAt: now)
  }

  public mutating func stop() { session = nil }

  /// Takes the shell's report of whether macOS granted the assertion. A refusal ends the session and says
  /// so, so the menu never shows a session that nothing holds awake.
  public mutating func granted(_ held: Bool) -> StopReason? {
    guard !held, session != nil else { return nil }
    stop()
    return .refused
  }

  /// Ends the session when its time is up or a rule fires, and says why. A session that lasts until the
  /// app quits ignores the rules: the person asked for it to stay.
  public mutating func check(_ conditions: Conditions, at now: Date) -> StopReason? {
    guard let session else { return nil }
    if session.isOver(at: now) {
      stop()
      return .timer
    }
    guard session.length != .untilQuit, let reason = rules.reason(for: conditions) else { return nil }
    stop()
    return reason
  }
}
