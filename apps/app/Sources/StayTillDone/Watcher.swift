import AppKit
import IOKit.ps
import StayCore

/// Listens for the events that can end a session: a power source change, Low Power Mode, the screen lock
/// and a wake. It listens only while a session runs, so an idle app has no observers and no wakeups.
final class Watcher {
  private let onChange: () -> Void
  private var source: CFRunLoopSource?
  private var observers: [(center: NotificationCenter, token: NSObjectProtocol)] = []
  private(set) var screenLocked = false

  init(onChange: @escaping () -> Void) { self.onChange = onChange }

  /// What the Mac is doing now, read fresh from the system.
  var conditions: Conditions {
    let reading = Self.readBattery()
    return Conditions(
      batteryPercent: reading?.percent, onBattery: reading?.onBattery ?? false,
      lowPowerMode: ProcessInfo.processInfo.isLowPowerModeEnabled, screenLocked: screenLocked)
  }

  func begin() {
    guard observers.isEmpty else { return }
    let session = CGSessionCopyCurrentDictionary() as? [String: Any]
    screenLocked = session?["CGSSessionScreenIsLocked"] as? Bool ?? false
    listen(NSWorkspace.shared.notificationCenter, NSWorkspace.didWakeNotification, locked: nil)
    listen(.default, .NSProcessInfoPowerStateDidChange, locked: nil)
    let distributed = DistributedNotificationCenter.default()
    listen(distributed, Notification.Name("com.apple.screenIsLocked"), locked: true)
    listen(distributed, Notification.Name("com.apple.screenIsUnlocked"), locked: false)
    let context = Unmanaged.passUnretained(self).toOpaque()
    let callback: IOPowerSourceCallbackType = { context in
      guard let context else { return }
      let watcher = Unmanaged<Watcher>.fromOpaque(context).takeUnretainedValue()
      MainActor.assumeIsolated { watcher.onChange() }
    }
    source = IOPSNotificationCreateRunLoopSource(callback, context)?.takeRetainedValue()
    if let source { CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes) }
  }

  func end() {
    for (center, token) in observers { center.removeObserver(token) }
    observers = []
    if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
    source = nil
  }

  private func listen(_ center: NotificationCenter, _ name: Notification.Name, locked: Bool?) {
    let token = center.addObserver(forName: name, object: nil, queue: .main) { [unowned self] _ in
      MainActor.assumeIsolated {
        if let locked { screenLocked = locked }
        onChange()
      }
    }
    observers.append((center, token))
  }

  private static func readBattery() -> PowerReading? {
    guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
      let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef]
    else { return nil }
    for entry in list {
      guard let description = IOPSGetPowerSourceDescription(info, entry)?.takeUnretainedValue() as? [String: Any],
        let reading = PowerReading.parse(description)
      else { continue }
      return reading
    }
    return nil
  }
}
