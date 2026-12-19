import UIKit
import SpriteKit

/// The spoken controls share the same selection, preview, guard and input queue.
final class SpokenSeat: UIAccessibilityElement {
    var choose: (() -> Bool)?
    private lazy var move = UIAccessibilityCustomAction(
        name: "Move to seat…", target: self, selector: #selector(moveToSeat(_:)))
    override func accessibilityActivate() -> Bool { choose?() ?? false }

    func offerMove(_ available: Bool) {
        accessibilityCustomActions = available ? [move] : nil
    }

    @objc func moveToSeat(_ action: UIAccessibilityCustomAction) -> Bool {
        guard action === move, accessibilityCustomActions?.first === action else { return false }
        return accessibilityActivate()
    }
}

final class SeatAccess {
    private var elements: [SpokenSeat] = []
    private var stage: Int?
    private var signs: [UIAccessibilityElement] = []
    private var included: [ObjectIdentifier] = []
    private var route = [NSObject]()
    private var cursor = 0

    private func detail(_ room: State, _ who: Species) -> String {
        var words = RuleReadout(room, selected: who).spoken
        guard let id = room.seating.seat(of: who) else { return words }
        let seat = room.graph[id]
        let isHappy = room.rules(who).allSatisfy { !$0.need || room.satisfied($0.preference, for: who) }
        let name = who.riderName
        words = name + (isHappy ? ", happy" : ", unhappy") + String(words.dropFirst(name.count))
        for rule in room.rules(who) where !room.satisfied(rule.preference, for: who) {
            switch rule.preference {
            case .clearSightline, .sightline:
                if seat.tags.contains("pillar") && rule.preference == .clearSightline {
                    words += " A pillar blocks the view."
                } else if let front = seat.front, let other = room.seating.occupant(SeatID(front)) {
                    words += " " + other.riderName + " blocks the view."
                }
            case .freshAir:
                let neighbours = Adjacency.neighbours(of: id, in: room.graph)
                if neighbours.contains(where: { room.seating.occupant($0.seat) == .skunk }) {
                    words += " Skunk is next door."
                }
            case .near, .avoid, .alone, .bakery, .quiet, .company, .window, .openView, .scenery,
                .likesNoise, .sheltered, .faceTravel, .nearGroup:
                break
            }
        }
        return words
    }

    /// Mirrors the seat outlines in the virtual seat itself. No second
    /// accessibility target is needed for the ring or for vacant seats.
    static func neighbourhood(_ seat: SeatID, in room: State, quiet: Bool) -> String {
        let direct = Adjacency.neighbours(of: seat, in: room.graph)
        let names = direct.map { link in
            let rider = room.seating.occupant(link.seat)?.riderName ?? "Empty seat"
            let position = Reach.neighbour(link.kind).spoken
            return rider + " " + position
        }
        var words = "Neighbours: " + (names.isEmpty ? "none" : names.joined(separator: ", ")) + "."
        if quiet {
            let outer = Adjacency.earshot(of: seat, in: room.graph).subtracting(direct.map(\.seat))
            let people = outer.sorted { $0.raw < $1.raw }.compactMap { room.seating.occupant($0)?.riderName }
            if !people.isEmpty {
                words += " Also " + Reach.earshot.spoken + ": " + people.joined(separator: ", ") + "."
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

    /// A rotor step follows one passenger's sign, then the pinned paper
    /// and the ticket. Stepping past the ticket reaches the next passenger.
    private func rotor() -> UIAccessibilityCustomRotor {
        UIAccessibilityCustomRotor(name: "Riders and wishes") { [weak self] search in
            guard let self, !self.route.isEmpty else { return nil }
            let count = self.route.count
            let current = search.currentItem.targetElement as AnyObject
            let forward = search.searchDirection == .next
            let from: Int
            if self.cursor < count, self.route[self.cursor] === current {
                from = self.cursor
            } else {
                from = self.route.firstIndex { $0 === current } ?? (forward ? -1 : count)
            }
            let index = (from + (forward ? 1 : -1) + count) % count
            self.cursor = index
            return UIAccessibilityCustomRotorItemResult(targetElement: self.route[index], targetRange: nil)
        }
    }

    func refresh(_ scene: RideScene, selected: Species?) {
        guard let canvas = scene.view else { return }
        guard UIAccessibility.isVoiceOverRunning else {
            if !elements.isEmpty {
                canvas.accessibilityElements = nil
                canvas.accessibilityCustomRotors = nil
                elements.removeAll()
                signs.removeAll()
                route.removeAll()
            }
            return
        }
        assemble(scene, in: canvas, selected: selected)
    }

    private func assemble(_ scene: RideScene, in canvas: SKView, selected: Species?) {
        let bus = scene.bus
        if stage != bus.stage.id || elements.count != bus.graph.count {
            stage = bus.stage.id
            cursor = 0
            canvas.isAccessibilityElement = false
            elements = bus.graph.ids.map { seat in
                let item = SpokenSeat(accessibilityContainer: canvas)
                item.choose = { [weak scene] in
                    guard let scene, scene.view?.isPaused == false, !scene.entryHeld else { return false }
                    return scene.chooseSpoken(seat)
                }
                return item
            }
            signs = bus.graph.ids.map { _ in UIAccessibilityElement(accessibilityContainer: canvas) }
            included.removeAll()
            canvas.accessibilityCustomRotors = [rotor()]
        }
        let controls = canvas.subviews.filter { !$0.isHidden && $0.alpha > 0 }
        let note = controls.compactMap { $0 as? RideNote }.first
        let spokenNote = note?.accessibilityElements?.first as? UIAccessibilityElement
        let ticket = controls.first { $0.accessibilityIdentifier == "ride.completion" }
        let markers = controls.filter { $0.accessibilityIdentifier?.hasPrefix("rider.marker.") == true }
        var order: [NSObject] = []
        var empty: [NSObject] = []
        route.removeAll(keepingCapacity: true)
        let interactive = !canvas.isPaused && !scene.entryHeld && !scene.awaitingAdvance && !bus.ended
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
            let detail = rider.map { self.detail(bus, $0) } ?? "empty"
            let quiet =
                (selected ?? rider).map { who in
                    bus.rules(who).contains { $0.preference == .quiet }
                } ?? false
            let neighbours = Self.neighbourhood(id, in: bus, quiet: quiet)
            item.accessibilityLabel = bus.ended ? "Stop complete" : label + ". " + detail + " " + neighbours
            item.accessibilityTraits = .button
            let legal = selected.map { $0 != rider } ?? (rider != nil)
            item.offerMove(interactive && legal)
            if bus.ended {
                item.accessibilityHint =
                    scene.awaitingAdvance
                    ? "The journey continues automatically." : "Double tap to ride again."
            } else if let selected {
                if rider == selected {
                    item.accessibilityTraits.insert(.selected)
                    item.accessibilityHint = "Double tap to deselect."
                } else {
                    item.accessibilityHint =
                        "Double tap or use Move to seat to move " + selected.riderName + " here."
                }
            } else {
                item.accessibilityHint =
                    rider == nil ? nil : "Choose Move to seat, then choose a destination."
            }
            if scene.guide.visible && scene.guide.target == id {
                item.accessibilityHint = GuidedRide.seatHint + " " + (item.accessibilityHint ?? "")
            }
            guard let rider else {
                empty.append(item)
                continue
            }
            order.append(item)
            route.append(item)
            if let frame = scene.cabin.signs.positions[rider] {
                let sign = signs[id.raw]
                sign.accessibilityFrameInContainerSpace = frame
                sign.accessibilityTraits = .staticText
                sign.accessibilityLabel = RuleReadout(bus, selected: rider).spokenSign
                order.append(sign)
                route.append(sign)
            }
            if let spokenNote { route.append(spokenNote) }
            if let ticket { route.append(ticket) }
        }
        order.append(contentsOf: empty)
        order.append(contentsOf: markers)
        if let note { order.append(note) }
        if let ticket { order.append(ticket) }
        order.append(contentsOf: controls.filter { $0 is RideTicket || $0 is ArrivalTicket })
        let ids = order.map { ObjectIdentifier($0) }
        if ids != included || canvas.accessibilityElements == nil {
            included = ids
            canvas.accessibilityElements = order.map { $0 as Any }
        }
    }

    #if DEBUG
        /// Invoke the installed selectors on the real virtual seat elements.
        /// This does not simulate iOS speech or gesture recognition.
        static func qaSwap(_ scene: RideScene, from rider: Species, to target: SeatID) -> Bool {
            guard scene.isolated, let canvas = scene.view,
                let source = scene.bus.seating.seat(of: rider), scene.bus.graph.contains(target)
            else { return false }
            let original = canvas.accessibilityElements
            let rotors = canvas.accessibilityCustomRotors
            let container = canvas.isAccessibilityElement
            defer {
                canvas.accessibilityElements = original
                canvas.accessibilityCustomRotors = rotors
                canvas.isAccessibilityElement = container
            }
            let access = SeatAccess()
            func invoke(_ seat: SeatID, selected: Species?) -> Bool {
                access.assemble(scene, in: canvas, selected: selected)
                let control = access.elements[seat.raw]
                if scene.bus.stage.isTutorial && scene.preferences.hints && BuildOptions.lessons {
                    guard let shown = scene.guide.firstVisibleTick, shown <= Ride.hz,
                        scene.cabin.firstGuide.isShowing, let goal = scene.guide.target,
                        access.elements[goal.raw].accessibilityHint?.hasPrefix(GuidedRide.seatHint) == true
                    else { return false }
                }
                guard !access.route.isEmpty, canvas.accessibilityCustomRotors?.count == 1,
                    access.route.allSatisfy({ !($0.accessibilityLabel ?? "").isEmpty }),
                    let action = control.accessibilityCustomActions?.first, action.name == "Move to seat…"
                else { return false }
                return control.moveToSeat(action)
            }
            return invoke(source, selected: nil) && invoke(target, selected: rider)
        }
    #endif
}
