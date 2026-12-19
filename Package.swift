// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "MacFold",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .library(
            name: "MacFoldCore",
            targets: ["MacFoldCore"]
        ),
        .executable(
            name: "MacFold",
            targets: ["MacFold"]
        )
    ],
    targets: [
        .target(
            name: "MacFoldCore",
            path: "Sources/MacFoldCore"
        ),
        .executableTarget(
            name: "MacFold",
            dependencies: ["MacFoldCore"],
            path: "Sources/MacFold",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("IOKit"),
                .linkedFramework("ServiceManagement"),
                .linkedFramework("QuartzCore")
            ]
        ),
        .testTarget(
            name: "MacFoldCoreTests",
            dependencies: ["MacFoldCore"],
            path: "Tests/MacFoldCoreTests"
        )
    ],
    swiftLanguageModes: [.v5]
)
