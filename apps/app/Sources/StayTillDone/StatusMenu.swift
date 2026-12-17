import AppKit
import StayCore

extension Length {
  var title: String {
    switch self {
    case .indefinite: localized("Indefinitely")
    case .quarterHour: localized("15 Minutes")
    case .hour: localized("1 Hour")
    case .twoHours: localized("2 Hours")
    case .untilQuit: localized("Until StayTillDone Quits")
    }
  }
}

extension StopReason {
  var message: String {
    switch self {
    case .timer: localized("Stopped: time is up")
    case .battery(let level): String(format: localized("Stopped: battery below %d%%"), level)
    case .lowPowerMode: localized("Stopped: Low Power Mode is on")
    case .screenLock: localized("Stopped: the screen locked")
    case .refused: localized("Stopped: macOS would not keep the Mac awake")
    }
  }
}

/// The status item and its menu. It reads the controller when the menu opens and sends clicks back to it.
/// The menu fills on its first open, so launch pays for the icon only.
final class StatusMenu: NSObject, NSMenuDelegate {
  private let item = Signature.shared.statusItem(length: NSStatusItem.squareLength)
  private let menu = NSMenu()
  private unowned let controller: Controller
  private let stateItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
  private let leftItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
  private let stopItem = NSMenuItem(title: localized("Stop Keeping Awake"), action: nil, keyEquivalent: MenuKey.stop)
  private let displayItem = NSMenuItem(title: localized("Let the Display Sleep"), action: nil, keyEquivalent: MenuKey.displaySleeps)
  private var lengthItems: [NSMenuItem] = []
  private static let idle = Glyph.cup.menuBarImage(label: "StayTillDone")
  private static let awake = Glyph.cup.menuBarImage(filled: true, label: localized("StayTillDone, keeping awake"))
  private static let span: DateComponentsFormatter = {
    let formatter = DateComponentsFormatter()
    formatter.unitsStyle = .short
    formatter.allowedUnits = [.hour, .minute]
    return formatter
  }()

  init(controller: Controller) {
    self.controller = controller
    super.init()
    menu.delegate = self
    item.menu = menu
    item.button?.image = Self.idle
  }

  func show(active: Bool) {
    item.button?.image = active ? Self.awake : Self.idle
  }

  func menuNeedsUpdate(_ menu: NSMenu) {
    guard menu.items.isEmpty else { return }
    stateItem.isEnabled = false
    leftItem.isEnabled = false
    stopItem.target = self
    stopItem.action = #selector(stop)
    displayItem.target = self
    displayItem.action = #selector(toggleDisplay)
    menu.addItem(stateItem)
    menu.addItem(leftItem)
    menu.addItem(.separator())
    for (index, length) in Length.allCases.enumerated() {
      let entry = NSMenuItem(title: length.title, action: #selector(pick(_:)), keyEquivalent: MenuKey.pick(length))
      entry.target = self
      entry.tag = index
      lengthItems.append(entry)
      menu.addItem(entry)
    }
    menu.addItem(.separator())
    menu.addItem(stopItem)
    menu.addItem(displayItem)
    let settings = NSMenuItem(title: localized("Settings…"), action: #selector(openSettings), keyEquivalent: ",")
    settings.target = self
    Signature.shared.menuFooter(settings: settings).forEach(menu.addItem)
  }

  func menuWillOpen(_ menu: NSMenu) {
    Signature.shared.refresh()
    describe()
  }

  /// The top lines say what is happening now and why the last session ended; the checkmark marks the running length.
  private func describe() {
    let session = controller.session
    let now = Date()
    switch session?.length {
    case nil:
      stateItem.title = controller.lastStop?.message ?? localized("Not Keeping Awake")
    case .indefinite?:
      stateItem.title = localized("Awake until you stop it")
    case .untilQuit?:
      stateItem.title = localized("Awake until StayTillDone quits")
    default:
      let end = session?.endsAt?.formatted(date: .omitted, time: .shortened) ?? ""
      stateItem.title = String(format: localized("Awake until %@"), end)
    }
    let minutes = session?.minutesLeft(at: now)
    leftItem.isHidden = minutes == nil
    if let minutes {
      leftItem.title = String(format: localized("%@ left"), Self.span.string(from: Double(minutes) * 60) ?? "")
    }
    for (index, entry) in lengthItems.enumerated() {
      entry.state = Length.allCases[index] == session?.length ? .on : .off
    }
    stopItem.isEnabled = session != nil
    displayItem.state = controller.displaySleeps ? .on : .off
  }

  @objc private func pick(_ sender: NSMenuItem) { controller.begin(Length.allCases[sender.tag]) }
  @objc private func stop() { controller.stop() }
  @objc private func toggleDisplay() { controller.setDisplaySleeps(!controller.displaySleeps) }
  @objc private func openSettings() { controller.openSettings() }
}
