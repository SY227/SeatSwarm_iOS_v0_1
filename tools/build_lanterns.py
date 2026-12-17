#!/usr/bin/env python3
"""INV-84 / L7. Regenerate every timer only from the recorded 200 paired trials.

Run `swift run -c release SeatSwarm --personas` before intentionally writing
bands, then `python3 tools/build_lanterns.py --write`. Deep CI recomputes the
entire input CSV with the native Swift engine. This independent check is fast.
"""
import argparse
import csv
import hashlib
import json
import io
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SAMPLES = ROOT / "swarm/reports/lantern-samples.csv"


def percentile(values, pct, cap):
    times = sorted(t if t > 0 else cap for t in values)
    return times[(len(times) * pct - 1) // 100]


def thresholds(stage, rows, *, original=False):
    cap = stage["duration"]
    human = [r["human"] for r in rows]
    novice = [r["novice"] for r in rows]
    assert all(t == -1 or 0 < t <= cap for t in human + novice)
    early = stage["venue"] == "bus"
    gold = min(cap - 1, max(percentile(human, 50 if early else 35, cap), percentile(novice, 98, cap)))
    silver = min(cap, max(1200, gold + 1, percentile(human, 90, cap)))
    if not original:
        # A wave can make many riders happy on a single tick. Choose whichever
        # side of that tie puts the inclusive gold rate nearest the median.
        pivot = percentile(human, 50, cap)
        before = sum(0 < t < pivot for t in human)
        through = sum(0 < t <= pivot for t in human)
        if before + through > len(human):
            pivot -= 1
        gold = min(cap - 1, max(pivot, percentile(novice, 98, cap)))
        silver = min(cap, max(1200, gold + 1, percentile(human, 95, cap)))
    # Hash the ordered primary observations, mechanics, and derived values.
    # Cosmetic prose and legacy compatibility fields do not determine a clock.
    bar = {"bronze": "complete", "gold": {"ticks": gold}, "silver": {"ticks": silver}}
    mechanics = {key: stage[key] for key in (
        "id", "venue", "duration", "rules", "cast", "initial", "graph", "events", "timeline", "twists"
    )}
    mechanics["today"] = stage.get("today")
    payload = json.dumps([mechanics, rows, bar], sort_keys=True, separators=(",", ":"))
    source = "human-persona@" + hashlib.sha256(payload.encode()).hexdigest()
    return bar, source


def verify(write=False):
    with SAMPLES.open(encoding="utf-8", newline="") as source:
        samples = [{k: int(v) for k, v in row.items()} for row in csv.DictReader(source)]
    assert len(samples) == 48 * 200, "Expected 200 native human and novice pairs per room"
    fit = io.StringIO()
    output = csv.writer(fit, lineterminator="\n")
    output.writerow(["stop", "before_gold_ticks", "before_silver_ticks", "gold_ticks",
                     "silver_ticks", "competent_gold_A", "competent_silver_or_better_A",
                     "novice_gold_A", "pairs", "source_A"])
    totals = [0] * 200
    missed = []
    changes = []
    for path in sorted((ROOT/"content/stages").glob("*/*.json"), key=lambda p: json.loads(p.read_text())["id"]):
        stage = json.loads(path.read_text())
        sid = stage["id"]
        rows = samples[(sid - 1) * 200:sid * 200]
        assert all(r["stop"] == sid and r["seed"] == i+227 and
                   0 <= r["undos"] <= r["misses"] <= r["attempts"] for i, r in enumerate(rows)), sid
        bar, source = thresholds(stage, rows)
        gold, silver = bar["gold"]["ticks"], bar["silver"]["ticks"]
        if sid == 2:
            assert stage["duration"] >= 3600 and silver >= 1200
        sg = gg = ng = 0
        for j, row in enumerate(rows):
            first = row["human"]
            reached = 0 < first <= silver
            bright = 0 < first <= gold
            sg += reached
            gg += bright
            ng += 0 < row["novice"] <= gold
            totals[j] += 1 + reached + bright
        if sg < 160 or gg < (80 if sid <= 8 else 50) or ng < 190:
            missed.append((sid, sg, gg, ng))
        current = stage["lanterns"]
        # Preserve the authored parent source byte-for-byte. It identifies
        # the original mechanics and paired observations. The new hash binds
        # those very same measurements to the retuned bar in the fit sheet.
        prior, prior_source = thresholds(stage, rows, original=True)
        assert current.get("source") == prior_source, ("Changed calibration data or parent source", sid)
        output.writerow([sid, prior["gold"]["ticks"], prior["silver"]["ticks"],
                         gold, silver, gg, sg, ng, len(rows), source])
        # D73 annotates a measured cutoff, without changing clocks or the
        # Build 8 fit hash. Keep the declaration when rebuilding the bands.
        live = current.get("bar", {})
        if "gate" in live:
            gate = live["gate"]
            assert isinstance(gate, dict) and set(gate) == {"event"}, ("Bad gate", sid)
            event = gate["event"]
            assert isinstance(event, dict) and set(event) == {"tick"}, ("Bad boundary", sid)
            tick = event["tick"]
            assert type(tick) is int and tick in {e["at"] for e in stage["events"] + stage["timeline"]}
            assert min(abs(tick - gold), abs(tick - silver)) <= 1, ("Unrelated gate", sid)
            bar["gate"] = gate
        if write:
            current.update(bar=bar)
            changes.append((path, stage))
        else:
            assert current.get("bar") == bar, (
                "Stale or hand-typed lanterns", sid)
    assert not missed, ("INV-84 failures (stop, human silver, gold, novice gold)", missed)
    bright = sum(v >= 100 for v in totals)
    assert bright >= 100, bright
    report = ROOT / "docs/evidence/build8/lantern-fit.csv"
    if write:
        report.write_text(fit.getvalue(), encoding="utf-8")
    else:
        assert report.read_bytes() == fit.getvalue().encode(), "Stale Build 8 fit provenance"
    for path, stage in changes:
        path.write_text(json.dumps(stage, ensure_ascii=False, indent=2) + "\n")
    print(f"L7 checked 48 native lantern bands. Lantern Night in {bright}/200 first attempts.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--write", action="store_true", help="Update stage clocks after a fresh persona run")
    verify(parser.parse_args().write)
