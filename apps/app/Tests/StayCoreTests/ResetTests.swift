import Foundation
import StayCore
import Testing

@Test func `a reset leaves only the menu bar spot and the login record`() throws {
  let domain = "me.arianpradana.staytilldone.reset-test"
  let defaults = try #require(UserDefaults(suiteName: domain))
  defer { defaults.removePersistentDomain(forName: domain) }
  defaults.setPersistentDomain([
    "stopBattery": 30, "stopLowPower": true, "stopScreenLock": true, "displaySleeps": true,
    "NSWindow Frame Settings": "10 10 420 270",
    "NSStatusItem Preferred Position staytilldone": 330.0, "loginItemConfigured": true,
  ], forName: domain)

  ResetToDefaults.run(defaults, domain: domain)

  let left = try #require(defaults.persistentDomain(forName: domain))
  #expect(left.keys.sorted() == ["NSStatusItem Preferred Position staytilldone", "loginItemConfigured"])
  #expect(defaults.object(forKey: "stopBattery") == nil)
}
