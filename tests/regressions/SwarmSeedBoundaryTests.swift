#if os(macOS) || os(Linux)
    import Foundation
    import XCTest

    /// Stage mode splits sessions across flags. One seed shared by the two guards
    /// must stay representable even when it is the largest possible UInt64.
    final class SwarmSeedBoundaryTests: XCTestCase {
        func testMaximumStageSeedIsCountedOnceAcrossGuards() throws {
            #if os(macOS)
                let binaries = Bundle(for: Self.self).bundleURL.deletingLastPathComponent()
            #else
                let binaries = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent()
            #endif
            let files = FileManager.default
            let scratch = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            try files.createDirectory(at: scratch, withIntermediateDirectories: true)
            defer { try? files.removeItem(at: scratch) }
            let source = URL(fileURLWithPath: files.currentDirectoryPath).appendingPathComponent("content")
            try files.copyItem(at: source, to: scratch.appendingPathComponent("content"))

            func run(_ sessions: Int) throws -> Int32 {
                let process = Process()
                process.currentDirectoryURL = scratch
                process.executableURL = binaries.appendingPathComponent("SeatSwarm")
                process.arguments = [
                    "--stages", "1", "--guard", "both", "--sessions", String(sessions),
                    "--seed", String(UInt64.max), "--csv", "results.csv", "--report", "results.md",
                ]
                process.standardOutput = FileHandle.nullDevice
                process.standardError = FileHandle.nullDevice
                try process.run()
                process.waitUntilExit()
                XCTAssertEqual(process.terminationReason, .exit)
                return process.terminationStatus
            }
            let personasPerGuard = 5
            let oneSeed = personasPerGuard * 2
            XCTAssertEqual(try run(oneSeed), 0)
            let csv = try String(contentsOf: scratch.appendingPathComponent("results.csv"), encoding: .utf8)
            let rows = csv.split(separator: "\n").dropFirst()
            XCTAssertEqual(rows.count, oneSeed)
            XCTAssertTrue(
                rows.allSatisfy {
                    $0.split(separator: ",").dropFirst(2).first == Substring(String(UInt64.max))
                })
            XCTAssertEqual(try run(oneSeed * 2), 2)
        }
    }
#endif
