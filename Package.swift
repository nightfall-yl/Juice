// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "Juice",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "Juice", targets: ["Juice"]),
        .executable(name: "JuiceReader", targets: ["JuiceReader"]),
        .executable(name: "JuiceControl", targets: ["JuiceControl"]),
        .executable(name: "juice-cli", targets: ["JuiceCLI"]),
        .executable(name: "juice-updater", targets: ["JuiceUpdater"]),
    ],
    dependencies: [
        .package(path: "Vendor/Defaults"),
        .package(path: "Vendor/SMCKit"),
    ],
    targets: [
        .target(
            name: "JuiceShared",
            path: "Shared"
        ),
        .target(
            name: "smc_power",
            dependencies: [
                .product(name: "SMCKit", package: "SMCKit")
            ],
            path: "SMCPower"
        ),
        .executableTarget(
            name: "JuiceReader",
            dependencies: [
                "JuiceShared",
                "smc_power",
            ],
            path: "Helper",
            exclude: [
                "Info.plist",
            ]
        ),
        .executableTarget(
            name: "JuiceControl",
            dependencies: [
                "JuiceShared",
                "smc_power",
            ],
            path: "ChargingHelper",
            exclude: [
                "com.juice.app.control.plist",
            ]
        ),
        .executableTarget(
            name: "Juice",
            dependencies: [
                "JuiceShared",
                "smc_power",
                .product(name: "Defaults", package: "Defaults"),
            ],
            path: "Juice",
            exclude: [
                "Assets.xcassets",
            ]
        ),
        .executableTarget(
            name: "JuiceCLI",
            path: "CLI"
        ),
        .executableTarget(
            name: "JuiceUpdater",
            path: "UpdaterHelper"
        ),
    ]
)
