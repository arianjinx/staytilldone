import Foundation
import StayCore

/// UserDefaults boundary. Launch arguments such as `-stopBattery 30` override any key for one launch.
enum Store {
  private static let defaults = UserDefaults.standard

  private enum Key {
    static let battery = "stopBattery"
    static let lowPower = "stopLowPower"
    static let screenLock = "stopScreenLock"
    static let displaySleeps = "displaySleeps"
    static let autoStart = "autoStart"
  }

  /// `integer(forKey:)` and `bool(forKey:)` also parse the strings that launch arguments arrive as.
  static var rules: StopRules {
    get {
      StopRules(
        savedBattery: defaults.object(forKey: Key.battery) == nil ? nil : defaults.integer(forKey: Key.battery),
        lowPowerMode: defaults.object(forKey: Key.lowPower) == nil ? nil : defaults.bool(forKey: Key.lowPower),
        screenLock: defaults.object(forKey: Key.screenLock) == nil ? nil : defaults.bool(forKey: Key.screenLock))
    }
    set {
      defaults.set(newValue.savedBattery, forKey: Key.battery)
      defaults.set(newValue.lowPowerMode, forKey: Key.lowPower)
      defaults.set(newValue.screenLock, forKey: Key.screenLock)
    }
  }

  static var displaySleeps: Bool {
    get { defaults.bool(forKey: Key.displaySleeps) }
    set { defaults.set(newValue, forKey: Key.displaySleeps) }
  }

  /// A session to start at launch, from `-autoStart 15m`. Scripts use it; nothing saves it.
  static var autoStart: Length? { defaults.string(forKey: Key.autoStart).flatMap(Length.init(argument:)) }
}
