#if SWIFT_PACKAGE
    import SeatCore
#endif

/// Each seven-day theme adds one wish to the day's ordinary deal. Dates
/// already published before Friday 18 December 2026 keep their exact boards.
public enum WeeklyTheme: String, CaseIterable {
    case quietCommute = "quiet"
    case windowRush = "window"
    case chainWeaver = "company"

    public static let firstDate = 351

    public static func theme(date: Int) -> Self? {
        guard date >= firstDate else { return nil }
        return allCases[((date - firstDate) / 7) % allCases.count]
    }

    public var name: String {
        switch self {
        case .quietCommute: return "Quiet Commute"
        case .windowRush: return "Window Rush"
        case .chainWeaver: return "Chain Weaver"
        }
    }

    public var preference: Preference {
        switch self {
        case .quietCommute: return .quiet
        case .windowRush: return .window
        case .chainWeaver: return .company
        }
    }

    /// Forecast all four exchange arrangements, including both intermediate
    /// positions. Pick in cast order, using the same evaluator as play.
    func guest(in stage: StageDefinition, swaps: [(Int, Int)], date: Int) throws -> Species {
        var layouts = [State(stage: stage)]
        for pair in swaps {
            guard let rider = Species(rawValue: pair.0), let partner = Species(rawValue: pair.1) else {
                throw Validation.input
            }
            let exchanged = try layouts.map { room -> State in
                guard let seat = room.seating.seat(of: partner),
                    let next = room.projected(rider, to: seat)
                else { throw Validation.input }
                return next
            }
            layouts += exchanged
        }
        let candidates = stage.cast.filter { rider in
            let rules = stage.profiles[rider.rawValue]
            guard rules.count < 3, !rules.contains(where: { $0.preference == preference }),
                self != .quietCommute || rider != .parrot
            else { return false }
            return layouts.allSatisfy { $0.satisfied(preference, for: rider) }
        }
        guard !candidates.isEmpty else { throw Validation.input }
        return candidates[date % candidates.count]
    }
}

/// Daily opening boards. Each card stores cast-ordered seats, required wishes,
/// and the two exchanges between opposite arrangements. These families rotate
/// across all six venues. Each date is replay-validated on generation.
extension DailyDeal {
    static let cards: [DailyDeal] = [
        DailyDeal(
            .views, .bus, [4, 2, 10, 8, 9, 5, 11, 3],
            "company company company company company company openView openView",
            [(6, 0), (7, 3)]),
        DailyDeal(
            .space, .cafe, [1, 0, 3, 8, 6, 4, 9, 2],
            "company company company openView company company openView,avoid(cat) company",
            [(6, 2), (3, 1)]),
        DailyDeal(
            .quiet, .ferry, [6, 9, 5, 3, 0, 4, 8, 1],
            "company company openView company company company openView,quiet company",
            [(2, 5), (6, 7)]),
        DailyDeal(
            .partners, .wedding, [2, 7, 6, 1, 9, 5, 4, 0],
            "company company company company company openView,parent openView,child company",
            [(5, 7), (6, 3)]),
        DailyDeal(
            .views, .cafe, [11, 0, 2, 6, 4, 8, 10, 9],
            "openView company company company company company openView company",
            [(6, 2), (0, 1)]),
        DailyDeal(
            .space, .theater, [8, 3, 6, 4, 5, 1, 2, 9],
            "openView,avoid(duckling) company company company company company company openView",
            [(0, 1), (7, 6)]),
        DailyDeal(
            .quiet, .ferry, [6, 9, 8, 0, 5, 2, 1, 3],
            "company company openView company openView,quiet company company company",
            [(2, 3), (4, 7)]),
        DailyDeal(
            .partners, .ferry, [4, 11, 3, 10, 9, 7, 8, 6],
            "company company company company company openView,parent openView,child company",
            [(5, 2), (6, 0)]),
        DailyDeal(
            .views, .theater, [5, 2, 10, 1, 4, 8, 3, 9],
            "company company company company company openView company openView",
            [(7, 6), (5, 1)]),
        DailyDeal(
            .space, .wedding, [0, 1, 4, 2, 8, 6, 9, 3],
            "company company openView,avoid(bunny) company company company openView company",
            [(2, 0), (6, 1)]),
        DailyDeal(
            .quiet, .ferry, [7, 0, 8, 3, 6, 4, 1, 5],
            "company company openView company company company company openView,quiet",
            [(2, 3), (7, 1)]),
        DailyDeal(
            .partners, .concert, [4, 1, 6, 7, 0, 9, 8, 5],
            "company company company company company openView,parent openView,child company",
            [(5, 4), (6, 1)]),
        DailyDeal(
            .views, .wedding, [7, 8, 6, 9, 5, 1, 0, 3],
            "company openView company openView company company company company",
            [(1, 5), (3, 6)]),
        DailyDeal(
            .space, .ferry, [5, 6, 8, 11, 10, 3, 4, 7],
            "company openView,avoid(parrot) company company company company company openView",
            [(1, 5), (7, 6)]),
        DailyDeal(
            .quiet, .concert, [1, 0, 8, 3, 10, 2, 11, 9],
            "company company openView company company company openView,quiet company",
            [(2, 0), (6, 5)]),
        DailyDeal(
            .partners, .cafe, [1, 0, 7, 2, 4, 9, 8, 6],
            "company company company company company openView,parent openView,child company",
            [(5, 1), (6, 0)]),
        DailyDeal(
            .views, .ferry, [9, 0, 3, 4, 1, 5, 6, 8],
            "openView company company company company company company openView",
            [(7, 2), (0, 4)]),
        DailyDeal(
            .space, .concert, [7, 1, 10, 0, 8, 6, 11, 9],
            "company company openView company company company company openView,avoid(parentDuck)",
            [(7, 1), (2, 3)]),
        DailyDeal(
            .quiet, .bus, [5, 3, 7, 4, 2, 9, 8, 6],
            "company openView,quiet openView company company company company company",
            [(2, 3), (1, 6)]),
        DailyDeal(
            .partners, .cafe, [3, 0, 6, 2, 4, 10, 11, 1],
            "company company company company company openView,parent openView,child company",
            [(5, 1), (6, 7)]),
        DailyDeal(
            .views, .concert, [0, 8, 4, 1, 11, 9, 10, 5],
            "company company company company openView openView company company",
            [(5, 0), (4, 3)]),
        DailyDeal(
            .space, .bus, [10, 4, 5, 9, 11, 3, 8, 2],
            "company company company company openView openView,avoid(cat) company company",
            [(5, 6), (4, 1)]),
        DailyDeal(
            .quiet, .cafe, [9, 0, 11, 10, 1, 2, 8, 6],
            "company company openView company company company openView,quiet company",
            [(2, 5), (6, 4)]),
        DailyDeal(
            .partners, .theater, [4, 1, 2, 6, 3, 9, 10, 5],
            "company company company company company openView,parent openView,child company",
            [(5, 2), (6, 4)]),
        DailyDeal(
            .views, .bus, [1, 2, 7, 4, 5, 3, 0, 6],
            "company company openView company company openView company company",
            [(2, 3), (5, 6)]),
        DailyDeal(
            .space, .cafe, [1, 3, 9, 7, 8, 10, 11, 0],
            "company company company company openView openView,avoid(parrot) company company",
            [(5, 0), (4, 7)]),
        DailyDeal(
            .quiet, .ferry, [4, 1, 9, 8, 6, 3, 0, 7],
            "company company openView company openView,quiet company company company",
            [(2, 0), (4, 6)]),
        DailyDeal(
            .partners, .ferry, [11, 2, 10, 4, 3, 8, 9, 1],
            "company company company company company openView,parent openView,child company",
            [(5, 7), (6, 1)]),
        DailyDeal(
            .views, .cafe, [0, 5, 1, 8, 2, 7, 9, 3],
            "company company company openView company company openView company",
            [(3, 7), (6, 2)]),
        DailyDeal(
            .space, .theater, [3, 10, 7, 2, 9, 6, 11, 8],
            "company openView company company company company openView,avoid(bunny) company",
            [(6, 3), (1, 0)]),
        DailyDeal(
            .quiet, .ferry, [1, 8, 5, 2, 9, 0, 6, 3],
            "company company openView company openView,quiet company company company",
            [(2, 7), (4, 5)]),
        DailyDeal(
            .partners, .ferry, [11, 0, 9, 10, 1, 8, 7, 2],
            "company company company company company openView,parent openView,child company",
            [(5, 7), (6, 4)]),
        DailyDeal(
            .views, .theater, [4, 2, 1, 5, 10, 0, 6, 11],
            "company company company company openView company company openView",
            [(7, 1), (4, 5)]),
        DailyDeal(
            .space, .ferry, [6, 2, 7, 3, 5, 11, 10, 4],
            "openView company openView,avoid(bunny) company company company company company",
            [(2, 3), (0, 7)]),
        DailyDeal(
            .quiet, .ferry, [6, 0, 5, 7, 1, 8, 4, 3],
            "company company openView company company openView,quiet company company",
            [(2, 7), (5, 1)]),
        DailyDeal(
            .partners, .concert, [4, 2, 3, 7, 6, 10, 11, 5],
            "company company company company company openView,parent openView,child company",
            [(5, 1), (6, 2)]),
        DailyDeal(
            .views, .ferry, [8, 5, 9, 10, 1, 2, 11, 6],
            "company openView company company company company company openView",
            [(1, 5), (7, 4)]),
        DailyDeal(
            .space, .ferry, [8, 4, 6, 3, 7, 5, 1, 0],
            "company company openView,avoid(dog) company openView company company company",
            [(2, 3), (4, 6)]),
        DailyDeal(
            .quiet, .concert, [0, 10, 8, 3, 2, 1, 11, 9],
            "company company openView company company company openView,quiet company",
            [(2, 3), (6, 0)]),
        DailyDeal(
            .partners, .cafe, [2, 3, 7, 4, 1, 8, 9, 5],
            "company company company company company openView,parent openView,child company",
            [(5, 1), (6, 0)]),
        DailyDeal(
            .views, .ferry, [7, 3, 4, 8, 10, 6, 11, 5],
            "openView company company openView company company company company",
            [(3, 2), (0, 1)]),
        DailyDeal(
            .space, .concert, [5, 8, 4, 3, 2, 11, 10, 9],
            "company company company company company company openView,avoid(owl) openView",
            [(6, 4), (7, 3)]),
        DailyDeal(
            .quiet, .bus, [1, 6, 7, 4, 0, 10, 5, 11],
            "company company openView company company company company openView,quiet",
            [(2, 3), (7, 4)]),
        DailyDeal(
            .partners, .cafe, [5, 7, 6, 0, 1, 11, 10, 3],
            "company company company company company openView,parent openView,child company",
            [(5, 3), (6, 4)]),
        DailyDeal(
            .views, .concert, [10, 1, 0, 6, 11, 4, 5, 7],
            "openView company company company openView company company company",
            [(4, 2), (0, 1)]),
        DailyDeal(
            .space, .bus, [5, 0, 6, 2, 4, 1, 7, 3],
            "company company company company company company openView openView,avoid(cat)",
            [(7, 1), (6, 4)]),
        DailyDeal(
            .quiet, .cafe, [3, 2, 8, 11, 0, 10, 9, 1],
            "company company openView company company openView,quiet company company",
            [(2, 1), (5, 4)]),
        DailyDeal(
            .partners, .theater, [0, 5, 4, 2, 1, 11, 10, 3],
            "company company company company company openView,parent openView,child company",
            [(5, 4), (6, 3)]),
        DailyDeal(
            .views, .bus, [7, 8, 9, 6, 0, 2, 3, 1],
            "openView company company company company company openView company",
            [(0, 1), (6, 4)]),
        DailyDeal(
            .space, .cafe, [6, 7, 8, 1, 4, 0, 9, 3],
            "company company openView company company company openView,avoid(skunk) company",
            [(6, 7), (2, 5)]),
        DailyDeal(
            .quiet, .ferry, [3, 5, 6, 1, 2, 0, 9, 8],
            "company company openView company company company openView,quiet company",
            [(2, 0), (6, 5)]),
        DailyDeal(
            .partners, .ferry, [7, 11, 1, 10, 3, 6, 5, 2],
            "company company company company company openView,parent openView,child company",
            [(5, 2), (6, 7)]),
        DailyDeal(
            .views, .cafe, [0, 2, 4, 9, 11, 8, 6, 10],
            "company company company company company openView company openView",
            [(7, 0), (5, 1)]),
        DailyDeal(
            .space, .theater, [8, 4, 3, 2, 5, 0, 9, 1],
            "openView,avoid(parrot) company company company company company openView company",
            [(0, 5), (6, 3)]),
        DailyDeal(
            .quiet, .ferry, [4, 9, 8, 6, 5, 0, 1, 3],
            "company company openView company openView,quiet company company company",
            [(2, 6), (4, 0)]),
        DailyDeal(
            .partners, .ferry, [0, 6, 10, 9, 11, 7, 8, 1],
            "company company company company company openView,parent openView,child company",
            [(5, 0), (6, 7)]),
        DailyDeal(
            .views, .theater, [0, 10, 5, 7, 1, 11, 4, 6],
            "company openView company company company openView company company",
            [(5, 0), (1, 4)]),
        DailyDeal(
            .space, .ferry, [8, 1, 11, 9, 10, 7, 0, 6],
            "openView company company company company openView,avoid(skunk) company company",
            [(5, 6), (0, 1)]),
        DailyDeal(
            .quiet, .ferry, [3, 9, 6, 0, 1, 8, 4, 5],
            "company openView,quiet openView company company company company company",
            [(2, 0), (1, 3)]),
        DailyDeal(
            .partners, .concert, [3, 7, 2, 5, 4, 9, 8, 6],
            "company company company company company openView,parent openView,child company",
            [(5, 0), (6, 2)]),
        DailyDeal(
            .views, .ferry, [1, 3, 7, 0, 6, 10, 2, 11],
            "company company openView company openView company company company",
            [(4, 0), (2, 6)]),
        DailyDeal(
            .space, .ferry, [4, 3, 0, 11, 7, 8, 1, 10],
            "company company company company openView openView,avoid(parrot) company company",
            [(5, 0), (4, 6)]),
        DailyDeal(
            .quiet, .concert, [1, 2, 9, 8, 10, 11, 0, 3],
            "company company openView company openView,quiet company company company",
            [(2, 7), (4, 0)]),
        DailyDeal(
            .partners, .cafe, [3, 9, 8, 5, 2, 11, 10, 4],
            "company company company company company openView,parent openView,child company",
            [(5, 0), (6, 4)]),
        DailyDeal(
            .views, .ferry, [2, 10, 6, 5, 11, 1, 3, 0],
            "company company openView openView company company company company",
            [(2, 5), (3, 0)]),
        DailyDeal(
            .space, .concert, [9, 3, 8, 1, 0, 10, 11, 2],
            "company company openView company company openView,avoid(dog) company company",
            [(5, 4), (2, 1)]),
        DailyDeal(
            .quiet, .bus, [7, 5, 3, 0, 6, 2, 4, 1],
            "openView,quiet company openView company company company company company",
            [(2, 6), (0, 3)]),
        DailyDeal(
            .partners, .cafe, [4, 0, 7, 5, 3, 11, 10, 2],
            "company company company company company openView,parent openView,child company",
            [(5, 4), (6, 7)]),
        DailyDeal(
            .views, .concert, [4, 10, 2, 11, 9, 8, 5, 3],
            "company company company openView company openView company company",
            [(5, 2), (3, 7)]),
        DailyDeal(
            .space, .bus, [10, 5, 0, 11, 3, 2, 1, 4],
            "company company company openView openView,avoid(parentDuck) company company company",
            [(4, 7), (3, 2)]),
        DailyDeal(
            .quiet, .cafe, [0, 7, 10, 3, 8, 11, 9, 1],
            "company company openView company company company openView,quiet company",
            [(2, 3), (6, 0)]),
        DailyDeal(
            .partners, .theater, [5, 4, 10, 1, 6, 8, 9, 0],
            "company company company company company openView,parent openView,child company",
            [(5, 3), (6, 7)]),
    ]
}
