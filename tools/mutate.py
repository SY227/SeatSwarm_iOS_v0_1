#!/usr/bin/env python3
"""N2. Mutate a private copy of SeatCore, then run the existing targeted XCTest for each edit."""
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
REPORT = ROOT / "swarm/reports/mutations.md"
MINIMUM = 80
# The temporary package deliberately excludes the app, bots, CLI and generated build products.
PACKAGE = """// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "MutationSuite", targets: [
    .target(name: "SeatCore", path: "core", exclude: ["Venues"]),
    .testTarget(name: "SeatCoreTests", dependencies: ["SeatCore"], path: "tests")
])
"""
EVALUATE = "testPureEvaluationAndProjection"
GUARD = "testPreviewAndCommitAgreeWithBothPartsOfTheGuard"
RETURN = "testAReservedSeatSurvivesArrivalPreviewAndUndo"
MALFORMED = "testTruncationAndMalformedRecords"
# Each tuple identifies a unique token sequence, its replacement and the test expected to fail.
EDITS = [
    ("Evaluate", "Keep direct sunlight under the stop canopy", "if let lit = litWindow",
     "if let lit = sun", "testStopRelaxesWindowAndInterruptsCatBeforeCommit"),
    ("Evaluate", "Ignore one-sided scents", "left != .skunk && right != .skunk",
     "left != .skunk || right != .skunk", EVALUATE),
    ("Evaluate", "Shorten the chatter radius", "abs(q.column - p.column) > 2",
     "abs(q.column - p.column) >= 2", EVALUATE),
    ("Evaluate", "Check the wrong sightline", "SeatID(p.raw - 5)", "SeatID(p.raw - 4)", EVALUATE),
    ("Evaluate", "Require the same duck on both sides", "left == other || right == other",
     "left == other && right == other", EVALUATE),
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
    ("Step", "Process transit one tick late", "tick >= stop.at && stop.change.isTransit",
     "tick > stop.at && stop.change.isTransit", RETURN),
    ("Step", "Ignore a swap at the change tick", "if !blocked { apply(stop.change)",
     "if !blocked || tick == stop.at { apply(stop.change)", "testChangesDoNotLeaveAffectedPassengerInFlight"),
    ("Replay", "Accept a future version", "version == 1", "version >= 1", MALFORMED),
    ("Replay", "Accept other venues", 'venueId == "bus"', "!venueId.isEmpty", MALFORMED),
    ("Replay", "Accept out-of-order inputs", "command.tick >= last", "command.tick >= 1", MALFORMED),
    ("Replay", "Replay inputs one tick late", "inputs[index].tick == s.tick + 1",
     "inputs[index].tick == s.tick", "testReplayMatchesLiveEveryTick"),
]


def altered(original, old, new):
    # Ignore indentation, line wrapping and spaces around punctuation, preserving operator order.
    tokens = re.findall(r'\w+|[^\w\s]', old)
    pattern = r'\s*'.join(re.escape(part) for part in tokens)
    rewritten, count = re.subn(pattern, lambda _: new, original)
    if count != 1 or rewritten == original:
        raise ValueError(f"Expected one match for {old!r}, found {count}")
    return rewritten


def test(directory, selection):
    command = ["swift", "test", "-j", "2", "--filter", selection]
    run = subprocess.run(command, cwd=directory, text=True, stdout=subprocess.PIPE,
                         stderr=subprocess.STDOUT, env={**os.environ, "DEEP": "0"}, timeout=180)
    return run.returncode, run.stdout


def main():
    compiler = subprocess.check_output(["swift", "--version"], text=True).strip().splitlines()
    outcomes = []
    with tempfile.TemporaryDirectory(prefix="seat-mutate-") as tmp:
        base = Path(tmp)
        (base / "Package.swift").write_text(PACKAGE, encoding="utf-8")
        for folder in ("core", "tests"):
            shutil.copytree(ROOT / folder, base / folder)
        methods = sorted(set(item[-1] for item in EDITS))
        rc, log = test(base, "|".join(methods))
        if rc or any(not re.search(r"Test Case .*" + method + r".* passed", log) for method in methods):
            sys.exit("Unmodified baseline failed or omitted a targeted test.\n" + log[-6000:])
        print(f"Baseline passed all {len(methods)} targeted XCTest methods.", flush=True)
        for module, description, old, new, method in EDITS:
            source = base / "core" / (module + ".swift")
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
    passed = "Error" not in outcomes and score >= MINIMUM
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
    REPORT.parent.mkdir(parents=True, exist_ok=True)
    REPORT.write_text("\n".join(rows) + "\n", encoding="utf-8")
    print(summary)
    if not passed:
        sys.exit(1)


if __name__ == "__main__":
    main()
