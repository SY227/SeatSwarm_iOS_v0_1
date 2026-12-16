import UIKit
import SpriteKit

/// The spoken controls share the same selection, preview, guard and input queue.
final class SpokenSeat: UIAccessibilityElement {
    var choose: (() -> Bool)?
    override func accessibilityActivate() -> Bool { choose?() ?? false }
}

final class SeatAccess {
    private var elements: [SpokenSeat] = []
    private var stage: Int?
    private let names = ["Cat", "Owl", "Parrot", "Skunk", "Bunny", "Duckling", "Parent duck", "Dog"]

    private func reason(_ bus: State, _ who: Species) -> String {
        guard let concern = bus.concern(who) ?? bus.rules(who).first?.preference else { return "content" }
        if bus.concern(who) == nil {
            if concern == .bakery { return "content, enjoying the smell of fresh bread" }
            switch concern.family {
            case .smell: return "content, cares about fresh air"
            case .noise: return "content, cares about sound"
            case .view: return "content, cares about the view"
            case .proximity: return "content, cares about nearby riders"
            }
        }
        switch concern {
        case .window:
            if bus.stage.venue == .concert || bus.stage.venue == .theater {
                return "wants a clear view from a side section"
            }
            if let sun = bus.litWindow {
                return sun == 0 ? "wants the left window" : "wants the right window"
            }
            return "wants a window"
        case .openView:
            let blocked = bus.exterior.scenery == .wall || bus.exterior.scenery == .tunnel
            let side = bus.exterior.side
            if side == .left || side == .right {
                return "wants an open view" + direction(blocked ? (side == .left ? .right : .left) : side)
            }
            return "wants an open view"
        case .scenery(let scene): return "wants a view of the " + scene.rawValue
        case .bakery: return "wants to smell fresh bread by the kitchen"
        case .freshAir: return "needs fresh air"
        case .sightline: return "the dog blocks the view"
        case .clearSightline:
            if let seat = bus.seating.seat(of: who) {
                if bus.graph[seat].tags.contains("pillar") { return "the pillar blocks the view" }
                if let front = bus.graph[seat].front, let other = bus.seating.occupant(SeatID(front)) {
                    return names[other.rawValue] + " blocks the view"
                }
            }
            return "needs a clear sightline"
        case .alone: return "wants an empty place beside them on each side"
        case .near(let friend): return "wants to sit beside the " + names[friend.rawValue]
        case .nearGroup: return "wants to sit with the ducks"
        case .quiet: return "needs quiet"
        case .company: return "wants some company"
        case .likesNoise: return "wants a livelier spot"
        case .sheltered: return "wants shelter from the breeze"
        case .faceTravel: return "wants to face the direction of travel"
        }
    }

    private func direction(_ side: Side) -> String {
        switch side {
        case .left: return " on the left"
        case .right: return " on the right"
        case .front: return " ahead"
        case .both: return " on both sides"
        case .none: return ""
        }
    }
    private func seatName(_ seat: Cushion, in bus: State) -> String {
        var name = "Row \(seat.row + 1), seat \(seat.column + 1)"
        if bus.stage.venue == .cafe {
            name += ", table \(seat.group + 1)"
        }
        for tag in seat.tags {
            switch tag {
            case "loud" where bus.stage.twists.contains("speakers"): name += ", near the speakers"
            case "draft": name += ", in a draft"
            case "reverse": name += ", facing backward"
            case "pillar": name += ", behind a pillar"
            case "kitchen": name += ", by the kitchen"
            case "dance": name += ", by the dance floor"
            default: break
            }
        }
        if seat.side != .none {
            let view = bus.exterior
            if seat.tags.contains("window") {
                let audience = bus.stage.venue == .theater || bus.stage.venue == .concert
                let side = audience ? ", side section" : ", window"
                name += side + direction(seat.side)
            }
            if view.visible(from: seat.side) { name += ", " + view.scenery.rawValue }
            if let next = bus.upcoming {
                name += ", approaching " + next.scenery.rawValue + direction(next.side)
            }
        }
        return name
    }

    private func controls(_ canvas: SKView) -> [Any] {
        canvas.subviews.compactMap { $0 as? RideTicket }.filter { !$0.isHidden }.map { $0 as Any }
    }
    func refresh(_ scene: RideScene, selected: Species?) {
        guard let canvas = scene.view else { return }
        guard UIAccessibility.isVoiceOverRunning else {
            if !elements.isEmpty { canvas.accessibilityElements = nil; elements.removeAll() }
            return
        }
        let bus = scene.bus
        if stage != bus.stage.id || elements.isEmpty {
            stage = bus.stage.id
            canvas.isAccessibilityElement = false
            elements = bus.graph.ids.map { seat in
                let item = SpokenSeat(accessibilityContainer: canvas)
                item.choose = { [weak scene] in scene?.chooseSpoken(seat) ?? false }
                return item
            }
            canvas.accessibilityElements = controls(canvas) + elements.map { $0 as Any }
        } else if canvas.accessibilityElements == nil {
            canvas.accessibilityElements = controls(canvas) + elements.map { $0 as Any }
        }
        for id in bus.graph.ids {
            let item = elements[id.raw]
            let center = scene.cabin.head(id)
            let size = scene.cabin.targetSize(id)
            let root = scene.cabin.root
            let p = scene.convertPoint(toView: root.convert(center, to: scene))
            let minimum = CGFloat(Ride.minTargetPoints)
            let w = max(minimum, size.width * root.xScale * scene.cabin.zoom),
                h = max(minimum, size.height * root.yScale * scene.cabin.zoom)
            item.accessibilityFrameInContainerSpace = CGRect(
                x: p.x - w / 2, y: p.y - h / 2, width: w, height: h)
            let label = seatName(bus.graph[id], in: bus)
            let rider = bus.seating.occupant(id)
            let detail =
                rider.map { names[$0.rawValue] + ", " + reason(bus, $0) }
                ?? (bus.seating.locked(id) ? "reserved" : "empty")
            item.accessibilityLabel = bus.ended ? "Stop complete" : label + ". " + detail
            item.accessibilityTraits = .button
            if bus.ended {
                item.accessibilityHint =
                    scene.awaitingAdvance
                    ? "The journey continues automatically." : "Double tap to ride again."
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
