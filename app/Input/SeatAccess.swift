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
    private var included: [ObjectIdentifier] = []

    private func detail(_ room: State, _ who: Species) -> String {
        var words = RuleReadout(room, selected: who).spoken
        guard let id = room.seating.seat(of: who) else { return words }
        let seat = room.graph[id]
        for rule in room.rules(who) where !room.satisfied(rule.preference, for: who) {
            switch rule.preference {
            case .clearSightline, .sightline:
                if seat.tags.contains("pillar") && rule.preference == .clearSightline {
                    words += " A pillar blocks the view."
                } else if let front = seat.front, let other = room.seating.occupant(SeatID(front)) {
                    words += " " + other.riderName + " blocks the view."
                }
            case .freshAir:
                if room.graph.links(id).contains(where: { room.seating.occupant(SeatID($0)) == .skunk }) {
                    words += " Skunk is next door."
                }
            default: break
            }
        }
        return words
    }

    private func direction(_ side: Side) -> String {
        switch side {
        case .left: return " at the top"
        case .right: return " at the bottom"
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

    private func controls(_ canvas: SKView) -> [UIView] {
        canvas.subviews.filter {
            !$0.isHidden && $0.alpha > 0
                && ($0 is RideTicket || $0.accessibilityIdentifier == "ride.note"
                    || $0.accessibilityIdentifier == "ride.completion")
        }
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
            included.removeAll()
            canvas.accessibilityElements = nil
        }
        let current = controls(canvas)
        let ids = current.map { ObjectIdentifier($0) }
        if ids != included || canvas.accessibilityElements == nil {
            included = ids
            canvas.accessibilityElements = current.map { $0 as Any } + elements.map { $0 as Any }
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
                rider.map { self.detail(bus, $0) }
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
                    item.accessibilityHint = "Double tap to move " + selected.riderName + " here."
                } else {
                    item.accessibilityHint = "Unavailable for this move."
                }
            } else {
                item.accessibilityHint = rider == nil ? nil : "Double tap to select."
            }
        }
    }
}
