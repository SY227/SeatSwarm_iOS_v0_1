import SeatCore
import SeatFlow
import StageIO
import XCTest

/// INV-61. Look at violated signs and the bubble for the seat under a
/// finger. No solver route, future event, hidden score or seat assignment.
private struct Novice {
    private var random: RNG
    private(set) var attempts = 0
    private(set) var mistakes = 0
    private(set) var firstCorrect: Int?

    init(seed: UInt64) {
        random = RNG(seed: seed ^ 0xB055_A57A)
    }

    private mutating func chooseSeat(_ room: State, _ note: RuleReadout) -> (Species, SeatID)? {
        var choices: [(Species, SeatID)] = []
        var high = note.happy
        for rider in room.stage.cast {
            let signs = note.signs(for: rider, mode: .unhappy)
            guard signs.contains(where: { $0.status == .violated }) else { continue }
            for seat in room.graph.ids {
                let bubble = RuleReadout(room, selected: rider, target: seat)
                guard let count = bubble.previewHappy, count > note.happy else { continue }
                if count > high {
                    high = count
                    choices.removeAll(keepingCapacity: true)
                }
                if count == high { choices.append((rider, seat)) }
            }
        }
        // When no red sign has an obvious direct fix, try another
        // available exchange. Neutral moves can free a needed seat.
        if choices.isEmpty {
            for rider in room.stage.cast {
                for seat in room.graph.ids where room.canMove(rider, to: seat) {
                    choices.append((rider, seat))
                }
            }
        }
        return choices.isEmpty ? nil : choices[random.next(choices.count)]
    }

    mutating func firstWin(in stage: StageDefinition, seed: UInt64) -> Int? {
        var room = State(stage: stage, seed: seed)
        while !room.ended {
            if RuleReadout(room).allHappy { return room.tick }
            let reaction = 90 + random.next(91)
            room.waitTicks(reaction - 1)
            guard !room.ended else { break }
            let note = RuleReadout(room)
            if note.allHappy { return room.tick }
            guard let (rider, aim) = chooseSeat(room, note) else { continue }
            attempts += 1
            var target = aim
            if random.next(100) < 15 {
                // A miss may be rejected by the normal guard.
                let source = room.seating.seat(of: rider)
                let others = room.graph.ids.filter { $0 != aim && $0 != source }
                target = others[random.next(others.count)]
                mistakes += 1
            }
            let count = room.metrics.committed
            room.advance([.drop(rider, target)])
            room.waitTicks(room.tuning.animTicks)
            let result = RuleReadout(room)
            if firstCorrect == nil && room.metrics.committed > count && result.happy > note.happy {
                firstCorrect = room.tick
            }
            if result.allHappy { return room.tick }
        }
        return nil
    }
}

final class NoviceTests: XCTestCase {
    func testINV61NoviceReadsTheSigns() throws {
        let stages = try StageCatalog.load().filter { $0.venue == .bus }
        XCTAssertEqual(stages.count, 8)
        let seeds = 227...426
        var fullRoute = Set(seeds)
        var total = 0
        var misses = 0
        for stage in stages {
            var first = [Int]()
            var wins = [Int]()
            for seed in seeds {
                var player = Novice(seed: UInt64(seed))
                if let time = player.firstWin(in: stage, seed: UInt64(seed)) {
                    wins.append(time)
                } else {
                    fullRoute.remove(seed)
                }
                // Keep missed attempts in the median as timeouts.
                first.append(player.firstCorrect ?? stage.duration)
                total += player.attempts
                misses += player.mistakes
            }
            let ordered = first.sorted()
            let median = (ordered[99] + ordered[100]) / 2
            let win = wins.sorted().dropFirst(99).first ?? -1
            print(
                "INV-61 stop \(stage.id) reached all happy \(wins.count)/200. "
                    + "Median first correct \(median) ticks. Median win \(win) ticks."
            )
            XCTAssertGreaterThanOrEqual(wins.count, 180, "Stop \(stage.id)")
            if stage.id == 2 { XCTAssertLessThanOrEqual(median, 15 * Ride.hz) }
        }
        print("INV-61 all eight \(fullRoute.count)/200, wrong seats \(misses)/\(total)")
        XCTAssertGreaterThanOrEqual(fullRoute.count, 180)
        XCTAssertGreaterThan(misses * 100, total * 12)
        XCTAssertLessThan(misses * 100, total * 18)
    }
}
