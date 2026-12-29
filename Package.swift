// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "SwipeSmith",
    platforms: [.macOS(.v13)],
    products: [
        .library(name: "GestureCore", targets: ["GestureCore"]),
    ],
    targets: [
        // Thin C bridge to the private MultitouchSupport framework.
        .target(name: "CMultitouch"),
        // Pure-Swift gesture recognition: no AppKit, fully unit-testable.
        .target(name: "GestureCore"),
        // Menu-bar app that turns touches into keyboard/window actions.
        .executableTarget(
            name: "SwipeSmith",
            dependencies: ["CMultitouch", "GestureCore"]
        ),
        .testTarget(name: "GestureCoreTests", dependencies: ["GestureCore"]),
    ],
    swiftLanguageModes: [.v5]
)
