import Foundation
import StayCore
import Testing

struct SplitMix64: RandomNumberGenerator {
  var state: UInt64
  mutating func next() -> UInt64 {
    state &+= 0x9E37_79B9_7F4A_7C15
    var z = state
    z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
    z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
    return z ^ (z >> 31)
  }
}

extension SplitMix64 {
  static let seed: UInt64 = 0x57A7_D0E5

  mutating func pick<T>(_ choices: [T]) -> T { choices[Int.random(in: choices.indices, using: &self)] }

  mutating func date() -> Date { Date(timeIntervalSince1970: Double.random(in: 1_700_000_000...1_900_000_000, using: &self)) }

  mutating func timedLength() -> Length { pick(Length.allCases.filter { $0.seconds != nil }) }

  mutating func conditions() -> Conditions {
    Conditions(
      batteryPercent: Bool.random(using: &self) ? Int.random(in: 0...100, using: &self) : nil,
      onBattery: Bool.random(using: &self), lowPowerMode: Bool.random(using: &self), screenLocked: Bool.random(using: &self))
  }

  mutating func rules() -> StopRules {
    StopRules(
      batteryBelow: Bool.random(using: &self) ? pick(StopRules.batteryChoices) : nil,
      lowPowerMode: Bool.random(using: &self), screenLock: Bool.random(using: &self))
  }
}

@Suite struct Properties {
  @Test func `time left never leaves the session's own length`() {
    var random = SplitMix64(state: SplitMix64.seed)
    for _ in 0..<2000 {
      let length = random.timedLength()
      let span = length.seconds ?? 0
      let session = Session(length: length, startedAt: random.date())
      let now = session.startedAt.addingTimeInterval(Double.random(in: -3 * span...3 * span, using: &random))
      let left = session.remaining(at: now) ?? -1
      #expect(left >= 0 && left <= span)
    }
    for length in [Length.indefinite, .untilQuit] {
      #expect(Session(length: length, startedAt: random.date()).remaining(at: random.date()) == nil)
    }
  }

  @Test func `a timed session ends when its length has passed on the wall clock`() {
    var random = SplitMix64(state: SplitMix64.seed &+ 1)
    for _ in 0..<2000 {
      let length = random.timedLength()
      let span = length.seconds ?? 0
      let session = Session(length: length, startedAt: random.date())
      let magnitude = Double.random(in: 1...span, using: &random)
      let late = session.startedAt.addingTimeInterval(span + magnitude)
      let early = session.startedAt.addingTimeInterval(span - magnitude)
      #expect(session.isOver(at: late))
      #expect(!session.isOver(at: early))
      #expect(session.isOver(at: session.startedAt.addingTimeInterval(span)))
    }
  }

  @Test func `one assertion holds the Mac awake while a session runs`() {
    var random = SplitMix64(state: SplitMix64.seed &+ 2)
    for _ in 0..<500 {
      var state = KeepAwake()
      for _ in 0..<Int.random(in: 1...20, using: &random) {
        switch Int.random(in: 0..<4, using: &random) {
        case 0: state.start(random.pick(Length.allCases), at: random.date())
        case 1: state.stop()
        case 2: state.displaySleeps.toggle()
        default:
          let running = state.session != nil
          let held = Bool.random(using: &random)
          #expect(state.granted(held) == (running && !held ? .refused : nil))
          #expect((state.session != nil) == (running && held))
        }
        let expected: AssertionKind? = state.session == nil ? nil : (state.displaySleeps ? .system : .display)
        #expect(state.assertionKind == expected)
      }
    }
  }

  @Test func `a stop rule fires only on its own condition`() {
    var random = SplitMix64(state: SplitMix64.seed &+ 3)
    let calm = Conditions(batteryPercent: 90, onBattery: true)
    let off = StopRules(batteryBelow: nil, lowPowerMode: false, screenLock: false)
    for _ in 0..<2000 {
      #expect(off.reason(for: random.conditions()) == nil)
      #expect(random.rules().reason(for: calm) == nil)
      let level = random.pick(StopRules.batteryChoices)
      let rules = StopRules(batteryBelow: level, lowPowerMode: false, screenLock: false)
      let held = Conditions(batteryPercent: level, onBattery: true)
      let below = Conditions(batteryPercent: level - 1, onBattery: true)
      let charging = Conditions(batteryPercent: level - 1, onBattery: false)
      #expect(rules.reason(for: held) == nil)
      #expect(rules.reason(for: below) == .battery(below: level))
      #expect(rules.reason(for: charging) == nil)
      var locked = calm
      locked.screenLocked = true
      #expect(StopRules(batteryBelow: nil, lowPowerMode: true, screenLock: false).reason(for: locked) == nil)
      #expect(StopRules(batteryBelow: nil, lowPowerMode: false, screenLock: true).reason(for: locked) == .screenLock)
      var saver = calm
      saver.lowPowerMode = true
      #expect(StopRules(batteryBelow: nil, lowPowerMode: false, screenLock: true).reason(for: saver) == nil)
      #expect(StopRules(batteryBelow: nil, lowPowerMode: true, screenLock: false).reason(for: saver) == .lowPowerMode)
    }
  }

  @Test func `until quit ignores the stop rules`() {
    var random = SplitMix64(state: SplitMix64.seed &+ 4)
    for _ in 0..<1000 {
      let start = random.date()
      var quit = KeepAwake(rules: random.rules())
      quit.start(.untilQuit, at: start)
      #expect(quit.check(random.conditions(), at: start.addingTimeInterval(Double.random(in: 0...1e7, using: &random))) == nil)
      #expect(quit.session != nil)

      var indefinite = KeepAwake(rules: StopRules(batteryBelow: nil, lowPowerMode: false, screenLock: true))
      indefinite.start(.indefinite, at: start)
      #expect(indefinite.check(Conditions(screenLocked: true), at: start) == .screenLock)
      #expect(indefinite.session == nil)
    }
  }
}
