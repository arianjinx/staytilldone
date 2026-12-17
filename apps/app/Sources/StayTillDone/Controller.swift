import AppKit
import StayCore

/// Owns the one `KeepAwake` value and the one assertion, and renders every change to both and to the icon.
/// It reads the clock and the Mac's conditions here and passes them to the pure model.
final class Controller {
  private var state = KeepAwake(rules: Store.rules, displaySleeps: Store.displaySleeps)
  private let assertion = Assertion()
  private lazy var watcher = Watcher { [unowned self] in recheck() }
  private lazy var settings = SettingsWindow(controller: self)
  private var menu: StatusMenu?
  private var timer: Task<Void, Never>?
  private(set) var lastStop: StopReason?

  var session: Session? { state.session }
  var rules: StopRules { state.rules }
  var displaySleeps: Bool { state.displaySleeps }

  /// Takes a launch session's assertion before the status item exists, so the icon's window server round
  /// trip and its drawing come after the Mac is held awake.
  func launch() {
    if let length = Store.autoStart { begin(length) }
    menu = StatusMenu(controller: self)
    menu?.show(active: state.session != nil)
  }

  func begin(_ length: Length) {
    state.start(length, at: Date())
    lastStop = nil
    watcher.begin()
    recheck()
  }

  func stop() {
    state.stop()
    lastStop = nil
    render()
  }

  func setDisplaySleeps(_ on: Bool) {
    state.displaySleeps = on
    Store.displaySleeps = on
    render()
  }

  func setRules(_ rules: StopRules) {
    state.rules = rules
    Store.rules = rules
    recheck()
  }

  func openSettings() { settings.show() }

  func resetToDefaults() {
    ResetToDefaults.run()
    state.rules = Store.rules
    state.displaySleeps = Store.displaySleeps
    recheck()
  }

  func shutdown() { assertion.release() }

  /// Ends the session when its time is up or a stop rule holds. Runs on each event and at the deadline.
  private func recheck() {
    if state.session != nil, let reason = state.check(watcher.conditions, at: Date()) { lastStop = reason }
    render()
  }

  private func render() {
    if state.session == nil { watcher.end() }
    if let reason = state.granted(assertion.hold(state.assertionKind)) {
      lastStop = reason
      watcher.end()
    }
    menu?.show(active: state.session != nil)
    armTimer()
  }

  /// One sleep until the deadline. It counts time asleep, and a wake re-checks anyway.
  private func armTimer() {
    timer?.cancel()
    timer = nil
    guard let deadline = state.deadline else { return }
    timer = Task { [weak self] in
      guard (try? await Task.sleep(for: .seconds(max(0, deadline.timeIntervalSinceNow)))) != nil else { return }
      self?.recheck()
    }
  }
}
