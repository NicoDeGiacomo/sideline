// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SidelineCore",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "SidelineCore", targets: ["SidelineCore"]),
    ],
    targets: [
        .target(name: "SidelineCore"),
        .testTarget(name: "SidelineCoreTests", dependencies: ["SidelineCore"]),
    ]
)
