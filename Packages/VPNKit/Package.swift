// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "VPNKit",
    platforms: [.macOS(.v26)],
    products: [
        .library(name: "VPNKit", targets: ["VPNKit"])
    ],
    targets: [
        .target(name: "VPNKit"),
        .executableTarget(name: "vpnctl", dependencies: ["VPNKit"]),
        .testTarget(name: "VPNKitTests", dependencies: ["VPNKit"]),
    ]
)
