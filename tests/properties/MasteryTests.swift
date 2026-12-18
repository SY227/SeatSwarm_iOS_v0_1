import Foundation
import SeatCore
import SeatFlow
import StageIO
import XCTest

final class MasteryTests: XCTestCase {
    /// A real bus exchange reunites the ducks and leaves Bunny alone.
    /// Replay with the same inputs and compare against an unobserved run.
    func testINV180CalmingRippleTwentyReplays() throws {
        let stages = try StageCatalog.load()
        let stage = try XCTUnwrap(stages.first { $0.id == 7 })
        let commands = [
            Command(tick: 1, event: .drop(.parrot, SeatID(3))),
            Command(tick: 61, event: .drop(.parentDuck, SeatID(11))),
        ]
        let trace = Replay(
            stage: stage, seed: 227, tuning: Tuning(), commitGuard: false, inputs: commands, ticks: 100)
        let control = try trace.reconstructed(stage: stage) { _ in }
        let wave = try XCTUnwrap(
            RushGenerator(stages: stages).verifiedWave(seed: RushSeed(227), venue: .bus, index: 1))
        let bar = try XCTUnwrap(stage.lanterns.bar)
        for _ in 0..<20 {
            var prior = State(stage: stage, commitGuard: false)
            var clock = wave.clock
            var grants = [Int]()
            let result = try trace.reconstructed(stage: stage) { room in
                defer { prior = room }
                let landings = LandingFeel.events(from: prior, to: room, chains: true)
                XCTAssertEqual(landings.count, room.lastCommits.count)
                for landing in landings {
                    XCTAssertEqual(landing.ripple, LandingFeel.ripple(from: prior, to: room))
                    guard let bonus = landing.ripple else { continue }
                    XCTAssertTrue(landing.sweep)
                    XCTAssertEqual(landing.chain, [.bunny, .duckling, .parentDuck])
                    XCTAssertEqual(bonus, .calming)
                    grants.append(room.tick)
                    clock.grant(bonus)
                }
                clock.advance()
            }
            XCTAssertEqual(grants, [61 + Ride.animTicks])
            XCTAssertEqual(clock.remainingTicks, wave.budgetTicks - trace.ticks + 2 * Ride.hz)
            XCTAssertEqual(result.hash, control.hash)
            XCTAssertEqual(result.score, control.score)
            for who in stage.cast {
                for rule in result.rules(who) {
                    XCTAssertEqual(
                        result.satisfied(rule.preference, for: who),
                        control.satisfied(rule.preference, for: who))
                }
            }
            let after = try XCTUnwrap(result.stage.lanterns.bar)
            XCTAssertEqual(after.gold.ticks, bar.gold.ticks)
            XCTAssertEqual(after.silver.ticks, bar.silver.ticks)
            XCTAssertEqual(after.award(firstHappy: bar.gold.ticks), 3)
            XCTAssertEqual(after.award(firstHappy: bar.silver.ticks), 2)
            XCTAssertEqual(after.award(firstHappy: nil), 1)
        }
        print("INV-180 reproduced one committed sweep on 20/20 traces, with unchanged wishes and awards.")
    }

    func testINV180IndependentPairsDoNotPoolAndCancelledDropsEarnNothing() throws {
        let stage = try XCTUnwrap(StageCatalog.load().first { $0.id == 5 })
        let opening = State(stage: stage, commitGuard: false)
        var room = opening
        room.advance([.drop(.parrot, SeatID(10)), .drop(.duckling, SeatID(8))])
        XCTAssertTrue(LandingFeel.events(from: opening, to: room, chains: true).isEmpty)
        room.waitTicks(Ride.animTicks)
        let events = LandingFeel.events(from: opening, to: room, chains: true)
        XCTAssertEqual(events.map { $0.chain.count }, [2, 2])
        XCTAssertTrue(events.compactMap(\.ripple).isEmpty)
        room = opening
        room.advance([.drop(.parrot, SeatID(10)), .cancel(.parrot)])
        room.waitTicks(Ride.animTicks)
        XCTAssertTrue(LandingFeel.events(from: opening, to: room, chains: true).isEmpty)
    }

    func testINV181CampaignParMatchesEveryTimedSolverWitness() throws {
        let stages = try StageCatalog.load()
        XCTAssertEqual(stages.map(\.id), Array(1...48))
        for stage in stages {
            let path = String(format: "replays/golden/stages/%02d.json", stage.id)
            let data = try Data(contentsOf: StageFixtures.root.appendingPathComponent(path))
            let trace = try JSONDecoder().decode(Replay.self, from: data)
            let room = try trace.reconstructed(stage: stage) { _ in }
            XCTAssertEqual(room.metrics.committed, stage.lanterns.moves, path)
            XCTAssertEqual(stamps(room), [.par], path)
            XCTAssertEqual(stamps(room, ripple: true), [.par, .ripple], path)
            XCTAssertEqual(stamps(room, undos: 1, ripple: true), [.ripple], path)
        }
        print("INV-181 verified Par Stamp and undo exclusion on all 48 timed campaign witnesses.")
    }

    private func stamps(_ room: State, undos: Int = 0, ripple: Bool = false) -> Set<MasteryStamp> {
        MasteryStamp.earned(in: room, finished: room.ended, undos: undos, earnedRipple: ripple)
    }

    func testINV181DailyAtAndBelowPar() throws {
        let puzzle = try DailySeat().generate(date: 0)
        let stage = puzzle.stage
        // The first and last views face the same way. Waiting through the
        // first two legs is legal and uses fewer moves than the full path.
        for commands in [puzzle.solution, Array(puzzle.solution.suffix(2))] {
            let trace = Replay(
                stage: stage, seed: 227, tuning: Tuning(), commitGuard: false,
                inputs: commands, ticks: stage.duration)
            let room = try trace.reconstructed(stage: stage) { _ in }
            XCTAssertEqual(room.metrics.committed, commands.count)
            XCTAssertLessThanOrEqual(commands.count, stage.lanterns.moves)
            XCTAssertEqual(stamps(room, ripple: true), [.par, .ripple])
            XCTAssertTrue(stamps(room, undos: 1).isEmpty)
        }
    }

    func testINV181OverParAndRecordedUndo() throws {
        let stage = try XCTUnwrap(StageCatalog.load().first)
        for undo in [false, true] {
            var room = State(stage: stage, commitGuard: false)
            for turn in 0..<3 {
                let target = try XCTUnwrap(room.seating.seat(of: .owl))
                room.advance([undo && turn == 1 ? .undo : .drop(.duckling, target)])
                room.waitTicks(Ride.animTicks + Ride.seatGraceTicks)
            }
            XCTAssertTrue(stamps(room).isEmpty)
            room.waitTicks(stage.duration - room.tick)
            XCTAssertTrue(room.happy)
            XCTAssertEqual(MoveReceipt(room).moves, undo ? 1 : 3)
            XCTAssertEqual(room.metrics.undos, undo ? 1 : 0)
            XCTAssertTrue(stamps(room).isEmpty)
        }
    }

    func testINV181CheckpointRetainsRewindAndSweepAfterTraceTruncation() throws {
        let stage = try XCTUnwrap(StageCatalog.load().first { $0.id == 7 })
        let opening = State(stage: stage)
        let trace = Replay(
            stage: stage, seed: opening.seed, tuning: opening.tuning, commitGuard: true,
            inputs: [], ticks: opening.tick)
        let old = try RideSnapshot.capture(opening, trace: trace)
        let plain = try RideSnapshot.decode(old)
        XCTAssertNil(plain.undos)
        XCTAssertNil(plain.earnedRipple)
        let data = try RideSnapshot.capture(opening, trace: trace, undos: 2, earnedRipple: true)
        let saved = try RideSnapshot.decode(data)
        XCTAssertEqual(saved.undos, 2)
        XCTAssertEqual(saved.earnedRipple, true)
        XCTAssertEqual(try saved.restore(stage: stage).room.hash, opening.hash)
    }
}
