import UIKit
import XCTest
@testable import SeatSwarm

/// Regression for the entry boundary shared by the map, crossing and paused ride.
@MainActor
final class EntryTests: XCTestCase {
    func testTicketDoesNotStartOrOverwriteThePendingRoom() throws {
        let controller = RideController()
        let routes = try StageCatalog.load()
        controller.journey = Journey(validatedStages: routes)
        XCTAssertTrue(controller.journey.send(.elapsed))
        for stage in routes.prefix(8) {
            let ticks = stage.duration
            XCTAssertTrue(controller.journey.send(.finish(happyTicks: ticks, elapsed: ticks, swaps: 1)))
        }
        XCTAssertTrue(controller.journey.send(.elapsed))
        XCTAssertEqual(controller.journey.screen, .stage(9))
        let snapshot = try controller.journey.encoded()
        controller.loadViewIfNeeded()
        controller.view.frame = CGRect(x: 0, y: 0, width: 874, height: 402)
        let previous = controller.game.bus.stage.id
        controller.presentPage(controller.journey.screen)
        XCTAssertEqual(controller.game.bus.stage.id, previous)
        XCTAssertNil(controller.ticket.superview)
        let card = try XCTUnwrap(controller.view.subviews.compactMap { $0 as? RideCard }.first)
        XCTAssertTrue(card.accessibilityViewIsModal)
        XCTAssertEqual(try controller.journey.encoded(), snapshot)
    }

    func testFreeAlbumAndArchiveHaveNoStoreDependency() throws {
        let journal = DailyJournal()
        let wasVisible = DailyJournal.visible
        defer { DailyJournal.visible = wasVisible }
        DailyJournal.visible = true
        XCTAssertTrue(journal.enabled)
        XCTAssertTrue(journal.albumEnabled)
        XCTAssertTrue(journal.dailyEnabled)
    }
}
