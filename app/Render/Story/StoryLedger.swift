import SpriteKit
import os
import UIKit

/// Journal writes happen on the first qualifying seating, before any
/// presentation can be skipped. Replaying a postcard has no write path.
@MainActor
enum StoryLedger {
    private static let key = JourneyReset.stories
    static private(set) var book: StoryBook = {
        guard let bytes = UserDefaults.standard.data(forKey: key),
            let saved = try? PropertyListDecoder().decode(StoryBook.self, from: bytes)
        else { return StoryBook() }
        return saved
    }()

    /// Read once at room entry. The existing v1 stamp write also saves the keepsake.
    static var carried: [Keepsake] { BuildOptions.story ? book.keepsakes : [] }

    private static var last: (UInt64, UInt64, Int, Int, Int?, Int?)?

    static func resetProgress() {
        book = StoryBook()
        last = nil
    }

    static func observe(_ room: State) -> [Species] {
        guard BuildOptions.story, (1...48).contains(room.stage.id),
            room.swaps.isEmpty, room.metrics.committed > 0
        else { return [] }
        let sample = (
            room.stage.fingerprint, room.seating.key, room.phase, room.metrics.committed,
            room.noisyRow, room.sun
        )
        if let last, last == sample { return [] }
        last = sample
        let earned = book.collect(room)
        guard !earned.isEmpty else { return [] }
        os_signpost(.begin, log: BuildOptions.log, name: "Postcard save")
        defer { os_signpost(.end, log: BuildOptions.log, name: "Postcard save") }
        if let bytes = try? PropertyListEncoder().encode(book) {
            UserDefaults.standard.set(bytes, forKey: key)
        }
        return speakers(for: earned)
    }

    static func speakers(for beats: [ArcBeat]) -> [Species] {
        beats.flatMap { $0.riders }
    }

    static func summary(in venue: Venue, lanterns: Int) -> String {
        let stamps = book.goals(in: venue).filter { book.stamps.contains($0) }.count
        return "Postcard  ·  \(stamps)/3"
    }

    static func showGoals(in venue: Venue, lanterns: Int, from host: UIViewController?) {
        guard let host, host.presentedViewController == nil else { return }
        let goals = book.goals(in: venue)
        let stamps = goals.filter { book.stamps.contains($0) }.count
        let gold = DailyJournal.collectedStops(venue).count
        let light = lanterns * 100 / 24
        let stickers = (stamps + gold) * 100 / 11
        let progress = stamps * 100 / 3
        let percent = "Lanterns \(light)%  ·  Stickers \(stickers)%  ·  Goals \(progress)%"
        var lines = [percent]
        let souvenirs = book.keepsakes(in: venue)
        for goal in goals {
            if let item = souvenirs.first(where: { $0.arc == goal.arc }) {
                lines.append("✓ " + item.postcard(in: venue))
            } else {
                lines.append("○ " + goal.route)
            }
        }
        if let epilogue = book.epilogue(in: venue), gold == 8, lanterns == 24 {
            lines.append(epilogue)
        }
        let page = UIAlertController(
            title: "Postcard goals", message: lines.joined(separator: "\n\n"), preferredStyle: .alert)
        page.addAction(UIAlertAction(title: "Back to map", style: .cancel))
        host.present(page, animated: true)
    }
}

/// Keep the visit's prop and actor on the same projection as the room.
/// A travelling ticket at the origin preserves a live, identifiable drop
/// target. A direct hold or swap immediately recalls the actor.
final class StoryVisitArt {
    private var visit: StoryVisit?
    private let actor = SKSpriteNode()
    private let ticket = SKSpriteNode()
    private let portrait = SKSpriteNode()
    private let wish = SKSpriteNode()
    private var threshold = Art.door

    func prepare(_ stage: StageDefinition, in cabin: Cabin) {
        visit = StoryVisit(stage)
        guard let visit, let door = stage.layout?.doors.first else { return }
        threshold = CGPoint(
            x: CGFloat(door.x + door.width / 2),
            y: Art.planSize.height - CGFloat(door.y + door.height / 2))
        actor.texture = cabin.passenger(visit.rider).smiles.texture
        actor.size = CGSize(width: 195, height: 195)
        actor.zPosition = 44
        portrait.texture = actor.texture
        portrait.size = CGSize(width: 89, height: 89)
        portrait.position = CGPoint(x: -34, y: 0)
        wish.texture = RiderSigns.preparedGlyph(RuleGlyph(visit.wish))
        wish.size = CGSize(width: 61, height: 61)
        wish.position = CGPoint(x: 39, y: 0)
        if ticket.parent == nil {
            ticket.texture = Prewarm.ticket
            ticket.size = CGSize(width: 170, height: 114)
            ticket.zPosition = 45
            ticket.addChild(portrait)
            ticket.addChild(wish)
            cabin.root.addChild(ticket)
            cabin.root.addChild(actor)
        }
    }

    func draw(_ room: State, in cabin: Cabin, reduced: Bool, selected: Species?) {
        actor.isHidden = true
        ticket.isHidden = true
        guard let visit, visit.warning(at: room.tick),
            selected != visit.rider, !room.swaps.contains(where: { $0.move.touches(visit.rider) })
        else { return }
        let t = CGFloat(room.tick - visit.warningTick) / CGFloat(Ride.telegraphTicks)
        let seat = room.seating.seat(of: visit.rider)
        let start = seat.map { cabin.head($0) } ?? threshold
        ticket.isHidden = false
        ticket.position = start
        ticket.alpha = 1
        if reduced || visit.reboarding {
            ticket.position = start.adding(0, 72)
            return
        }
        let phase = min(1, min(t, 1 - t) / 0.46)
        let away = phase * phase * (3 - 2 * phase)
        let handoff = min(1, away * 8)
        let rider = cabin.passenger(visit.rider)
        rider.body.alpha = 1 - handoff
        ticket.alpha = handoff
        actor.isHidden = false
        actor.position = start.mixed(threshold, away).adding(0, 32 * abs(sin(t * 8 * .pi)))
        actor.zRotation = 0.09 * sin(t * 8 * .pi)
        actor.setScale(1 - 0.22 * away)
        actor.alpha = handoff * min(1, max(0, (abs(t - 0.5) - 0.025) * 19))
    }
}

extension Cabin {
    func storyVisit(_ room: State, reduced: Bool, selected: Species? = nil) {
        storyArt.draw(room, in: self, reduced: reduced, selected: selected)
    }
}
