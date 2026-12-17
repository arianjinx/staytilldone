import Foundation
import StayCore
import Testing

private let start = Date(timeIntervalSince1970: 1_800_000_000)

@Test func `a quarter hour session counts wall-clock time, so time asleep is spent`() {
  var state = KeepAwake()
  state.start(.quarterHour, at: start)
  #expect(state.session?.remaining(at: start.addingTimeInterval(60)) == 14.0 * 60)
  #expect(state.check(Conditions(), at: start.addingTimeInterval(14 * 60)) == nil)
  #expect(state.check(Conditions(), at: start.addingTimeInterval(16 * 60)) == .timer)
  #expect(state.session == nil)
  #expect(state.assertionKind == nil)
}

@Test func `a clock set back never gives a session more than its length`() {
  let session = Session(length: .hour, startedAt: start)
  #expect(session.remaining(at: start.addingTimeInterval(-7200)) == 3600)
}

@Test func `the display option picks the system assertion`() {
  var state = KeepAwake(displaySleeps: true)
  #expect(state.assertionKind == nil)
  state.start(.indefinite, at: start)
  #expect(state.assertionKind == .system)
  state.displaySleeps = false
  #expect(state.assertionKind == .display)
}

@Test func `starting a session replaces the one that runs and the deadline follows it`() {
  var state = KeepAwake()
  state.start(.hour, at: start)
  state.start(.twoHours, at: start.addingTimeInterval(100))
  #expect(state.deadline == start.addingTimeInterval(100 + 7200))
  state.start(.indefinite, at: start)
  #expect(state.deadline == nil)
}

@Test func `a rule that holds at the start ends the session on the first check`() {
  var state = KeepAwake(rules: StopRules(batteryBelow: 20, lowPowerMode: false, screenLock: false))
  state.start(.hour, at: start)
  #expect(state.session != nil)
  #expect(state.check(Conditions(batteryPercent: 10, onBattery: true), at: start) == .battery(below: 20))
}

@Test func `saved rules read back, and nothing saved means the standard rules`() {
  #expect(StopRules(savedBattery: nil, lowPowerMode: nil, screenLock: nil) == .standard)
  #expect(StopRules(savedBattery: 0, lowPowerMode: true, screenLock: true) == StopRules(batteryBelow: nil, lowPowerMode: true, screenLock: true))
  #expect(StopRules(savedBattery: 30, lowPowerMode: false, screenLock: false).batteryBelow == 30)
  #expect(StopRules(savedBattery: 33, lowPowerMode: false, screenLock: false).batteryBelow == 20)
  for level in StopRules.batteryChoices {
    #expect(StopRules(batteryBelow: level, lowPowerMode: false, screenLock: false).savedBattery == level)
  }
  #expect(StopRules(batteryBelow: nil, lowPowerMode: false, screenLock: false).savedBattery == 0)
}

@Test(arguments: [("indefinite", Length.indefinite), ("15m", .quarterHour), ("1h", .hour), ("2h", .twoHours), ("quit", .untilQuit)])
func `a launch argument names a session length`(argument: String, length: Length) {
  #expect(Length(argument: argument) == length)
}

@Test func `an unknown launch argument names no length`() {
  #expect(Length(argument: "3h") == nil)
}

@Test func `each menu item has its own key, and the lengths go 1 to 5 down the menu`() {
  let keys = Length.allCases.map(MenuKey.pick) + [MenuKey.stop, MenuKey.displaySleeps] + MenuKey.footer
  #expect(Set(keys).count == keys.count)
  #expect(Length.allCases.map(MenuKey.pick) == ["1", "2", "3", "4", "5"])
}

@Test func `minutes left round up to a whole minute`() {
  let session = Session(length: .quarterHour, startedAt: start)
  #expect(session.minutesLeft(at: start) == 15)
  #expect(session.minutesLeft(at: start.addingTimeInterval(14 * 60 + 1)) == 1)
  #expect(session.minutesLeft(at: start.addingTimeInterval(15 * 60)) == 0)
  #expect(Session(length: .indefinite, startedAt: start).minutesLeft(at: start) == nil)
}
