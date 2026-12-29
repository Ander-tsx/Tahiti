// swift-tools-version: 6.0
import PackageDescription

let features = [
    "KeepAwake", "Media", "Clipboard", "QuickActions", "Controls",
    "Focus", "Agenda", "Mirror", "Alerts", "Teleprompter", "Converter",
    "SystemMonitor", "Notes",
]

let package = Package(
    name: "TahitiKit",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "TahitiKit", targets: ["TahitiCore", "TahitiUI", "TahitiShell"] + features),
    ],
    targets: [
        .target(name: "TahitiCore"),
        .target(name: "TahitiUI", dependencies: ["TahitiCore"]),
        .target(name: "TahitiShell", dependencies: ["TahitiCore", "TahitiUI"]),
        .target(
            name: "LAME", exclude: ["COPYING"],
            cSettings: [.define("HAVE_CONFIG_H"), .headerSearchPath(".")]
        ),
        .target(name: "TahitiTestSupport", dependencies: ["TahitiUI"], path: "Tests/TahitiTestSupport"),
        .testTarget(name: "TahitiCoreTests", dependencies: ["TahitiCore"]),
        .testTarget(name: "TahitiUITests", dependencies: ["TahitiUI", "TahitiTestSupport"]),
        .testTarget(name: "TahitiShellTests", dependencies: ["TahitiShell", "TahitiTestSupport"]),
    ] + features.flatMap { feature -> [Target] in
        [
            .target(name: feature, dependencies: ["TahitiCore", "TahitiUI"] + (feature == "Converter" ? ["LAME"] : [])),
            .testTarget(name: "\(feature)Tests", dependencies: [.init(stringLiteral: feature), "TahitiTestSupport"]),
        ]
    }
)
