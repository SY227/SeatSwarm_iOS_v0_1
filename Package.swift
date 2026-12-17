// swift-tools-version: 5.9
import PackageDescription
let package = Package(
    name: "SeatSwarmKit",
    products: [
        .library(name: "SeatCore", targets: ["SeatCore"]),
        .executable(name: "SeatSwarm", targets: ["SeatSwarm"]),
        .executable(name: "SeatCampaign", targets: ["SeatCampaign"]),
        .executable(name: "SeatReplay", targets: ["SeatReplay"]),
    ],
    targets: [
        .target(name: "SeatCore", path: "core", exclude: ["Venues"]),
        .target(name: "SeatFlow", dependencies: ["SeatCore"], path: "flow"),
        .executableTarget(
            name: "SeatCampaign", dependencies: ["SeatCore", "StageIO", "SeatFlow"],
            path: "tools/SeatCampaign"),
        .target(name: "StageIO", dependencies: ["SeatCore"], path: "stageio"),
        .target(
            name: "SeatPersonas", dependencies: ["SeatCore", "StageIO", "SeatFlow"], path: "swarm/Personas"),
        .executableTarget(
            name: "SeatSwarm", dependencies: ["SeatCore", "StageIO", "SeatPersonas", "SeatFlow"],
            path: "swarm/Sources"),
        .executableTarget(
            name: "SeatReplay", dependencies: ["SeatCore", "StageIO"], path: "tools/SeatReplay"),
        .testTarget(
            name: "SeatCoreTests", dependencies: ["SeatCore", "StageIO", "SeatFlow", "SeatPersonas"],
            path: "tests",
            exclude: [
                "regressions/test_calm.py", "regressions/test_ost.py", "regressions/ClaritySpans.py",
                "regressions/ViewportCrop.py",
            ]),
    ])
