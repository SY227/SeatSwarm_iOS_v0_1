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
        .executableTarget(name: "SeatSwarm", dependencies: ["SeatCore"], path: "swarm/Sources"),
        .executableTarget(name: "SeatReplay", dependencies: ["SeatCore"], path: "tools/SeatReplay"),
        .testTarget(name: "SeatCoreTests", dependencies: ["SeatCore"], path: "tests"),
    ])
