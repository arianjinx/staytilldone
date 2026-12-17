import Foundation

/// How long a session lasts.
public enum Length: String, CaseIterable, Sendable {
  case indefinite, quarterHour, hour, twoHours, untilQuit

  /// The span of a timed session, nil for the two that end by hand or on quit.
  public var seconds: TimeInterval? {
    switch self {
    case .quarterHour: 15 * 60
    case .hour: 60 * 60
    case .twoHours: 2 * 60 * 60
    case .indefinite, .untilQuit: nil
    }
  }

  /// The launch argument for `-autoStart`, which scripts use to start a session without a click.
  public init?(argument: String) {
    switch argument {
    case "indefinite": self = .indefinite
    case "15m": self = .quarterHour
    case "1h": self = .hour
    case "2h": self = .twoHours
    case "quit": self = .untilQuit
    default: return nil
    }
  }
}

/// The keys the menu answers to, with Command held, while it is open.
public enum MenuKey {
  public static let stop = "."
  public static let displaySleeps = "d"
  /// Settings… and Quit, which the shared menu footer owns.
  public static let footer = [",", "q"]

  /// 1 to 5, in the order the menu lists the lengths.
  public static func pick(_ length: Length) -> String {
    switch length {
    case .indefinite: "1"
    case .quarterHour: "2"
    case .hour: "3"
    case .twoHours: "4"
    case .untilQuit: "5"
    }
  }
}

/// One keep-awake session. Its end is a wall-clock date, so time asleep counts.
public struct Session: Equatable, Sendable {
  public let length: Length
  public let startedAt: Date

  public init(length: Length, startedAt: Date) {
    self.length = length
    self.startedAt = startedAt
  }

  public var endsAt: Date? { length.seconds.map { startedAt.addingTimeInterval($0) } }

  /// Seconds left, never below 0 and never above the session's own length, even if the clock was set back.
  public func remaining(at now: Date) -> TimeInterval? {
    guard let span = length.seconds, let end = endsAt else { return nil }
    return min(span, max(0, end.timeIntervalSince(now)))
  }

  /// Whole minutes left, rounded up, so the last seconds read as 1 and never as 0.
  public func minutesLeft(at now: Date) -> Int? { remaining(at: now).map { Int(($0 / 60).rounded(.up)) } }

  public func isOver(at now: Date) -> Bool { remaining(at: now) == 0 }
}
