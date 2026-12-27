// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "GoogleAIProBar",
    defaultLocalization: "en",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "GoogleAIProBar", targets: ["GoogleAIProBar"])
    ],
    targets: [
        // Parsing, redaction, reset maths and the snapshot format: no UI, so it can be unit-tested.
        .target(name: "UsageCore", path: "Sources/UsageCore"),
        .executableTarget(
            name: "GoogleAIProBar",
            dependencies: ["UsageCore"],
            path: "Sources/GoogleAIProBar"
        ),
        .testTarget(name: "UsageCoreTests", dependencies: ["UsageCore"], path: "Tests/UsageCoreTests")
    ]
)
