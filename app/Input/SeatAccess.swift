import UIKit
import SpriteKit

/// The spoken controls share the same selection, preview, guard and input queue.
final class SpokenSeat: UIAccessibilityElement {
    var choose: (() -> Bool)?
    override func accessibilityActivate() -> Bool { choose?() ?? false }
}

final class SeatAccess {
    private var elements: [SpokenSeat] = []
    private let names = ["Cat", "Owl", "Parrot", "Skunk", "Bunny", "Duckling", "Parent duck", "Dog"]
    private let columns = ["left window", "left aisle", "middle", "right aisle", "right window"]

    private func reason(_ bus: State, _ who: Species) -> String {
        guard let concern = bus.concern(who) else { return "content" }
        switch concern {
        case .window:
            if let sun = bus.litWindow {
                return sun == 0 ? "wants the left window" : "wants the right window"
            }
            return "wants a window"
        case .freshAir: return "too close to the skunk"
        case .sightline: return "the dog blocks the view"
        case .alone: return "wants empty seats on both sides"
        case .near(let friend): return "wants to sit beside the " + names[friend.rawValue]
        case .quiet: return "needs quiet"
        case .company: return "wants some company"
        }
    }
    func refresh(_ scene: RideScene, selected: Species?) {
        guard let canvas = scene.view else { return }
        guard UIAccessibility.isVoiceOverRunning else {
            if !elements.isEmpty { canvas.accessibilityElements = nil; elements.removeAll() }
            return
        }
        if elements.isEmpty {
            canvas.isAccessibilityElement = false
            elements = SeatID.all.map { seat in
                let item = SpokenSeat(accessibilityContainer: canvas)
                item.choose = { [weak scene] in scene?.chooseSpoken(seat) ?? false }
                return item
            }
            canvas.accessibilityElements = elements
        }
        let bus = scene.bus
        for id in SeatID.all {
            let item = elements[id.raw]
            let center = scene.cabin.head(id)
            let root = scene.cabin.root
            let p = root.position.adding(center.x * root.xScale, center.y * root.yScale)
            let w = max(44, 235 * root.xScale), h = max(44, 270 * root.yScale)
            item.accessibilityFrameInContainerSpace = CGRect(
                x: p.x - w / 2, y: canvas.bounds.height - p.y - h / 2, width: w, height: h)
            let label = (id.row == 0 ? "Front, " : "Rear, ") + columns[id.column]
            let rider = bus.seating.occupant(id)
            let detail =
                rider.map { names[$0.rawValue] + ", " + reason(bus, $0) }
                ?? (bus.seating.locked(id) ? "reserved" : "empty")
            item.accessibilityLabel = bus.ended ? "Ride complete" : label + ". " + detail
            item.accessibilityTraits = .button
            if bus.ended {
                item.accessibilityHint = "Double tap for a new ride."
            } else if let selected {
                if rider == selected {
                    item.accessibilityTraits.insert(.selected)
                    item.accessibilityHint = "Double tap to deselect."
                } else if bus.canMove(selected, to: id) {
                    item.accessibilityHint = "Double tap to move " + names[selected.rawValue] + " here."
                } else {
                    item.accessibilityHint = "Unavailable for this move."
                }
            } else {
                item.accessibilityHint = rider == nil ? nil : "Double tap to select."
            }
        }
    }
}
