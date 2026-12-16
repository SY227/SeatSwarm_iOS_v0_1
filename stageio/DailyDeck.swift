/// Twelve guarded, two-swap opening patterns per venue. Each row stores
/// the seat and primary request in cast order followed by the two exchanges.
/// The day selects additional separation requests and the changing views.
extension DailyDeal {
    static let cards: [DailyDeal] = [
        DailyDeal(
            .bus, [6, 0, 11, 7, 5, 3, 2, 8],
            "company quiet openView openView freshAir parent child window",
            [(3, 7), (2, 1)]),
        DailyDeal(
            .cafe, [3, 11, 10, 8, 1, 0, 4, 7],
            "window openView openView quiet company parent child sheltered",
            [(2, 0), (1, 4)]),
        DailyDeal(
            .theater, [3, 9, 1, 8, 11, 7, 6, 10],
            "window openView freshAir clearSightline openView parent child company",
            [(1, 0), (4, 2)]),
        DailyDeal(
            .wedding, [0, 1, 7, 9, 8, 5, 4, 6],
            "freshAir window company openView openView parent child likesNoise",
            [(3, 0), (4, 1)]),
        DailyDeal(
            .ferry, [9, 7, 3, 5, 4, 11, 10, 2],
            "openView openView company alone window parent child freshAir",
            [(1, 4), (0, 7)]),
        DailyDeal(
            .concert, [0, 11, 10, 8, 5, 2, 3, 1],
            "clearSightline openView openView quiet freshAir parent child company",
            [(2, 7), (1, 0)]),
        DailyDeal(
            .bus, [4, 5, 1, 0, 11, 7, 6, 3],
            "quiet freshAir company window openView parent child openView",
            [(7, 3), (4, 0)]),
        DailyDeal(
            .cafe, [11, 3, 8, 9, 7, 5, 4, 0],
            "openView quiet openView company sheltered parent child window",
            [(2, 1), (0, 7)]),
        DailyDeal(
            .theater, [11, 8, 3, 9, 2, 5, 6, 7],
            "alone openView window openView clearSightline parent child quiet",
            [(3, 4), (1, 2)]),
        DailyDeal(
            .wedding, [8, 7, 6, 5, 0, 3, 2, 1],
            "openView likesNoise company openView window parent child quiet",
            [(0, 4), (3, 7)]),
        DailyDeal(
            .ferry, [9, 0, 6, 11, 4, 8, 7, 3],
            "openView freshAir openView quiet company parent child window",
            [(2, 7), (0, 1)]),
        DailyDeal(
            .concert, [3, 1, 8, 2, 9, 5, 4, 11],
            "company window openView quiet openView parent child alone",
            [(2, 3), (4, 1)]),
        DailyDeal(
            .bus, [3, 4, 5, 11, 2, 0, 1, 8],
            "openView window company openView freshAir parent child quiet",
            [(3, 1), (0, 7)]),
        DailyDeal(
            .cafe, [1, 2, 0, 9, 3, 4, 5, 11],
            "window sheltered company openView quiet parent child openView",
            [(3, 4), (7, 0)]),
        DailyDeal(
            .theater, [8, 11, 0, 1, 10, 2, 3, 9],
            "freshAir company clearSightline window openView parent child openView",
            [(4, 3), (7, 2)]),
        DailyDeal(
            .wedding, [5, 1, 8, 7, 9, 2, 4, 0],
            "openView quiet company likesNoise openView parent child window",
            [(0, 1), (4, 7)]),
        DailyDeal(
            .ferry, [9, 4, 0, 3, 8, 10, 11, 2],
            "openView quiet window freshAir openView parent child company",
            [(0, 7), (4, 2)]),
        DailyDeal(
            .concert, [1, 9, 8, 0, 10, 4, 5, 3],
            "window freshAir openView company openView parent child alone",
            [(4, 7), (2, 0)]),
        DailyDeal(
            .bus, [3, 4, 11, 2, 10, 6, 7, 8],
            "openView window openView freshAir company parent child quiet",
            [(0, 1), (2, 7)]),
        DailyDeal(
            .cafe, [7, 3, 10, 8, 9, 0, 1, 2],
            "company freshAir window openView openView parent child quiet",
            [(4, 7), (3, 1)]),
        DailyDeal(
            .theater, [7, 0, 1, 11, 8, 9, 10, 3],
            "alone company clearSightline openView openView parent child likesNoise",
            [(4, 2), (3, 1)]),
        DailyDeal(
            .wedding, [5, 1, 4, 9, 7, 6, 8, 0],
            "openView quiet openView company nearGroup parent child freshAir",
            [(0, 7), (2, 1)]),
        DailyDeal(
            .ferry, [3, 1, 5, 0, 4, 11, 10, 7],
            "freshAir window openView quiet company parent child openView",
            [(2, 0), (7, 1)]),
        DailyDeal(
            .concert, [11, 2, 7, 3, 9, 5, 4, 10],
            "openView company freshAir window alone parent child openView",
            [(0, 1), (7, 3)]),
        DailyDeal(
            .bus, [6, 8, 7, 3, 11, 5, 4, 0],
            "freshAir alone openView openView quiet parent child window",
            [(3, 1), (2, 7)]),
        DailyDeal(
            .cafe, [10, 3, 8, 9, 1, 6, 2, 5],
            "openView window openView freshAir company parent child bakery",
            [(2, 4), (0, 1)]),
        DailyDeal(
            .theater, [1, 8, 0, 9, 3, 6, 7, 11],
            "company clearSightline window openView freshAir parent child openView",
            [(7, 2), (3, 4)]),
        DailyDeal(
            .wedding, [1, 2, 0, 8, 9, 5, 3, 7],
            "freshAir quiet company openView openView parent child likesNoise",
            [(4, 2), (3, 0)]),
        DailyDeal(
            .ferry, [8, 3, 9, 11, 2, 6, 7, 4],
            "openView freshAir openView alone window parent child company",
            [(2, 1), (0, 7)]),
        DailyDeal(
            .concert, [3, 10, 0, 2, 8, 5, 4, 7],
            "clearSightline openView freshAir window openView parent child alone",
            [(1, 2), (4, 3)]),
        DailyDeal(
            .bus, [7, 0, 8, 3, 6, 11, 10, 4],
            "openView quiet window openView company parent child alone",
            [(3, 1), (0, 2)]),
        DailyDeal(
            .cafe, [10, 2, 11, 8, 5, 0, 4, 1],
            "openView quiet company openView sheltered parent child window",
            [(0, 7), (3, 1)]),
        DailyDeal(
            .theater, [1, 11, 8, 3, 2, 5, 6, 10],
            "quiet openView openView clearSightline company parent child window",
            [(1, 4), (2, 0)]),
        DailyDeal(
            .wedding, [1, 7, 6, 8, 9, 4, 3, 0],
            "freshAir likesNoise company openView openView parent child window",
            [(3, 0), (4, 7)]),
        DailyDeal(
            .ferry, [2, 0, 11, 1, 6, 7, 8, 5],
            "quiet company freshAir window openView parent child openView",
            [(4, 0), (7, 1)]),
        DailyDeal(
            .concert, [0, 2, 1, 10, 7, 9, 8, 11],
            "window clearSightline company openView likesNoise parent child openView",
            [(7, 1), (3, 0)]),
        DailyDeal(
            .bus, [4, 9, 3, 11, 8, 1, 0, 7],
            "window freshAir openView alone quiet parent child openView",
            [(2, 4), (7, 0)]),
        DailyDeal(
            .cafe, [2, 1, 4, 10, 11, 7, 6, 9],
            "company window sheltered quiet openView parent child openView",
            [(7, 1), (4, 0)]),
        DailyDeal(
            .theater, [2, 3, 4, 10, 8, 5, 6, 1],
            "quiet company nearGroup openView openView parent child window",
            [(4, 0), (3, 7)]),
        DailyDeal(
            .wedding, [8, 4, 5, 9, 0, 7, 6, 1],
            "window company openView openView freshAir parent child quiet",
            [(2, 7), (3, 4)]),
        DailyDeal(
            .ferry, [3, 7, 8, 9, 0, 5, 6, 2],
            "window nearGroup openView openView freshAir parent child quiet",
            [(3, 4), (2, 7)]),
        DailyDeal(
            .concert, [0, 2, 6, 11, 7, 5, 4, 9],
            "window alone company openView likesNoise parent child openView",
            [(3, 0), (7, 1)]),
        DailyDeal(
            .bus, [10, 11, 0, 6, 4, 8, 9, 7],
            "freshAir openView window company quiet parent child openView",
            [(7, 2), (1, 4)]),
        DailyDeal(
            .cafe, [3, 11, 5, 8, 1, 6, 2, 9],
            "company openView bakery openView window parent child quiet",
            [(1, 4), (3, 0)]),
        DailyDeal(
            .theater, [3, 8, 0, 10, 6, 2, 1, 11],
            "freshAir openView window clearSightline alone parent child openView",
            [(1, 0), (7, 2)]),
        DailyDeal(
            .wedding, [5, 0, 9, 8, 6, 3, 4, 1],
            "openView company window openView likesNoise parent child quiet",
            [(3, 1), (0, 7)]),
        DailyDeal(
            .ferry, [6, 5, 0, 10, 1, 7, 8, 9],
            "window openView company alone freshAir parent child openView",
            [(7, 4), (1, 2)]),
        DailyDeal(
            .concert, [9, 8, 11, 6, 2, 0, 1, 3],
            "openView quiet openView clearSightline company parent child freshAir",
            [(0, 4), (2, 7)]),
        DailyDeal(
            .bus, [5, 0, 4, 8, 11, 7, 6, 3],
            "freshAir alone window quiet openView parent child openView",
            [(7, 1), (4, 3)]),
        DailyDeal(
            .cafe, [7, 4, 0, 11, 9, 6, 2, 3],
            "nearGroup sheltered window openView openView parent child freshAir",
            [(3, 2), (4, 7)]),
        DailyDeal(
            .theater, [7, 0, 1, 10, 11, 4, 5, 9],
            "freshAir window clearSightline openView openView parent child company",
            [(4, 1), (3, 2)]),
        DailyDeal(
            .wedding, [1, 8, 0, 3, 4, 7, 9, 5],
            "company quiet window freshAir openView parent child openView",
            [(7, 2), (4, 0)]),
        DailyDeal(
            .ferry, [4, 3, 0, 7, 10, 2, 1, 9],
            "quiet window company openView sheltered parent child openView",
            [(3, 0), (7, 1)]),
        DailyDeal(
            .concert, [2, 0, 3, 10, 11, 6, 7, 8],
            "clearSightline freshAir likesNoise openView quiet parent child openView",
            [(3, 1), (7, 0)]),
        DailyDeal(
            .bus, [3, 8, 6, 1, 7, 5, 4, 0],
            "openView quiet freshAir company openView parent child window",
            [(0, 1), (4, 7)]),
        DailyDeal(
            .cafe, [11, 8, 0, 5, 1, 3, 7, 2],
            "openView openView company bakery window parent child quiet",
            [(0, 7), (1, 4)]),
        DailyDeal(
            .theater, [0, 6, 11, 10, 1, 4, 5, 8],
            "window nearGroup openView freshAir quiet parent child openView",
            [(7, 0), (2, 4)]),
        DailyDeal(
            .wedding, [9, 4, 7, 0, 1, 6, 8, 5],
            "likesNoise openView company quiet window parent child openView",
            [(1, 4), (7, 3)]),
        DailyDeal(
            .ferry, [3, 0, 11, 6, 5, 2, 1, 4],
            "company freshAir alone openView openView parent child window",
            [(3, 1), (4, 0)]),
        DailyDeal(
            .concert, [1, 8, 11, 0, 9, 6, 7, 2],
            "clearSightline openView openView company window parent child freshAir",
            [(2, 7), (1, 0)]),
        DailyDeal(
            .bus, [10, 7, 0, 5, 4, 8, 9, 11],
            "freshAir openView alone company quiet parent child openView",
            [(7, 4), (1, 2)]),
        DailyDeal(
            .cafe, [11, 9, 2, 1, 3, 7, 6, 5],
            "openView openView freshAir sheltered window parent child company",
            [(0, 2), (1, 4)]),
        DailyDeal(
            .theater, [9, 3, 8, 1, 2, 6, 5, 7],
            "openView window openView company clearSightline parent child nearGroup",
            [(2, 1), (0, 3)]),
        DailyDeal(
            .wedding, [2, 1, 3, 8, 4, 6, 7, 0],
            "company window freshAir openView openView parent child quiet",
            [(3, 7), (4, 1)]),
        DailyDeal(
            .ferry, [3, 9, 6, 4, 11, 0, 1, 2],
            "company openView openView quiet sheltered parent child window",
            [(2, 3), (1, 7)]),
        DailyDeal(
            .concert, [9, 3, 11, 8, 10, 4, 5, 2],
            "openView window openView freshAir company parent child clearSightline",
            [(0, 1), (2, 7)]),
        DailyDeal(
            .bus, [8, 2, 4, 3, 11, 1, 0, 7],
            "quiet company freshAir window openView parent child openView",
            [(4, 0), (7, 2)]),
        DailyDeal(
            .cafe, [8, 10, 0, 1, 9, 4, 5, 3],
            "openView openView window company quiet parent child sheltered",
            [(0, 3), (1, 2)]),
        DailyDeal(
            .theater, [0, 11, 9, 10, 7, 6, 5, 2],
            "clearSightline window openView openView company parent child quiet",
            [(2, 7), (3, 0)]),
        DailyDeal(
            .wedding, [5, 0, 3, 8, 7, 2, 4, 1],
            "openView window freshAir openView likesNoise parent child company",
            [(3, 1), (0, 7)]),
        DailyDeal(
            .ferry, [4, 0, 6, 3, 5, 10, 11, 9],
            "quiet freshAir openView window company parent child openView",
            [(7, 3), (2, 1)]),
        DailyDeal(
            .concert, [8, 3, 6, 2, 9, 11, 10, 7],
            "openView window company freshAir openView parent child clearSightline",
            [(4, 3), (0, 1)]),
    ]
}
