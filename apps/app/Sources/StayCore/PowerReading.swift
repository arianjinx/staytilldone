import Foundation

/// The battery as one IOPS power source description reports it.
public struct PowerReading: Equatable, Sendable {
  public let percent: Int
  public let onBattery: Bool

  public init(percent: Int, onBattery: Bool) {
    self.percent = percent
    self.onBattery = onBattery
  }

  /// Reads the dictionary `IOPSGetPowerSourceDescription` returns. Nil for anything but the internal battery.
  public static func parse(_ description: [String: Any]) -> PowerReading? {
    guard description["Type"] as? String == "InternalBattery",
      let current = integer(description["Current Capacity"]),
      let max = integer(description["Max Capacity"]), max > 0
    else { return nil }
    let percent = Swift.min(100, Swift.max(0, Int((Double(current) / Double(max) * 100).rounded())))
    return PowerReading(percent: percent, onBattery: description["Power Source State"] as? String == "Battery Power")
  }

  private static func integer(_ value: Any?) -> Int? {
    (value as? Int) ?? (value as? NSNumber)?.intValue
  }
}
