// swift-tools-version: 5.10
import Foundation
import PackageDescription

let updates = ProcessInfo.processInfo.environment["NOCTRA_UPDATES"] == "1"
let package = Package(
  name: "Noctra", platforms: [.macOS(.v14)],
  dependencies: updates
    ? [.package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.10.1")] : [],
  targets: [
    .executableTarget(
      name: "Noctra", dependencies: updates ? [.product(name: "Sparkle", package: "Sparkle")] : [],
      linkerSettings: updates
        ? [.unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks"])] : []),
    .testTarget(name: "NoctraTests", dependencies: ["Noctra"]),
  ])
