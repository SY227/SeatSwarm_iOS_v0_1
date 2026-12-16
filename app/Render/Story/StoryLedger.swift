import SpriteKit
import UIKit

/// Journal writes happen on the first qualifying seating, before any
/// presentation can be skipped. Replaying a postcard has no write path.
@MainActor
enum StoryLedger {
    enum Delivery { case card, vignette, diorama }
    #if SW_J_A
        static let delivery = Delivery.card
    #elseif SW_J_C
        static let delivery = Delivery.diorama
    #else
        static let delivery = Delivery.vignette
    #endif

    private static let key = "seatSwarm.stories.v1"
    static private(set) var book: StoryBook = {
        guard let bytes = UserDefaults.standard.data(forKey: key),
            let saved = try? PropertyListDecoder().decode(StoryBook.self, from: bytes)
        else { return StoryBook() }
        return saved
    }()

    private static var last: (UInt64, UInt64, Int, Int, Int?, Int?)?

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
        if let bytes = try? PropertyListEncoder().encode(book) {
            UserDefaults.standard.set(bytes, forKey: key)
        }
        return speakers(for: earned)
    }

    static func speakers(for beats: [ArcBeat]) -> [Species] {
        guard delivery == .vignette else { return [] }
        return beats.flatMap { $0.riders }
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
        let percent =
            "Lanterns \(lanterns * 100 / 24)%  ·  Stickers \((stamps + gold) * 100 / 11)%  ·  Goals \(stamps * 100 / 3)%"
        var lines = [percent]
        for goal in goals {
            lines.append(book.stamps.contains(goal) ? "✓ " + goal.text : "○ " + goal.route)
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

extension Cabin {
    /// During the 144-tick lead a tiny hand-delivered picture travels to
    /// the door and returns. The physical seat always accepts a new rider.
    func storyVisit(_ room: State, reduced: Bool) {
        let token = "visitStamp"
        guard let visit = StoryVisit(room.stage), visit.warning(at: room.tick) else {
            root.childNode(withName: token)?.removeFromParent()
            return
        }
        let sprite: SKSpriteNode
        if let prior = root.childNode(withName: token) as? SKSpriteNode {
            sprite = prior
        } else {
            sprite = SKSpriteNode(texture: Art.load("Ticket", "Assets/Props"))
            sprite.size = CGSize(width: 108, height: 78)
            sprite.zPosition = 49
            sprite.name = token
            let photo = SKSpriteNode(texture: passenger(visit.rider).smiles.texture)
            photo.size = CGSize(width: 70, height: 70)
            photo.zPosition = 1
            sprite.addChild(photo)
            root.addChild(sprite)
        }
        let now = CGFloat(room.tick - visit.warningTick) / CGFloat(Ride.telegraphTicks)
        let destination = room.seating.seat(of: visit.rider).map { head($0) } ?? Art.door
        let fraction = reduced ? 0 : abs(sin(now * .pi))
        sprite.position = destination.mixed(Art.door, fraction).adding(0, 62)
        sprite.alpha = reduced ? 0.74 : 0.8 * sin(now * .pi)
        sprite.zRotation = reduced ? 0 : sin(now * .pi * 4) * 0.18
    }
}
