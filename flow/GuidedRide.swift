#if SWIFT_PACKAGE
    import SeatCore
#endif

/// Stop 1 presentation observes snapshots only. It never substitutes a destination,
/// changes the command queue, or advances a tick.
struct GuidedRide {
    enum Step: Equatable { case off, entry, guide, dragging, retry, landed }
    private(set) var step = Step.off
    private(set) var source: SeatID?
    private(set) var target: SeatID?
    private(set) var mum: SeatID?
    private(set) var hovering = false
    private(set) var firstVisibleTick: Int?
    private var commits: Int?
    private var resumeTick = 0
    private var lastTick = 0

    static let praise = "Everyone has a neighbour. Lovely!"
    static let seatHint = "Seat beside Mum."

    static func solved(_ room: State) -> Bool {
        room.stage.isTutorial && room.metrics.committed > 0
            && room.swaps.isEmpty && room.happy && room.satisfied(.near(.parentDuck), for: .duckling)
    }

    var visible: Bool { step == .guide || step == .dragging }

    var announcement: String? {
        switch step {
        case .guide: return "Drag Duckling to the seat beside Mum."
        case .dragging: return "Drop Duckling beside Mum."
        case .landed: return Self.praise
        default: return nil
        }
    }

    mutating func observe(
        _ room: State, enabled: Bool = true, entering: Bool = false, lifted: Species? = nil,
        over: SeatID? = nil, waiting: Bool = false, relaxed: Bool = false
    ) {
        guard enabled, room.stage.isTutorial else {
            self = GuidedRide()
            return
        }
        let count = room.metrics.committed
        if room.tick < lastTick || count < (commits ?? 0) { self = GuidedRide() }
        defer {
            commits = count
            lastTick = room.tick
        }
        hovering = false
        target = nil
        if entering { step = .entry; return }
        if Self.solved(room) { step = .landed; return }
        if step == .dragging && lifted == nil || count > (commits ?? count) || waiting {
            let pause = Ride.hz * 3 / 2
            resumeTick = room.tick + (relaxed ? pause * 7 / 10 : pause)
        }
        guard room.swaps.isEmpty, !waiting, lifted == .duckling || room.tick >= resumeTick else {
            step = .retry
            return
        }
        // A legal, unhelpful move can relocate Mum. Follow the actual bench
        // instead of assuming the Owl is still in the original destination.
        guard let parent = room.seating.seat(of: .parentDuck),
            let from = room.seating.seat(of: .duckling),
            let beside = Adjacency.neighbours(of: parent, in: room.graph).first?.seat,
            beside != from
        else {
            // Already together, but a different rider still needs help.
            step = .off
            return
        }
        source = from
        target = beside
        mum = parent
        step = lifted == .duckling ? .dragging : .guide
        hovering = step == .dragging && over == beside
        if firstVisibleTick == nil { firstVisibleTick = room.tick }
    }
}
