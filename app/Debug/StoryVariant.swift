#if targetEnvironment(simulator)
    import Foundation
    import SpriteKit

    extension RideController {
        /// Exercise the native scene path using a copy of the first cafe.
        /// The presentation can be skipped without touching the stored stamp.
        func qaStoryVariant() -> String {
            guard game.isolated, let stage = stages.first(where: { $0.id == 9 }) else {
                return "FAIL story probe needs an isolated cafe"
            }
            let before = StoryLedger.book.stamps
            var world = State(stage: stage)
            var book = StoryBook()
            guard let mum = world.seating.seat(of: .parentDuck),
                let slot = world.graph.links(mum).first(where: { world.seating.occupant(SeatID($0)) == nil })
            else { return "FAIL cafe opening changed" }
            world.advance([.drop(.duckling, SeatID(slot))])
            for _ in 0...world.tuning.animTicks { world.advance() }
            let start = ProcessInfo.processInfo.systemUptime
            let earned = book.collect(world)
            guard !earned.isEmpty, book.collect(world).isEmpty else { return "FAIL stamp repeat" }
            let page = Postcard(
                size: game.size, page: .transition(17), next: .theater, reduced: false, still: true)
            let layers = page.qaStoryLayers(book)
            let speakers = StoryLedger.speakers(for: earned)
            if !speakers.isEmpty { game.vignette(speakers) }
            let elapsed = (ProcessInfo.processInfo.systemUptime - start) * 1000
            let diorama = StoryLedger.delivery == .diorama
            let vignette = StoryLedger.delivery == .vignette
            guard layers.seals == earned.count, layers.guests == (diorama ? earned.count : 0),
                speakers.isEmpty != vignette, StoryLedger.book.stamps == before
            else { return "FAIL native stamp delivery" }
            return "story \(StoryLedger.delivery) seals=\(layers.seals) map=\(layers.guests) "
                + "speakers=\(speakers.count) setupMS=\(elapsed)"
        }
    }
#endif
