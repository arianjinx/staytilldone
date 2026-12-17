import Foundation
import StayCore
import Testing

private func source(_ state: String, current: Int, max: Int, type: String = "InternalBattery") -> [String: Any] {
  ["Type": type, "Power Source State": state, "Current Capacity": current, "Max Capacity": max, "Is Charging": false]
}

@Test func `a battery source reads its percent and whether it runs on battery`() {
  #expect(PowerReading.parse(source("Battery Power", current: 42, max: 100)) == PowerReading(percent: 42, onBattery: true))
  #expect(PowerReading.parse(source("AC Power", current: 5, max: 6)) == PowerReading(percent: 83, onBattery: false))
}

@Test func `a source that is not the internal battery reads nothing`() {
  #expect(PowerReading.parse(source("AC Power", current: 100, max: 100, type: "UPS")) == nil)
  #expect(PowerReading.parse(source("Battery Power", current: 50, max: 0)) == nil)
  #expect(PowerReading.parse(["Type": "InternalBattery"]) == nil)
}

@Test func `a percent stays between 0 and 100`() {
  #expect(PowerReading.parse(source("Battery Power", current: 120, max: 100))?.percent == 100)
  #expect(PowerReading.parse(source("Battery Power", current: -5, max: 100))?.percent == 0)
}
