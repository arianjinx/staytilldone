// swift-tools-version: 6.2
import PackageDescription

let approachableConcurrency: [SwiftSetting] = [
  .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
  .enableUpcomingFeature("InferIsolatedConformances"),
]

let package = Package(
  name: "StayTillDone",
  platforms: [.macOS(.v13)],
  targets: [
    .target(name: "StayCore", swiftSettings: approachableConcurrency),
    .executableTarget(
      name: "StayTillDone",
      dependencies: ["StayCore"],
      swiftSettings: approachableConcurrency + [.defaultIsolation(MainActor.self)]),
    .testTarget(name: "StayCoreTests", dependencies: ["StayCore"], swiftSettings: approachableConcurrency),
  ]
)
