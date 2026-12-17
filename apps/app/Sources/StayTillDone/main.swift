import AppKit

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let controller = Controller()
controller.launch()
Signature.shared.enableLoginOnFirstRun()
NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: nil) { _ in
  MainActor.assumeIsolated { controller.shutdown() }
}
app.run()
