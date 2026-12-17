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

private final class AlbumHost: UIViewController {
    var shown: UIViewController?

    override func present(
        _ viewControllerToPresent: UIViewController, animated flag: Bool, completion: (() -> Void)? = nil
    ) {
        shown = viewControllerToPresent
        completion?()
    }
}

extension EntryTests {
    func testAlbumAndFreeSettingsLayout() throws {
        let original = DailyJournal.visible
        DailyJournal.visible = true
        defer { DailyJournal.visible = original }
        let journal = DailyJournal()
        let stages = try StageCatalog.load()
        let saved = Journey(validatedStages: stages)
        for size in [CGSize(width: 667, height: 375), CGSize(width: 874, height: 402),
                     CGSize(width: 1376, height: 1032)] {
            let frame = CGRect(origin: .zero, size: size)
            let host = AlbumHost()
            let menu = StoryControls(frame: frame, page: .menu, journey: saved, stages: stages, focus: nil)
            menu.daily = { journal.present(from: host) { _ in XCTFail("Opening the album must not start play") } }
            menu.setNeedsLayout()
            menu.layoutIfNeeded()
            let daily = try XCTUnwrap(menu.subviews.compactMap { $0 as? UIButton }.first {
                $0.configuration?.title == "Daily Seat"
            })
            XCTAssertTrue(menu.bounds.contains(daily.frame))
            daily.sendActions(for: .touchUpInside)
            let nav = try XCTUnwrap(host.shown as? UINavigationController)
            let archive = try XCTUnwrap(nav.topViewController as? UITableViewController)
            nav.view.frame = frame
            nav.view.layoutIfNeeded()
            archive.loadViewIfNeeded()
            let pages = try XCTUnwrap(archive.navigationItem.titleView as? UISegmentedControl)
            XCTAssertEqual(pages.titleForSegment(at: 1), "Sticker album")
            XCTAssertTrue(pages.isEnabledForSegment(at: 1))
            XCTAssertEqual(archive.tableView.numberOfSections, 2)
            pages.selectedSegmentIndex = 1
            pages.sendActions(for: .valueChanged)
            XCTAssertEqual(archive.tableView.numberOfSections, 5)
            let titles = (0..<5).compactMap { archive.tableView(archive.tableView, titleForHeaderInSection: $0) }
            XCTAssertEqual(titles, ["Happy moments", "Venue postcards", "Wishes fulfilled", "Journey stickers", "Story stamps"])
            let settings = StoryControls(frame: frame, page: .settings, journey: saved, stages: stages, focus: nil)
            var actions = [String]()
            settings.unlock = { actions.append("buy") }
            settings.restore = { actions.append("restore") }
            settings.setNeedsLayout()
            settings.layoutIfNeeded()
            for title in ["Unlock all stops", "Restore purchases"] {
                let button = try XCTUnwrap(settings.subviews.compactMap { $0 as? UIButton }.first {
                    $0.configuration?.title == title
                })
                XCTAssertTrue(settings.bounds.contains(button.frame))
                button.sendActions(for: .touchUpInside)
            }
            XCTAssertEqual(actions, ["buy", "restore"])
            settings.unlocked = true
            XCTAssertTrue(settings.subviews.compactMap { ($0 as? UILabel)?.text }.contains("Full journey purchased"))
            print("INV-137 \(size) archive, five album sections and both Settings actions.")
        }
    }
}
