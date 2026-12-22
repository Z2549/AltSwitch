// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AltSwitch",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v14),
    ],
    products: [
        .library(name: "AltSwitchCore", targets: ["AltSwitchCore"]),
        .executable(name: "AltSwitch", targets: ["AltSwitch"]),
        .executable(name: "altswitch-probe", targets: ["AltSwitchProbe"]),
    ],
    targets: [
        .target(
            name: "CMultitouch",
            linkerSettings: [
                .linkedFramework("CoreFoundation"),
            ]
        ),
        .target(
            name: "AltSwitchCore",
            dependencies: ["CMultitouch"],
            resources: [
                .process("Resources"),
            ]
        ),
        .executableTarget(
            name: "AltSwitch",
            dependencies: ["AltSwitchCore", "CMultitouch"]
        ),
        .executableTarget(
            name: "AltSwitchProbe",
            dependencies: ["AltSwitchCore", "CMultitouch"]
        ),
        .testTarget(
            name: "AltSwitchCoreTests",
            dependencies: ["AltSwitchCore"]
        ),
    ],
    swiftLanguageModes: [.v5]
)
