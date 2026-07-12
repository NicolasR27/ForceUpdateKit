// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "ForceUpdateKit",
    platforms: [
        .iOS(.v26),
        .macOS(.v26),
    ],
    products: [
        .library(name: "ForceUpdateKit", targets: ["ForceUpdateKit"]),
    ],
    targets: [
        .target(name: "ForceUpdateKit"),
        .testTarget(name: "ForceUpdateKitTests", dependencies: ["ForceUpdateKit"]),
    ]
)
