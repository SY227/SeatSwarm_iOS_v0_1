import StageIO
import XCTest
@testable import SeatCore

/// INV-25. Guarded legal exchanges used to trap riders at two-place tables
/// and in the covered cabin. A three-exchange search could not increase the
/// room score. These are the first failing seeds per room from the independent
/// random walk over 227...426, separate from the real-time swarm.
final class PlateauSeeds: XCTestCase {
    func testFreeChoiceAfterTableAndCabinExchanges() throws {
        let seeds = [
            16: 240, 25: 263, 26: 231, 27: 237, 28: 360, 29: 236,
            30: 231, 31: 231, 32: 236, 36: 284, 37: 230, 38: 269,
            39: 245, 40: 249, 41: 239, 42: 237, 47: 269, 48: 245,
        ]
        let stages = try StageCatalog.load()
        for id in seeds.keys.sorted() {
            let stage = try XCTUnwrap(stages.first { $0.id == id })
            let seed = UInt64(try XCTUnwrap(seeds[id]))
            var random = RNG(seed: seed ^ 0xB055_A57A)
            var world = State(stage: stage, seed: seed)
            for wave in StageFixtures.boundaries(stage) {
                world.waitTicks(wave - world.tick)
                for step in 0..<25 {
                    let label = "Stop \(id), seed \(seed), wave \(wave), exchange \(step)"
                    if !world.happy {
                        XCTAssertNotNil(Solver.path(world, depth: 3, happy: false), label)
                    }
                    var chosen: State?
                    for _ in 0..<32 {
                        let rider = stage.cast[random.next(stage.cast.count)]
                        let to = SeatID(random.next(world.graph.count))
                        if let next = world.projected(rider, to: to) {
                            chosen = next
                            break
                        }
                    }
                    if chosen == nil {
                        var choices = [State]()
                        for rider in stage.cast {
                            guard let source = world.seating.seat(of: rider) else { continue }
                            for to in world.graph.ids {
                                if to.raw < source.raw && world.seating.occupant(to) != nil { continue }
                                if let next = world.projected(rider, to: to) { choices.append(next) }
                            }
                        }
                        guard !choices.isEmpty else { return XCTFail(label) }
                        chosen = choices[random.next(choices.count)]
                    }
                    world = try XCTUnwrap(chosen, label)
                }
            }
        }
    }
}
