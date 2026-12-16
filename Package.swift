// swift-tools-version: 5.9
import PackageDescription
let package = Package(
    name: "PreferenceSeatSwarm",
    products: [
        .library(name: "SeatCore", targets: ["SeatCore"]),
        .executable(name: "SeatSwarm", targets: ["SeatSwarm"]),
        .executable(name: "SeatReplay", targets: ["SeatReplay"]),
    ],
    targets: [
        .target(name: "SeatCore", path: "core", exclude: ["Venues"]),
        .target(name: "StageIO", dependencies: ["SeatCore"], path: "stageio"),
        .executableTarget(name: "SeatSwarm", dependencies: ["SeatCore", "StageIO"], path: "swarm/Sources"),
        .executableTarget(
            name: "SeatReplay", dependencies: ["SeatCore", "StageIO"], path: "tools/SeatReplay"),
        .testTarget(name: "SeatCoreTests", dependencies: ["SeatCore", "StageIO"], path: "tests"),
    ])
