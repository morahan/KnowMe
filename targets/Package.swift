// swift-tools-version:5.9
// Runs the Apple Watch app's logic on the Mac: `swift test --package-path targets`.
// The watch target compiles the same files in `watch/Core` directly.
import PackageDescription

let package = Package(
  name: "KnowMeWatchCore",
  platforms: [.macOS(.v13)],
  targets: [
    .target(name: "KnowMeWatchCore", path: "watch/Core"),
    .testTarget(name: "KnowMeWatchCoreTests", dependencies: ["KnowMeWatchCore"], path: "watch-tests"),
  ]
)
