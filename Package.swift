// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "VeriMac",
    platforms: [.macOS(.v13), .iOS(.v17)],
    products: [
        .executable(name: "verimac", targets: ["verimac"]),
        .executable(name: "VeriMacApp", targets: ["VeriMacApp"]),
        .library(name: "VeriMacKit", targets: ["VeriMacKit"]),
        // Used by the iPhone app (iOS/VeriMacPhone.xcodeproj).
        .library(name: "VeriMacShared", targets: ["VeriMacShared"]),
    ],
    targets: [
        // The checks themselves: Foundation only, shared by the command-line tool and the app.
        .target(name: "VeriMacKit"),
        .executableTarget(name: "verimac", dependencies: ["VeriMacKit"]),

        // The QR summary and what the iPhone app does with it. Foundation only, so it builds for iOS too.
        .target(name: "VeriMacShared"),

        // App logic that doesn't need a window: port test, QR summary, admin scan, PDF text.
        .target(name: "VeriMacAppCore", dependencies: ["VeriMacKit", "VeriMacShared"]),
        // The SwiftUI app. Packaged into VeriMac.app by scripts/build-app.sh.
        .executableTarget(name: "VeriMacApp", dependencies: ["VeriMacAppCore", "VeriMacKit", "VeriMacShared"]),

        .testTarget(name: "VeriMacKitTests", dependencies: ["VeriMacKit"]),
        .testTarget(name: "VeriMacAppCoreTests",
                    dependencies: ["VeriMacAppCore", "VeriMacKit", "VeriMacShared"]),
        .testTarget(name: "VeriMacSharedTests", dependencies: ["VeriMacShared", "VeriMacKit"]),
    ]
)
