import Foundation
import SeatCore
import SeatFlow
import StageIO
import XCTest

final class MotionTests: XCTestCase {
    func testLiftIsVisibleOnContactAndSettlesAfterThreeFrames() {
        XCTAssertEqual(Ride.liftFrames, 3)
        XCTAssertEqual(RiderMotion.lift(frame: -1), .still)
        let touch = RiderMotion.lift(frame: 0)
        let press = RiderMotion.lift(frame: 1)
        let rebound = RiderMotion.lift(frame: 2)
        let held = RiderMotion.lift(frame: 3)
        XCTAssertGreaterThan(touch.xMilli, 1000)
        XCTAssertLessThan(press.yMilli, touch.yMilli)
        XCTAssertLessThan(touch.xMilli, press.xMilli)
        XCTAssertLessThan(press.yMilli, rebound.yMilli)
        XCTAssertLessThan(rebound.yMilli, held.yMilli)
        XCTAssertEqual(held, RiderMotion.lift(frame: Int.max))
        XCTAssertEqual(held, RiderMotion.transfer(frame: 0, duration: Ride.animTicks, lead: true))
        for pose in [touch, press, rebound, held] {
            XCTAssertEqual(pose.rise, 0)
            XCTAssertGreaterThanOrEqual(pose.yMilli, 1000)
        }
    }

    func testWeightTransferMatchesEverySupportedSwapDuration() {
        for duration in 2...Ride.maxLatencyTicks {
            for lead in [true, false] {
                var previous = -1
                let heights = lead ? 0...Ride.swapRise : -Ride.displacedDip...0
                for frame in 0...duration {
                    let pose = RiderMotion.transfer(frame: frame, duration: duration, lead: lead)
                    let linear = RiderMotion.linear(frame: frame, duration: duration)
                    XCTAssertGreaterThan(pose.progressMilli, previous)
                    previous = pose.progressMilli
                    XCTAssertEqual(linear, RiderMotion(progressMilli: frame * 1000 / duration))
                    XCTAssertTrue((1000...1100).contains(pose.yMilli))
                    XCTAssertTrue(heights.contains(pose.rise))
                    if frame == 0 { XCTAssertEqual(previous, 0) }
                    if frame == duration { XCTAssertEqual(pose, RiderMotion(progressMilli: 1000)) }
                }
            }
        }
        let mid = Ride.animTicks / 2
        let lead = RiderMotion.transfer(frame: mid, duration: Ride.animTicks, lead: true)
        let follow = RiderMotion.transfer(frame: mid, duration: Ride.animTicks, lead: false)
        XCTAssertGreaterThan(lead.progressMilli, follow.progressMilli)
        XCTAssertEqual(lead.rise - follow.rise, Ride.swapRise + Ride.displacedDip)
        XCTAssertEqual(lead.leanMilli, -follow.leanMilli)
    }

    func testINV186HappyLandingAnswersAreDistinctAndSettle() {
        func sample(_ who: Species, _ frame: Int, happy: Bool = true) -> RiderMotion {
            RiderMotion.land(frame: frame, rider: who, happy: happy)
        }
        for who in Species.allCases {
            XCTAssertNotEqual(sample(who, 0), .still)
            XCTAssertEqual(sample(who, -1), .still)
            XCTAssertEqual(sample(who, Ride.landFrames), .still)
            for tick in 0..<Ride.landFrames {
                let pose = sample(who, tick)
                XCTAssertTrue((1000...(1000 + Ride.landPressMilli)).contains(pose.xMilli))
                XCTAssertTrue((1000...(1000 + Ride.landPressMilli)).contains(pose.yMilli))
                XCTAssertTrue((0...16).contains(pose.rise))
                XCTAssertLessThanOrEqual(abs(pose.leanMilli), 55)
                XCTAssertEqual(sample(who, tick, happy: false).leanMilli, 0)
                XCTAssertEqual(sample(.cat, tick).leanMilli, -sample(.bunny, tick).leanMilli)
            }
        }
        XCTAssertLessThan(sample(.dog, 4).leanMilli * sample(.dog, 8).leanMilli, 0)
        XCTAssertNotEqual(sample(.bunny, 6).leanMilli, 0)
        XCTAssertGreaterThan(sample(.duckling, 4).rise, sample(.duckling, 8).rise)
        XCTAssertGreaterThan(sample(.duckling, 8).rise, sample(.duckling, 7).rise)
        XCTAssertGreaterThan(sample(.parentDuck, 8).leanMilli, 0)
    }

    /// Sampling can happen several times per simulation tick on a fast
    /// display, or not at all under load. Neither case can defer a drop.
    func testINV165NoAdditionalInputTickAcrossCampaign() throws {
        let stages = try StageCatalog.load()
        XCTAssertEqual(stages.count, 48)
        for stage in stages {
            let file = String(format: "replays/golden/stages/%02d.json", stage.id)
            let bytes = try Data(contentsOf: StageFixtures.root.appendingPathComponent(file))
            let record = try JSONDecoder().decode(Replay.self, from: bytes)
            let command = try XCTUnwrap(record.inputs.first)
            var rendered = State(stage: stage, commitGuard: false)
            for _ in 1..<command.tick { rendered.advance() }
            var control = rendered
            for frame in 0...Ride.animTicks {
                let events = frame == 0 ? [command.event] : []
                rendered.advance(events)
                control.advance(events)
                for swap in rendered.swaps {
                    for lead in [true, false] {
                        let sample = RiderMotion.transfer(
                            frame: rendered.tick - swap.released, duration: rendered.tuning.animTicks,
                            lead: lead)
                        XCTAssertEqual(
                            sample, RiderMotion.transfer(frame: frame, duration: Ride.animTicks, lead: lead))
                    }
                }
                XCTAssertEqual(rendered.hash, control.hash)
                XCTAssertEqual(rendered.lastCommits, control.lastCommits)
                if frame == 0 { XCTAssertEqual(rendered.swaps.first?.released, command.tick) }
                if frame < Ride.animTicks { XCTAssertTrue(rendered.lastCommits.isEmpty) }
            }
            XCTAssertEqual(rendered.lastCommits.count, 1)
            XCTAssertEqual(rendered.metrics.maxLatency, Ride.animTicks)
        }
        print("INV-165 sampled 48 opening drops, no extra simulation ticks.")
    }
}
