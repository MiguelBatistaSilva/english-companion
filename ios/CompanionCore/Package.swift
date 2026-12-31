// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "CompanionCore",
    platforms: [.iOS(.v18)],
    products: [.library(name: "CompanionCore", targets: ["CompanionCore"])],
    targets: [
        .target(name: "CompanionCore"),
        .testTarget(name: "CompanionCoreTests", dependencies: ["CompanionCore"]),
    ]
)
