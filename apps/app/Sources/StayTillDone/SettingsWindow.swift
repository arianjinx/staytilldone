import AppKit
import Carbon.HIToolbox
import StayCore

/// An accessory app has no main menu, so nothing maps Escape or ⌘W to Close unless the window does.
final class ClosableWindow: NSWindow {
  override func performKeyEquivalent(with event: NSEvent) -> Bool {
    let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
    let commandW = flags == .command && event.charactersIgnoringModifiers == "w"
    let escape = flags.isEmpty && Int(event.keyCode) == kVK_Escape
    guard commandW || escape else { return super.performKeyEquivalent(with: event) }
    performClose(nil)
    return true
  }
}

/// Built on first open only, so an app that is never configured never pays for it.
final class SettingsWindow: NSObject, NSWindowDelegate {
  private static let controlWidth: CGFloat = 200

  private let window: NSWindow
  private unowned let controller: Controller
  private let battery = NSPopUpButton()
  private let lowPower = NSButton(checkboxWithTitle: localized("Low Power Mode turns on"), target: nil, action: nil)
  private let screenLock = NSButton(checkboxWithTitle: localized("The screen locks"), target: nil, action: nil)
  private let display = NSButton(checkboxWithTitle: localized("Let the Display Sleep"), target: nil, action: nil)

  init(controller: Controller) {
    self.controller = controller
    window = ClosableWindow(
      contentRect: NSRect(x: 0, y: 0, width: 420, height: 300), styleMask: [.titled, .closable],
      backing: .buffered, defer: true)
    super.init()
    window.title = localized("StayTillDone Settings")
    window.isReleasedWhenClosed = false
    window.delegate = self

    battery.addItems(withTitles: [localized("Off")] + StopRules.batteryChoices.map { String(format: localized("Below %d%%"), $0) })
    battery.widthAnchor.constraint(equalToConstant: Self.controlWidth).isActive = true
    let controls: [NSControl] = [battery, lowPower, screenLock, display]
    for control in controls {
      control.target = self
      control.action = #selector(changed)
    }
    display.action = #selector(displayChanged)

    let grid = NSGridView(views: [
      labelled(localized("Battery:"), battery),
      [NSGridCell.emptyContentView, hint(localized("Stops a session when the battery falls below this level on battery power."))],
      labelled(localized("Also stop when:"), lowPower),
      [NSGridCell.emptyContentView, screenLock],
      [NSGridCell.emptyContentView, display],
      [NSGridCell.emptyContentView, hint(localized("The Mac stays awake and the screen may turn off."))],
    ])
    grid.column(at: 0).xPlacement = .trailing
    grid.rowAlignment = .firstBaseline
    grid.rowSpacing = 8
    grid.columnSpacing = 8
    for row in [1, 5] { grid.row(at: row).topPadding = -4 }
    grid.row(at: 2).topPadding = 12
    grid.row(at: 4).topPadding = 12

    let separator = NSBox()
    separator.boxType = .separator
    let reset = NSButton(title: localized("Reset to Defaults…"), target: self, action: #selector(confirmReset))
    let content = NSStackView(views: [grid, separator, reset, Signature.shared.creditButton()])
    content.orientation = .vertical
    content.alignment = .leading
    content.spacing = 12
    content.setCustomSpacing(20, after: grid)
    content.setCustomSpacing(8, after: reset)
    content.edgeInsets = NSEdgeInsets(top: 24, left: 24, bottom: 20, right: 24)
    separator.widthAnchor.constraint(equalTo: grid.widthAnchor).isActive = true
    window.contentView = content
    window.initialFirstResponder = battery
    refreshControls()
    window.setContentSize(content.fittingSize)
    window.center()
    window.setFrameAutosaveName("Settings")
  }

  func show() {
    refreshControls()
    NSApp.activate()
    window.makeKeyAndOrderFront(nil)
    window.orderFrontRegardless()
  }

  @objc private func changed() {
    let index = battery.indexOfSelectedItem
    controller.setRules(
      StopRules(
        batteryBelow: index > 0 ? StopRules.batteryChoices[index - 1] : nil,
        lowPowerMode: lowPower.state == .on, screenLock: screenLock.state == .on))
  }

  @objc private func displayChanged() { controller.setDisplaySleeps(display.state == .on) }

  @objc private func confirmReset() {
    Self.resetAlert().beginSheetModal(for: window) { [unowned self] response in
      guard response == .alertFirstButtonReturn else { return }
      controller.resetToDefaults()
      refreshControls()
    }
  }

  static func resetAlert() -> NSAlert {
    let alert = NSAlert()
    alert.messageText = localized("Reset StayTillDone to its defaults?")
    alert.informativeText = localized("The stop rules and the display option return to their defaults. Start at Login and the icon's place in the menu bar don't change.")
    alert.addButton(withTitle: localized("Reset")).hasDestructiveAction = true
    alert.addButton(withTitle: localized("Cancel"))
    return alert
  }

  private func refreshControls() {
    let rules = controller.rules
    battery.selectItem(at: rules.batteryBelow.flatMap { StopRules.batteryChoices.firstIndex(of: $0) }.map { $0 + 1 } ?? 0)
    lowPower.state = rules.lowPowerMode ? .on : .off
    screenLock.state = rules.screenLock ? .on : .off
    display.state = controller.displaySleeps ? .on : .off
  }

  private func hint(_ text: String) -> NSTextField {
    let field = NSTextField(wrappingLabelWithString: text)
    field.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
    field.textColor = .secondaryLabelColor
    field.preferredMaxLayoutWidth = Self.controlWidth + 40
    return field
  }

  private func labelled(_ text: String, _ control: NSControl) -> [NSView] {
    let label = NSTextField(labelWithString: text)
    control.setAccessibilityTitleUIElement(label)
    return [label, control]
  }
}
