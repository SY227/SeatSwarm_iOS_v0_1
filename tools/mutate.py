#!/usr/bin/env python3
"""N2. Mutate a private package and run the existing targeted XCTest for each edit."""
import argparse
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
REPORT = ROOT / "swarm/reports/mutations.md"
MINIMUM = 100
# The temporary package deliberately excludes the app, bots, CLI and generated build products.
PACKAGE = """// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "MutationSuite", targets: [
    .target(name: "SeatCore", path: "core", exclude: ["Venues"]),
    .target(name: "StageIO", dependencies: ["SeatCore"], path: "stageio"),
    .target(name: "SeatFlow", dependencies: ["SeatCore"], path: "flow"),
    .target(name: "SeatPersonas", dependencies: ["SeatCore", "SeatFlow", "StageIO"], path: "swarm/Personas"),
    .testTarget(name: "SeatCoreTests", dependencies: ["SeatCore", "StageIO", "SeatFlow", "SeatPersonas"], path: "tests")
])
"""
EVALUATE = "testPureEvaluationAndProjection"
GUARD = "testPreviewAndCommitAgreeWithBothPartsOfTheGuard"
RETURN = "testFreedSeatSurvivesArrivalPreviewAndUndo"
MALFORMED = "testTruncationAndMalformedRecords"
VALIDATION = "testMalformedStageValidation"
TRANSITIONS = "testTransitionTable"
SAVE = "testSaveIntegrity"
# Each tuple identifies a unique token sequence, its replacement and the test expected to fail.
EDITS = [
    ("Evaluate", "Keep direct sunlight under the stop canopy", "if let lit = litWindow",
     "if let lit = sun", "testStopRelaxesWindowAndInterruptsCatBeforeCommit"),
    ("Evaluate", "Ignore the skunk's scent", "!adjacent(.skunk)", "true", EVALUATE),
    ("Evaluate", "Shorten the chatter radius", "!Adjacency.earshot(of: p, in: graph).contains(q)",
     "!Adjacency.indices(of: p, in: graph).contains(q.raw)", EVALUATE),
    ("Evaluate", "Let the wrong passenger obscure the view", "case .sightline: return front != .dog",
     "case .sightline: return front != .bunny", EVALUATE),
    ("Evaluate", "Count any neighbor as family", "case .near(let other): return adjacent(other)",
     "case .near: return hasCompany()", EVALUATE),
    ("Evaluate", "Give wishes the weight of needs", "rule.need ? 2 : 1", "rule.need ? 2 : 2", EVALUATE),
    ("Commit", "Block neutral venue changes", "result.score >= score", "result.score > score", GUARD),
    ("Commit", "Block neutral displaced riders", "result.satisfaction(other) < satisfaction(other)",
     "result.satisfaction(other) <= satisfaction(other)", GUARD),
    ("Commit", "Retain consumed undo history", "history.popLast()", "history.last",
     "testUndoRestoresEveryLegalOpeningMove"),
    ("Commit", "Lose a pending return on undo", "transit(warning, warningOnly: true)", "_ = warning", RETURN),
    ("Buffer", "Close cancellation one tick early", "tick - swaps[i].released <= tuning.cancelTicks", "tick - swaps[i].released < tuning.cancelTicks", "testEdges"),
    ("Buffer", "Close confirmation one tick early", "<= tuning.confirmTicks { swaps[i].confirmed",
     "< tuning.confirmTicks { swaps[i].confirmed", "testEdges"),
    ("Buffer", "Expire buffered drops one tick early", "tick - next.at <= tuning.bufferTicks",
     "tick - next.at < tuning.bufferTicks", "testBusyRetryWindowIncludesTheLastTick"),
    ("Buffer", "Shorten seat grace", "tick - recent[to.raw] <= tuning.seatGraceTicks",
     "tick - recent[to.raw] < tuning.seatGraceTicks", "testFreshlyOccupiedAndFreedSeatGrace"),
    ("Buffer", "Allow a player to interrupt a commit", "tick - $0.released > window",
     "tick - $0.released > window + 5", "testPlayerCannotPreemptACommit"),
    ("Step", "Skip the canopy interrupt", "interrupt(.cat, priority: .system)",
     "interrupt(.cat, priority: .player)", "testStopRelaxesWindowAndInterruptsCatBeforeCommit"),
    ("Step", "Reduce advance warning to one second", "stop.at - Ride.telegraphTicks",
     "stop.at - 60", "testEveryScriptedChangeAnnouncedAndRateLimited"),
    ("Step", "Process transit one tick late", "tick >= stop.at && (stop.change.isTransit",
     "tick > stop.at && (stop.change.isTransit", RETURN),
    ("Step", "Ignore a swap at the change tick", "if !blocked { apply(stop.change)",
     "if !blocked || tick == stop.at { apply(stop.change)", "testChangesDoNotLeaveAffectedPassengerInFlight"),
    ("Replay", "Accept a future version", "version == 1", "version >= 1", MALFORMED),
    ("Replay", "Accept other venues", 'venueId == "bus"', "!venueId.isEmpty", MALFORMED),
    ("Replay", "Accept out-of-order inputs", "command.tick >= last", "command.tick >= 1", MALFORMED),
    ("Replay", "Replay inputs one tick late", "inputs[index].tick == s.tick + 1",
     "inputs[index].tick == s.tick", "testReplayMatchesLiveEveryTick"),
    ("Stage", "Drop one contact from each neighboring group", "contactList.append(links)",
     "contactList.append(Array(links.dropLast()))", "testGraphTopology"),
    ("Stage", "Accept a one-way edge to an isolated seat", "seats[index].neighbors.contains(i)",
     "seats[index].neighbors.isEmpty || seats[index].neighbors.contains(i)", VALIDATION),
    ("Stage", "Accept a happiness target over 100 percent", "(1...100).contains(f.target)",
     "(1...101).contains(f.target)", VALIDATION),
    ("Stage", "Accept retired data", "!old.contains(.reserved)", "true", VALIDATION),
    ("Stage", "Accept an invalid light level", "(0...100).contains(seg.light)",
     "(0...101).contains(seg.light)", VALIDATION),
    ("stageio/StageCatalog", "Leak raw decoding errors", "catch { throw StageError.malformed }",
     "catch { throw error }", VALIDATION),
    ("Step", "Show the scenery cue one tick late", "next.at - tick <= Ride.telegraphTicks",
     "next.at - tick < Ride.telegraphTicks", "testSceneryTelegraphs"),
    ("Step", "Advance the exterior one tick early", "tick == stage.timeline[phase+1].at",
     "tick + 1 == stage.timeline[phase + 1].at", "testSceneryTelegraphs"),
    ("Evaluate", "Disable the systemic open-view rule", "if !exteriorSystemic { return true }",
     "if exteriorSystemic { return true }", "testSceneryChangesOnlyWithSystemicView"),
    ("Replay", "Leave the stage and scenery out of the state hash", "if stage.id != 0 { add(stage.id)",
     "if stage.id < 0 { add(stage.id)", "testHashIncludesScenery"),
    ("flow/Journey", "Lock the next unfinished stage", "id <= current",
     "id < current", "testLinearUnlocks"),
    ("flow/Journey", "Skip the menu after the opening", "(.opening, .elapsed): screen = .menu",
     "(.opening, .elapsed): screen = .map", TRANSITIONS),
    ("flow/Journey", "Open settings instead of the journey map", "(.menu, .journey): screen = .map",
     "(.menu, .journey): screen = .settings", TRANSITIONS),
    ("flow/Journey", "Allow Continue before a save exists", "guard hasSave, unlocked(current)",
     "guard unlocked(current)", TRANSITIONS),
    ("flow/Journey", "Accept future save versions", "snapshot.version == 1",
     "snapshot.version >= 1", SAVE),
    ("flow/Journey", "Ignore a mismatched save checksum", "(try? checksum(snapshot.progress)) == snapshot.checksum",
     "(try? checksum(snapshot.progress)) != nil", SAVE),
    ("flow/Journey", "Forget accessibility or sound options on load", "result.preferences = progress.preferences",
     "result.preferences = Preferences()", SAVE),
    ("flow/Journey", "Replace a completed stage's best result with a worse replay",
     "max(scores[id - 1], happyTicks)", "min(scores[id - 1], happyTicks)", "testEndingThreshold"),
    ("flow/Journey", "Move the lantern ending past the exact threshold", "happy * 100 >= possible * threshold",
     "happy * 100 > possible * threshold", "testEndingThreshold"),
    ("flow/Journey", "Replay mistakenly proceeds to another room", "if best > 0 { screen = .map",
     "if best > 0 { screen = .stage(id)", "testReplaysReturnToMap"),
    ("flow/Journey", "A replay replaces a better lantern result", "max(best, lastAward)",
     "lastAward", "testReplaysReturnToMap"),
    ("flow/Journey", "Exclude the hundredth lantern", "totalLanterns >= Self.lanternGoal",
     "totalLanterns > Self.lanternGoal", "testLanternCutoffAndReplayEnding"),
    ("flow/Journey", "Deny the last par swap", "swaps <= target.moves + 2",
     "swaps < target.moves + 2", "testLanternBandsAndPauseOptions"),
    ("flow/Journey", "Exclude exact silver thresholds", "happy * 100 >= elapsed * target.silver",
     "happy * 100 > elapsed * target.silver", "testLanternBandsAndPauseOptions"),
    ("Preview", "Guarantee the last drop", "stage.duration - tick < horizon", "stage.duration - tick < 0", "testINV64HorizonBoundaries"),
    ("Preview", "Ignore the last tick of exterior drift", "stage.timeline[phase + 1].at - tick <= horizon", "stage.timeline[phase + 1].at - tick < horizon", "testINV64HorizonBoundaries"),
    ("Preview", "Ignore the last tick of a scheduled event", "stage.events[cursor].at - tick <= horizon", "stage.events[cursor].at - tick < horizon", "testStopAndBusyPrompts"),
    ("Preview", "Ignore local pending touches", "pendingInput || undoPending", "undoPending", "testStopAndBusyPrompts"),
    ("Preview", "Drop confirm from prediction horizon", "tuning.confirmTicks + tuning.animTicks", "tuning.animTicks", "testINV64HorizonBoundaries"),
    ("flow/RuleReadout", "Inflate preview count", "preview = .exact(projectedHappy)", "preview = .exact(projectedHappy + 1)", "testINV64HorizonBoundaries"),
    ("flow/RuleReadout", "Remove onboarding before the first landing", "room.metrics.committed == 0", "room.metrics.queued == 0", "testINV70InstructionLivesUntilLanding"),

    ("flow/MarkerLayout", "Lose pips on lower edge", "target.y < height", "target.y <= height", "testMarkerBoundsAndUnhappyOnly"),
    ("flow/MarkerLayout", "Allow ticket to touch play", "port.width + 8 + size * col", "port.width + size * col", "testMarkerBoundsAndUnhappyOnly"),
    ("flow/SignLayout", "No tablet scaling", "(base * 5 + 3) / 4", "base", "testSignScaleAndDirtyCache"),
    ("flow/SignLayout", "Reuse layout after moving a seat", "&& anchors == last", "&& anchors.count == last.count", "testSignScaleAndDirtyCache"),
    ("stageio/DailySeat", "Offer while playing", "!inRoom && !daily", "!daily", "testNoPurchaseDuringPlay"),
    ("stageio/DailySeat", "Lock old entries", "day <= today", "day == today", "testArchiveNeverExpires"),
    ("stageio/DailySeat", "Repeat daily deals", "date / deck.count", "0", "testDailyValidity"),
    ("flow/RideHistory", "Limit undo to four gestures", "previous.count > 32", "previous.count > 4", "testUndoRestoresExactPreGestureHashes"),
    ("flow/RideHistory", "Leak gestures into the saved trace", "last.tick > room.tick", "last.tick > Int.max", "testUndoRestoresExactPreGestureHashes"),
    ("flow/RideRules", "Repeat second hint", "if last >= Level.trail.rawValue { return .ghost }", "if last > Level.trail.rawValue { return .ghost }", "testOneTapAdvancesOneRungFromTheVisibleHint"),
    ("flow/RideRules", "Give answer as first clue", "target: shown == .cause ? nil : target", "target: shown == .cause ? target : nil", "testOneTapAdvancesOneRungFromTheVisibleHint"),
    ("flow/VoiceAllocator", "Allow a fourth simultaneous voice", "capacity = min(3, max(1, limit))", "capacity = min(4, max(1, limit))", "testINV72DuckingAndVoiceLimit"),
    ("flow/VoiceAllocator", "Under-duck the music", "reduction = min(-6, decibels)", "reduction = min(-2, decibels)", "testINV72DuckingAndVoiceLimit"),
    ("flow/VoiceAllocator", "Delay voice priority", "attackMilliseconds = 46", "attackMilliseconds = 81", "testINV72DuckingAndVoiceLimit"),
    ("flow/VoiceAllocator", "Repeat settled swell", "let rising = value && !settled", "let rising = value", "testINV72SwellOnlyOncePerSettle"),
    ("flow/VoiceAllocator", "Let chatter displace stamps", "if !cue.protected {", "if true {", "testINV72BurstRetainsEveryStamp"),
    ("stageio/StageCurve", "Forbid the two-move growth allowance", "moves + 2", "moves + 1", "testINV60CurveLawAndOpening"),
    ("stageio/StageCurve", "Allow a double par jump", "moves * 3 / 2", "moves * 2", "testINV60CurveLawAndOpening"),
    ("stageio/StageCurve", "Reject the opening pair", "unhappy.count <= 2", "unhappy.count < 2", "testINV60CurveLawAndOpening"),
    ('flow/MarkerLayout', 'Ignore the last narrow gutter', 'if lane < 88 {', 'if lane < 87 {', 'testINV87EveryGutterAndClippedRider'),
    ('flow/MarkerLayout', 'Collapse the top margin', 'y: -8 - side * (rows - index / columns)', 'y: -7 - side * (rows - index / columns)', 'testINV87EveryGutterAndClippedRider'),
    ('flow/MarkerLayout', 'Mark happy riders too', 'let cut = targets.filter { $0.unhappy && !includes($0) }', 'let cut = targets.filter { !includes($0) }', 'testINV87NarrowRegressionSweep'),
    ('stageio/DailySeat', 'Lose par twelve', '6 + date % 7', '6 + date % 6', 'testDailyValidity'),
    ('stageio/DailySeat', 'Hide daily by default', 'init(dailySeat: Bool = true)', 'init(dailySeat: Bool = false)', 'testArchiveNeverExpires'),
    ('stageio/DailySeat', 'Preview unfinished dates', 'day >= 0 && day <= today', 'day >= 0', 'testArchiveNeverExpires'),
    ('stageio/StickerAlbum', 'Give a pair a chain sticker', 'count >= 3, room.metrics.committed > 0', 'count >= 2, room.metrics.committed > 0', 'testINV96PermanentAlbum'),
    ('stageio/StickerAlbum', 'Issue daily gold', 'guard (1...48).contains(stage.id)', 'guard stage.id >= 1', 'testINV96PermanentAlbum'),
    ('stageio/StickerAlbum', 'Duplicate album awards', '!awards.contains(where: { $0.key == key })', '!key.isEmpty', 'testINV96PermanentAlbum'),
    ('core/LanternBar', 'Lose exact gold', 'tick <= gold.ticks', 'tick < gold.ticks', 'testINV84HumanTiming'),
    ('core/LanternBar', 'Lose exact silver', 'tick <= silver.ticks', 'tick < silver.ticks', 'testINV84HumanTiming'),
    ('core/LanternBar', 'Unsolved board earns silver', 'tick >= 0 else { return 1 }', 'tick >= 0 else { return 2 }', 'testINV84HumanTiming'),
    ('flow/Journey', 'Postcard sends players home', '(.transition, .back): screen = .map', '(.transition, .back): screen = .menu', 'testINV89EveryScreenHasBack'),
    ('flow/Journey', 'Opening Back bypasses menu', '(.opening, .back), (.menu, .back): screen = .menu', '(.opening, .back), (.menu, .back): screen = .map', 'testINV89EveryScreenHasBack'),
    ('flow/RideRules', 'Record last happy time', 'if room.happy && firstHappyTick == nil', 'if room.happy', 'testFirstHappyIsStableThroughSaveAndUndo'),
    ('flow/RideRules', 'Record time late', 'firstHappyTick = room.tick', 'firstHappyTick = room.tick + 1', 'testFirstHappyIsStableThroughSaveAndUndo'),
    ('flow/ExperienceFlags', 'Keep playing authorizes restart', 'func keep() { pending = false }', 'func keep() { pending = true }', 'testConfirmationIsOneShotAndDefaultsToKeep'),
    ('flow/ExperienceFlags', 'Restart twice', 'pending = false\n        return true', 'pending = true\n        return true', 'testConfirmationIsOneShotAndDefaultsToKeep'),
    ('flow/ExperienceFlags', 'Ignore the DailySeat switch', '!arguments.contains("-noDailySeat")', 'true', 'testAllFeaturesOptOutSeparately'),
    ('flow/ExperienceFlags', 'Ignore the Album switch', '!arguments.contains("-noAlbum")', 'true', 'testAllFeaturesOptOutSeparately'),
    ('flow/ExperienceFlags', 'Ignore the Chains switch', '!arguments.contains("-noChains")', 'true', 'testAllFeaturesOptOutSeparately'),
    ('flow/ExperienceFlags', 'Ignore the Story switch', '!arguments.contains("-noStory")', 'true', 'testAllFeaturesOptOutSeparately'),
    ('flow/ExperienceFlags', 'Ignore the Juice switch', '!arguments.contains("-noJuice")', 'true', 'testAllFeaturesOptOutSeparately'),
    ('flow/ExperienceFlags', 'Ignore the Surprises switch', '!arguments.contains("-noSurprises")', 'true', 'testAllFeaturesOptOutSeparately'),
    ('flow/ExperienceFlags', 'Ignore the Lessons switch', '!arguments.contains("-noLessons")', 'true', 'testAllFeaturesOptOutSeparately'),
    ('flow/ExperienceFlags', 'Ignore the Completion switch', '!arguments.contains("-noCompletion")', 'true', 'testAllFeaturesOptOutSeparately'),
    ('flow/StoryBook', 'Shorten surprise lead', 'returnTick - Ride.telegraphTicks', 'returnTick - Ride.telegraphTicks - 1', 'testINV94OnlyCampaignSurprisesWithLeadAndAffordableSolution'),
    ('flow/StoryBook', 'Start surprise on first bus', '(9...48).contains(stage.id)', '(1...48).contains(stage.id)', 'testINV94OnlyCampaignSurprisesWithLeadAndAffordableSolution'),
    ('flow/StoryBook', 'Ignore first exchange', 'room.metrics.committed > 0', 'room.metrics.committed > 1', 'testINV98SkippingCannotLoseAnAward'),
    ('flow/StoryBook', 'Repeat stamps', '!stamps.contains(beat)', 'true', 'testINV98SkippingCannotLoseAnAward'),
    ('Commit', 'Choose the furthest empty seat', '(distance($0), $0.raw) < (distance($1), $1.raw)', '(distance($0), $0.raw) > (distance($1), $1.raw)', 'testINV83ReturnChoosesClosestEmptySlot'),
    ('Commit', 'Return without boarding', 'locations[rider.rawValue] = .waiting', 'locations[rider.rawValue] = .departed', 'testINV83ReturnChoosesClosestEmptySlot'),
    ('FloorPlan', 'Shift slots right', 'x: point.x - pitch / 2', 'x: point.x + pitch / 2', 'testINV81DistinctSeatInventory'),
    ('flow/LandingFeel', 'Cancel the wrong drop', 'target == origin ? .cancel : .land(target)', 'target != origin ? .cancel : .land(target)', 'testINV82EveryReleaseHasOneResult'),
    ('flow/LandingFeel', 'Lose outside cue', 'self = .outside; return', 'self = .cancel; return', 'testINV82EveryReleaseHasOneResult'),
    ('flow/LandingFeel', 'Delay demo by a tick', 'idle >= 4 * Ride.hz', 'idle > 4 * Ride.hz', 'testINV90FirstAppearanceAndIdleBoundary'),
    ('flow/LandingFeel', 'Skip pending glyphs', 'let ready = pending', 'let ready = [Example]()', 'testINV90FirstAppearanceAndIdleBoundary'),
    ('flow/LandingFeel', 'Repeat first lesson', 'seen.insert(example.glyph).inserted', 'true', 'testINV90FirstAppearanceAndIdleBoundary'),
    ('flow/LandingFeel', 'Deliver late stamp', 'let stampMS = 0', 'let stampMS = 101', 'testINV92And93OnlyCommitsCanCascade'),
    ('flow/LandingFeel', 'Disable every chain', 'joined.count >= 2', 'joined.count >= 200', 'testINV92And93OnlyCommitsCanCascade'),
    ('flow/LandingFeel', 'Ignore chain preference', 'chains && next.stage.id > 4', 'next.stage.id > 4', 'testINV92And93OnlyCommitsCanCascade'),
    ('flow/LandingFeel', 'Fire a spark without a chain', 'chain.count >= 3', 'chain.count >= 0', 'testINV92And93OnlyCommitsCanCascade'),
]


def altered(original, old, new):
    # Ignore indentation, line wrapping and spaces around punctuation, preserving operator order.
    tokens = re.findall(r'\w+|[^\w\s]', old)
    pattern = r'\s*'.join(re.escape(part) for part in tokens)
    rewritten, count = re.subn(pattern, lambda _: new, original)
    if count != 1 or rewritten == original:
        raise ValueError(f"Expected one match for {old!r}, found {count}")
    return rewritten


def source_file(base, module):
    path = Path(module + ".swift")
    return base / path if path.parent != Path(".") else base / "core" / path


def test(directory, selection):
    command = ["swift", "test", "-j", "2", "--filter", selection]
    run = subprocess.run(command, cwd=directory, text=True, stdout=subprocess.PIPE,
                         stderr=subprocess.STDOUT, env={**os.environ, "DEEP": "0"}, timeout=600)
    return run.returncode, run.stdout


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--report", default=REPORT, type=Path, help="Markdown report destination")
    parser.add_argument("--preflight", action="store_true",
                        help="Check that each edit applies to exactly one site, without scoring")
    args = parser.parse_args()
    if args.preflight:
        failures = []
        for module, description, old, new, _ in EDITS:
            try:
                altered(source_file(ROOT, module).read_text(encoding="utf-8"), old, new)
            except (OSError, ValueError) as exc:
                failures.append(f"{module} · {description} · {exc}")
        if failures:
            sys.exit("\n".join(failures))
        print(f"Preflight matched {len(EDITS)} source edits. No tests run.")
        return
    compiler = subprocess.check_output(["swift", "--version"], text=True).strip().splitlines()
    outcomes = []
    with tempfile.TemporaryDirectory(prefix="seat-mutate-") as tmp:
        base = Path(tmp)
        (base / "Package.swift").write_text(PACKAGE, encoding="utf-8")
        for folder in ("core", "stageio", "flow", "tests", "content", "replays/golden", "replays/seeds", "tuning", "swarm/Personas"):
            shutil.copytree(ROOT / folder, base / folder)
        methods = sorted(set(item[-1] for item in EDITS))
        rc, log = test(base, "|".join(methods))
        if rc or any(not re.search(r"Test Case .*" + method + r".* passed", log) for method in methods):
            sys.exit("Unmodified baseline failed or omitted a targeted test.\n" + log[-6000:])
        print(f"Baseline passed all {len(methods)} targeted XCTest methods.", flush=True)
        for module, description, old, new, method in EDITS:
            source = source_file(base, module)
            original = source.read_text(encoding="utf-8")
            try:
                source.write_text(altered(original, old, new), encoding="utf-8")
                rc, log = test(base, method)
                # An actual failure of the designated test is required. Build failures,
                # empty selections, tool errors, timeouts and crashes never earn credit.
                if (rc == 1 and re.search(r"Test Case .*" + method + r".* failed", log)
                        and "Build complete!" in log and "exited with unexpected signal" not in log):
                    result = "Killed"
                elif rc == 0 and re.search(r"Test Case .*" + method + r".* passed", log):
                    result = "Survived"
                else:
                    result = "Error"
                    print(log[-2800:], file=sys.stderr)
            except (ValueError, subprocess.TimeoutExpired) as exc:
                result = "Error"
                print(exc, file=sys.stderr)
            finally:
                source.write_text(original, encoding="utf-8")
            outcomes.append(result)
            print(f"{module} · {description} · {result}", flush=True)

    killed = outcomes.count("Killed")
    total = len(EDITS)
    score = 100 * killed / total
    passed = total >= 100 and "Error" not in outcomes and score >= MINIMUM
    summary = (f"{killed} of {total} changes detected ({score:.1f}%). "
               f"{outcomes.count('Survived')} survived. {outcomes.count('Error')} errors.")
    rows = [
        "# Targeted mutation results", "",
        f"**N2 {'passed' if passed else 'failed'}.** {summary} The minimum is {MINIMUM}% with no errors.", "",
        f"Toolchain · {' · '.join(compiler)}", "",
        f"The unmodified baseline passed all {len(methods)} selected XCTest methods. Each trial changes "
        "one expression in a temporary package. A kill requires a successful build followed by a failure "
        "of the named test. Tool failures and timeouts receive no credit.", "",
        "This measures detection of the listed hand-selected edits. It does not measure all possible "
        "mutations, line coverage, rendering or device behavior. Run `make mutate` to repeat.", "",
        "| Source | Change | XCTest method | Result |", "| --- | --- | --- | --- |"
    ]
    for (module, description, _, _, method), result in zip(EDITS, outcomes):
        rows.append(f"| `{module}.swift` | {description} | `{method}` | {result} |")
    args.report.parent.mkdir(parents=True, exist_ok=True)
    args.report.write_text("\n".join(rows) + "\n", encoding="utf-8")
    print(summary)
    if not passed:
        sys.exit(1)


if __name__ == "__main__":
    main()
