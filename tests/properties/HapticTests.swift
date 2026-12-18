import SeatCore
import SeatFlow
import StageIO
import XCTest

@available(macOS 10.15, *)
final class HapticTests: XCTestCase {
    @MainActor
    private final class Recorder: HapticOutput {
        var prepared = [HapticEvent]()
        var played = [HapticEvent]()

        func prepare(_ event: HapticEvent) { prepared.append(event) }
        func play(_ event: HapticEvent) { played.append(event) }
    }

    func testINV185EveryEventRespectsPreferenceAndReplay() async {
        await MainActor.run {
            let events: [HapticEvent] = [.lift, .hoverValid, .land, .chainRipple, .frownSoft, .stamp]
            XCTAssertEqual(HapticEvent.allCases, events)
            XCTAssertEqual(
                events.map(\.strength),
                [
                    Ride.hapticLift, Ride.hapticHover, Ride.hapticLand, Ride.hapticRipple, Ride.hapticFrown,
                    Ride.hapticStamp,
                ])
            XCTAssertTrue(events.allSatisfy { (1...100).contains($0.strength) })
            XCTAssertLessThan(HapticEvent.hoverValid.strength, HapticEvent.lift.strength)
            XCTAssertLessThan(HapticEvent.frownSoft.strength, HapticEvent.land.strength)
            XCTAssertLessThan(HapticEvent.land.strength, HapticEvent.chainRipple.strength)
            for enabled in [true, false] {
                var preferences = Preferences()
                preferences.haptics = enabled
                for replay in [true, false] {
                    let output = Recorder()
                    let pulses = HapticChoreographer(output: output)
                    for event in events {
                        pulses.prepare(event, enabled: preferences.haptics, replay: replay)
                        pulses.send(event, enabled: preferences.haptics, replay: replay)
                    }
                    let expected = enabled && !replay ? events : []
                    XCTAssertEqual(output.prepared, expected)
                    XCTAssertEqual(output.played, expected)
                }
            }
            print("INV-185 dispatched 6/6 events. No replay or muted preparation or impacts.")
        }
    }

    func testINV185SingleContactPerRedrawAndNoStalePulses() async {
        await MainActor.run {
            let output = Recorder()
            let pulses = HapticChoreographer(output: output)
            pulses.landed(sweep: false, frown: false)
            pulses.landed(sweep: false, frown: false)
            pulses.finishFrame(enabled: true, replay: false)
            pulses.landed(sweep: false, frown: true)
            pulses.landed(sweep: false, frown: false)
            pulses.finishFrame(enabled: true, replay: false)
            pulses.landed(sweep: false, frown: false)
            pulses.stamped()
            pulses.finishFrame(enabled: true, replay: false)
            pulses.landed(sweep: true, frown: false)
            pulses.landed(sweep: false, frown: true)
            pulses.stamped()
            pulses.finishFrame(enabled: true, replay: false)
            // Clearing, disabling or replaying must consume a pending contact.
            pulses.stamped()
            pulses.reset()
            pulses.finishFrame(enabled: true, replay: false)
            pulses.stamped()
            pulses.finishFrame(enabled: false, replay: false)
            pulses.finishFrame(enabled: true, replay: false)
            pulses.landed(sweep: true, frown: true)
            pulses.finishFrame(enabled: true, replay: true)
            pulses.finishFrame(enabled: true, replay: false)
            XCTAssertEqual(output.played, [.land, .frownSoft, .stamp, .chainRipple])
        }
    }

    func testINV185CommittedSweepInHeadlessReplayIsSilent() async throws {
        try await MainActor.run {
            let stage = try XCTUnwrap(StageCatalog.load().first { $0.id == 7 })
            let commands = [
                Command(tick: 1, event: .drop(.parrot, SeatID(3))),
                Command(tick: 61, event: .drop(.parentDuck, SeatID(11))),
            ]
            let trace = Replay(
                stage: stage, seed: 227, tuning: Tuning(), commitGuard: false, inputs: commands, ticks: 100)
            let hashes = trace.hashes(stage: stage)
            for replay in [false, true] {
                let output = Recorder()
                let pulses = HapticChoreographer(output: output)
                var prior = State(stage: stage, commitGuard: false)
                var observed = [UInt64]()
                let end = try trace.reconstructed(stage: stage) { room in
                    for effect in LandingFeel.events(from: prior, to: room, chains: true) {
                        pulses.landed(sweep: effect.sweep, frown: effect.concern != nil)
                    }
                    pulses.finishFrame(enabled: true, replay: replay)
                    observed.append(room.hash)
                    prior = room
                }
                XCTAssertEqual(end.metrics.committed, 2)
                XCTAssertEqual(observed, hashes)
                XCTAssertEqual(output.played.count, replay ? 0 : 2)
                if !replay { XCTAssertEqual(output.played.last, .chainRipple) }
            }
        }
    }

    func testINV185HoverOnlyOnEntryToAnotherValidSeat() throws {
        for stage in try StageCatalog.load() {
            let room = State(stage: stage)
            for rider in stage.cast {
                let origin = try XCTUnwrap(room.seating.seat(of: rider))
                for candidate in room.graph.ids {
                    XCTAssertEqual(
                        HapticEvent.validHover(from: nil, to: candidate, rider: rider, in: room),
                        candidate != origin)
                    XCTAssertFalse(
                        HapticEvent.validHover(from: candidate, to: candidate, rider: rider, in: room))
                }
                XCTAssertFalse(HapticEvent.validHover(from: origin, to: nil, rider: rider, in: room))
                XCTAssertFalse(HapticEvent.validHover(from: nil, to: SeatID(-1), rider: rider, in: room))
            }
        }
    }
}
