// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "mremoteMOS",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "mremoteMOS", targets: ["mremoteMOS"]),
        .library(name: "MremoteMOSCore", targets: ["MremoteMOSCore"]),
    ],
    dependencies: [
        .package(url: "https://github.com/migueldeicaza/SwiftTerm", exact: "1.21.0"),
    ],
    targets: [
        .target(
            name: "MremoteMOSCore",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .executableTarget(
            name: "mremoteMOS",
            dependencies: ["MremoteMOSCore", .product(name: "SwiftTerm", package: "SwiftTerm")],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(
            name: "MremoteMOSCoreTests",
            dependencies: ["MremoteMOSCore"],
            resources: [.copy("Fixtures")],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
    ]
)
