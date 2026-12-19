#if SWIFT_PACKAGE
    import SeatCore
#endif

/// Presentation only. The board and the note refer to the same current
/// segment, including when a wall or tunnel moves the open side opposite.
enum ViewWindows {
    static let dogNote = "Tall · blocks the view behind"

    private static func windowWish(_ rule: Rule) -> Bool {
        switch rule.preference {
        case .openView, .scenery: return true
        case .near, .avoid, .alone, .freshAir, .bakery, .quiet, .company, .window, .sightline,
            .clearSightline, .likesNoise, .sheltered, .faceTravel, .nearGroup:
            return false
        }
    }

    static func hasView(in stage: StageDefinition) -> Bool {
        stage.cast.contains { stage.profiles[$0.rawValue].contains(where: windowWish) }
    }

    static func preference(in room: State, for rider: Species) -> Preference? {
        room.rules(rider).first(where: windowWish)?.preference
    }

    /// These two wishes depend only on a seat's side and the exterior.
    /// INV-208 compares every answer directly to State.satisfied after
    /// projecting the rider to each seat, without running forecasts in draw.
    static func qualifies(_ id: SeatID, for wish: Preference, in room: State) -> Bool {
        let side = room.graph[id].side
        let view = room.exterior
        switch wish {
        case .openView:
            guard room.exteriorSystemic else { return true }
            if view.scenery == .tunnel || view.scenery == .wall {
                return side != .none && !view.visible(from: side)
            }
            return view.visible(from: side)
        case .scenery(let scene):
            return !room.exteriorSystemic || (scene == view.scenery && view.visible(from: side))
        case .near, .avoid, .alone, .freshAir, .bakery, .quiet, .company, .window, .sightline,
            .clearSightline, .likesNoise, .sheltered, .faceTravel, .nearGroup:
            return false
        }
    }

    static func caption(_ view: Segment) -> String {
        let blocked = view.scenery == .wall || view.scenery == .tunnel
        let subject: String
        switch view.scenery {
        case .landmark: subject = "Landmark"
        case .nature: subject = view.cue == .glare ? "Sunlight" : "Hills"
        case .water: subject = "Water"
        case .street: subject = "Street"
        case .stage: subject = "Stage"
        case .screen: subject = "Screen"
        case .tunnel, .wall: subject = "Open windows"
        }
        switch view.side {
        case .left: return subject + (blocked ? " on the bottom side" : " on the top side")
        case .right: return subject + (blocked ? " on the top side" : " on the bottom side")
        case .front, .both: return blocked ? "Both sides blocked" : subject + " on both sides"
        case .none: return blocked ? "Use the open windows" : "View not visible"
        }
    }

    /// Front links alone do not imply a rule. A bus also has linked rows.
    static func dogBlocksViews(in stage: StageDefinition) -> Bool {
        guard stage.venue == .theater || stage.venue == .concert || stage.venue == .wedding,
            stage.cast.contains(.dog), stage.graph.seats.contains(where: { $0.front != nil })
        else { return false }
        return stage.cast.contains { rider in
            stage.profiles[rider.rawValue].contains {
                $0.preference == .sightline || $0.preference == .clearSightline
            }
        }
    }

    static func behindDog(_ id: SeatID, in room: State) -> Bool {
        guard dogBlocksViews(in: room.stage), let front = room.graph[id].front else { return false }
        return room.seating.occupant(SeatID(front)) == .dog
    }
}
