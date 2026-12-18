import SeatCore
import SeatFlow
import StageIO
import XCTest

final class RushProofTests: XCTestCase {
    func testINV179SeededBoardsAndTimedReplay() throws {
        let stages = try StageCatalog.load()
        let generator = RushGenerator(stages: stages)
        let reversed = RushGenerator(stages: Array(stages.reversed()))
        var rng = RNG(seed: 179)
        var digest: UInt64 = 14695981039346656037
        var waves = 0
        for venue in Venue.allCases {
            var boards = Set<UInt64>()
            var sources = Set<Int>()
            var earlySweeps = 0
            var pairs = 0
            for sample in 0..<168 {
                let high = UInt64(rng.next(1 << 32))
                let seed = RushSeed((high << 32) | UInt64(rng.next(1 << 32)))
                let index = sample % 21 + 1
                let label = "\(venue) seed \(seed.rawValue) wave \(index)"
                let candidate = generator.verifiedWave(seed: seed, venue: venue, index: index)
                let wave = try XCTUnwrap(candidate, label)
                let stage = wave.stage
                let source = try XCTUnwrap(stages.first { $0.id == stage.id })
                let start = State(stage: stage, seed: seed.rawValue)
                boards.insert(start.seating.key)
                sources.insert(stage.id)
                XCTAssertEqual(wave.venue, venue, label)
                XCTAssertEqual(wave.seed, seed)
                XCTAssertEqual(wave.index, index)
                XCTAssertTrue((1...2).contains(wave.moveBound), label)
                XCTAssertEqual(wave.witness.count, wave.moveBound)
                XCTAssertFalse(start.happy, label)
                XCTAssertTrue(start.violations().isEmpty)
                XCTAssertEqual(stage.lastWaveTick, 0)
                XCTAssertEqual(stage.graph, source.graph)
                XCTAssertNil(stage.lanterns.bar)
                XCTAssertNil(stage.remix)
                XCTAssertEqual(stage.duration, wave.budgetTicks + RippleBonus.calming.graceTicks)
                for seat in stage.graph.ids {
                    XCTAssertTrue(stage.cast.contains { start.canMove($0, to: seat) }, label)
                }
                for rider in stage.cast {
                    let original = source.profiles[rider.rawValue]
                    XCTAssertEqual(start.rules(rider).map(\.preference), original.map(\.preference))
                    XCTAssertEqual(start.rules(rider).map(\.need), original.map(\.need))
                }
                if sample < 21 {
                    let again = try XCTUnwrap(reversed.verifiedWave(seed: seed, venue: venue, index: index))
                    XCTAssertEqual(again.stage.fingerprint, stage.fingerprint, label)
                    XCTAssertEqual(again.witness, wave.witness, label)
                    XCTAssertEqual(again.budgetTicks, wave.budgetTicks)
                }
                if wave.moveBound == 2 {
                    pairs += 1
                    XCTAssertNil(Solver.path(start, depth: 1), label)
                    let move = wave.witness[0]
                    let next = try XCTUnwrap(start.projected(move.mover, to: move.to))
                    if LandingFeel.ripple(from: start, to: next) != nil { earlySweeps += 1 }
                }
                let hashes = try replay(wave, label: label)
                for hash in hashes { digest = (digest ^ hash) &* 1099511628211 }
                waves += 1
            }
            XCTAssertEqual(sources.count, 4, venue.rawValue)
            XCTAssertGreaterThan(boards.count, 100, venue.rawValue)
            XCTAssertGreaterThan(pairs, 84, venue.rawValue)
            XCTAssertGreaterThan(earlySweeps, 0, venue.rawValue)
        }
        XCTAssertEqual(waves, 1008)
        print("RushProof waves=\(waves) digest=\(digest)")
    }

    /// Reconstruct the proof with a slower cadence than the admission check.
    /// Each hash covers the physical seating, pending intents and preferences.
    private func replay(_ wave: RushWave, label: String) throws -> [UInt64] {
        let commands = wave.witness.enumerated().map { offset, move in
            Command(tick: (offset + 1) * Ride.hz, event: .drop(move.mover, move.to))
        }
        let ticks = wave.moveBound * Ride.hz + Ride.animTicks
        XCTAssertLessThanOrEqual(ticks, wave.budgetTicks, label)
        let trace = Replay(
            stage: wave.stage, seed: wave.seed.rawValue, tuning: Tuning(), commitGuard: true,
            inputs: commands, ticks: ticks)
        var hashes = [UInt64]()
        var moves = [Move]()
        let end = try trace.reconstructed(stage: wave.stage) { room in
            if !room.violations().isEmpty { XCTFail(label) }
            moves.append(contentsOf: room.lastCommits)
            hashes.append(room.hash)
        }
        XCTAssertEqual(moves, wave.witness, label)
        XCTAssertEqual(hashes, trace.hashes(stage: wave.stage), label)
        XCTAssertTrue(RideRules.allContent(end), label)
        for rider in wave.stage.cast {
            XCTAssertTrue(end.rules(rider).allSatisfy { end.satisfied($0.preference, for: rider) }, label)
        }
        return hashes
    }

    func testINV179InvalidInputAndEndlessTempo() throws {
        let stages = try StageCatalog.load()
        let generator = RushGenerator(stages: stages)
        let empty = RushGenerator(stages: [.legacy])
        let seed = RushSeed(UInt64.max)
        XCTAssertNil(empty.verifiedWave(seed: seed, venue: .bus, index: 1))
        XCTAssertNil(generator.verifiedWave(seed: seed, venue: .bus, index: Int.min))
        XCTAssertNil(generator.verifiedWave(seed: seed, venue: .bus, index: 0))
        for index in Array(1...16) + [Int.max] {
            let wave = try XCTUnwrap(generator.verifiedWave(seed: seed, venue: .bus, index: index))
            let seconds = max(Ride.rushOpeningSeconds - (index - 1), Ride.rushFloorSeconds)
            XCTAssertEqual(wave.budgetTicks, seconds * Ride.hz)
            var clock = wave.clock
            XCTAssertEqual(clock.initialTicks, wave.budgetTicks)
            for _ in 1..<clock.initialTicks { clock.advance() }
            XCTAssertEqual(clock.remainingTicks, 1)
            XCTAssertFalse(clock.granted)
            clock.grant(.calming)
            clock.grant(.calming)
            clock.advance()
            XCTAssertTrue(clock.granted)
            XCTAssertEqual(clock.remainingTicks, RippleBonus.calming.graceTicks)
            for _ in 0..<clock.remainingTicks { clock.advance() }
            XCTAssertTrue(clock.expired)
            var missed = wave.clock
            for _ in 0...missed.initialTicks { missed.advance() }
            missed.grant(.calming)
            XCTAssertFalse(missed.granted)
            XCTAssertEqual(missed.remainingTicks, 0)
        }
    }
}
