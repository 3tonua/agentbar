// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AgentBarCore",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "AgentBarCore", targets: ["AgentBarCore"]),
        .executable(name: "agentbar-hook", targets: ["AgentBarHook"]),
        .executable(name: "agentbar-run", targets: ["AgentBarRun"]),
    ],
    targets: [
        .target(name: "AgentBarCore"),
        .executableTarget(
            name: "AgentBarHook",
            dependencies: ["AgentBarCore"]
        ),
        .executableTarget(
            name: "AgentBarRun",
            dependencies: ["AgentBarCore"]
        ),
        .testTarget(
            name: "AgentBarCoreTests",
            dependencies: ["AgentBarCore"],
            resources: [.copy("Fixtures")]
        ),
    ]
)
