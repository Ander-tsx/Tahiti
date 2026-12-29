// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TahitiKit",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "TahitiCore", targets: ["TahitiCore"]),
    ],
    targets: [
        .target(name: "TahitiCore"),
        .testTarget(name: "TahitiCoreTests", dependencies: ["TahitiCore"]),
    ]
)
