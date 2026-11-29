// swift-tools-version: 6.0
import PackageDescription

// ActorsHelperKit holds everything except the @main app entry point:
// models, services, utilities and (later) SwiftUI views. The Xcode app
// target only adds App/, Info.plist document types and entitlements.
let package = Package(
    name: "ActorsHelper",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "ActorsHelperKit", targets: ["ActorsHelperKit"]),
    ],
    targets: [
        .target(
            name: "ActorsHelperKit",
            path: "ActorsHelper",
            // App/ is the Xcode app target (see ActorsHelper.xcodeproj).
            exclude: ["App"]
        ),
        .testTarget(
            name: "ActorsHelperKitTests",
            dependencies: ["ActorsHelperKit"],
            path: "Tests/ActorsHelperKitTests"
        ),
    ]
)
