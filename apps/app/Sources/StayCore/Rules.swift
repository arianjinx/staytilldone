import Foundation

/// What the Mac is doing, as the events last reported it.
public struct Conditions: Equatable, Sendable {
  public var batteryPercent: Int?
  public var onBattery: Bool
  public var lowPowerMode: Bool
  public var screenLocked: Bool

  public init(batteryPercent: Int? = nil, onBattery: Bool = false, lowPowerMode: Bool = false, screenLocked: Bool = false) {
    self.batteryPercent = batteryPercent
    self.onBattery = onBattery
    self.lowPowerMode = lowPowerMode
    self.screenLocked = screenLocked
  }
}

/// Why a session ended before the person stopped it.
public enum StopReason: Equatable, Sendable {
  case timer
  case battery(below: Int)
  case lowPowerMode
  case screenLock
  /// macOS would not grant the power assertion.
  case refused
}

/// The events that end a session by themselves. Each rule is off or on; the battery rule also has a level.
public struct StopRules: Equatable, Sendable {
  public var batteryBelow: Int?
  public var lowPowerMode: Bool
  public var screenLock: Bool

  public static let batteryChoices = [10, 15, 20, 30, 50]
  public static let standard = StopRules(batteryBelow: 20, lowPowerMode: false, screenLock: false)

  public init(batteryBelow: Int?, lowPowerMode: Bool, screenLock: Bool) {
    self.batteryBelow = batteryBelow
    self.lowPowerMode = lowPowerMode
    self.screenLock = screenLock
  }

  /// Reads saved values: no saved battery level means the standard one, 0 means off, and a level that is
  /// not one of the choices means the standard one.
  public init(savedBattery: Int?, lowPowerMode: Bool?, screenLock: Bool?) {
    switch savedBattery {
    case nil: batteryBelow = Self.standard.batteryBelow
    case 0: batteryBelow = nil
    case let level? where Self.batteryChoices.contains(level): batteryBelow = level
    default: batteryBelow = Self.standard.batteryBelow
    }
    self.lowPowerMode = lowPowerMode ?? Self.standard.lowPowerMode
    self.screenLock = screenLock ?? Self.standard.screenLock
  }

  /// The battery level to save: 0 for off.
  public var savedBattery: Int { batteryBelow ?? 0 }

  /// The first rule that fires under `conditions`. The battery rule fires only on battery power,
  /// because a Mac on its charger is in no danger of running flat.
  public func reason(for conditions: Conditions) -> StopReason? {
    if let level = batteryBelow, conditions.onBattery, let percent = conditions.batteryPercent, percent < level {
      return .battery(below: level)
    }
    if lowPowerMode, conditions.lowPowerMode { return .lowPowerMode }
    if screenLock, conditions.screenLocked { return .screenLock }
    return nil
  }
}
