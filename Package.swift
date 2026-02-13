// swift-tools-version: 5.10

import PackageDescription

let package = Package(
    name: "MonitorToggleApp",
    platforms: [
        .macOS(.v13),
    ],
    products: [
        .executable(name: "monitor-toggle-app", targets: ["MonitorToggleApp"]),
    ],
    targets: [
        .executableTarget(
            name: "MonitorToggleApp",
            path: "Sources"
        ),
        .testTarget(
            name: "MonitorToggleAppTests",
            dependencies: ["MonitorToggleApp"],
            path: "Tests"
        ),
    ]
)
