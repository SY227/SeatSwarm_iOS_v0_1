import SeatFlow
import StageIO
import XCTest

final class NavigationTests: XCTestCase {
    func testTransitionTable() throws {
        let stages = try StageCatalog.load()
        var options = Preferences()
        options.reduced = true
        let alphabet: [FlowEvent] = [
            .skip, .elapsed, .journey, .settings, .back, .play(1), .play(2), .resume, .change(options),
            .complete(happyTicks: 0), .complete(happyTicks: Int.min), .complete(happyTicks: Int.max),
        ]

        // Exercise every event kind on every screen, including negative
        // cases. A rejected event cannot mutate progress or preferences.
        func check(_ world: Journey, allowed: [(FlowEvent, AppScreen)]) throws {
            let data = try world.encoded()
            for event in alphabet {
                var trial = world
                let expected = allowed.first(where: { $0.0 == event })?.1
                let label = "\(world.screen) + \(event)"
                XCTAssertEqual(trial.send(event), expected != nil, label)
                XCTAssertEqual(trial.screen, expected ?? world.screen, label)
                if expected == nil { XCTAssertEqual(try trial.encoded(), data, label) }
            }
        }

        var run = Journey(stages: stages)
        try check(run, allowed: [(.skip, .menu), (.elapsed, .menu)])
        XCTAssertTrue(run.send(.elapsed))
        let menu: [(FlowEvent, AppScreen)] = [(.journey, .map), (.settings, .settings)]
        try check(run, allowed: menu)
        XCTAssertTrue(run.send(.settings))
        try check(run, allowed: [(.back, .menu), (.change(options), .settings)])
        XCTAssertTrue(run.send(.back))
        XCTAssertTrue(run.send(.journey))
        try check(run, allowed: [(.play(1), .stage(1)), (.back, .menu)])
        XCTAssertTrue(run.send(.play(1)))
        try check(run, allowed: [(.back, .map), (.complete(happyTicks: 0), .stage(2))])
        var firstMenu = run
        XCTAssertTrue(firstMenu.send(.back))
        XCTAssertTrue(firstMenu.send(.back))
        try check(firstMenu, allowed: menu + [(.resume, .stage(1))])

        for (index, stage) in stages.enumerated() {
            XCTAssertEqual(run.screen, .stage(stage.id))
            XCTAssertTrue(run.send(.complete(happyTicks: 0)))
            if stage.id == stages.count { break }
            let next = stages[index + 1]
            if stage.venue != next.venue {
                XCTAssertEqual(run.screen, .transition(next.id))
                try check(run, allowed: [(.skip, .stage(next.id)), (.elapsed, .stage(next.id))])
                XCTAssertTrue(run.send(.elapsed))
            }
        }
        XCTAssertEqual(run.screen, .ending(.quietRideHome))
        try check(run, allowed: [(.back, .menu), (.skip, .menu), (.elapsed, .menu)])
    }

    func testSkippedAndWatchedRoutesMatch() throws {
        let stages = try StageCatalog.load()
        var skipped = Journey(stages: stages)
        var watched = skipped
        func vignette() throws {
            XCTAssertEqual(skipped.screen, watched.screen)
            XCTAssertTrue(skipped.send(.skip))
            XCTAssertTrue(watched.send(.elapsed))
            XCTAssertEqual(skipped.screen, watched.screen)
            XCTAssertEqual(try skipped.encoded(), try watched.encoded())
        }
        try vignette()
        for event in [FlowEvent.journey, .play(1)] {
            XCTAssertTrue(watched.send(event))
            XCTAssertTrue(skipped.send(event))
        }
        var transitions = 0
        for stage in stages {
            XCTAssertEqual(watched.screen, .stage(stage.id))
            let complete = FlowEvent.complete(happyTicks: stage.duration)
            XCTAssertTrue(watched.send(complete))
            XCTAssertTrue(skipped.send(complete))
            if case .transition = watched.screen {
                transitions += 1
                try vignette()
            }
        }
        XCTAssertEqual(transitions, Set(stages.map(\.venue)).count - 1)
        XCTAssertEqual(watched.screen, .ending(.lanternNight))
        try vignette()
        XCTAssertEqual(watched.screen, .menu)
    }
}
