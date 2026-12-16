#!/usr/bin/env python3
"""Validate the shipped campaign and, optionally, a fresh 500-bot stage report."""
import argparse
import bisect
import json
import re
from pathlib import Path
from statistics import median

ROOT = Path(__file__).resolve().parents[1]
LESSONS = "teach teach twist twist combine combine challenge finale".split()
CUES = set("landmark tunnel glare band construction horn bakery fishmarket flowers".split())
BANDS = (
    # First ID, opening min/max, waves min/max, content min/max, greedy min, random gap.
    # With four timed exchanges per minute, the same minimum-swap
    # reaction model yields 80–82% on the bus. Keep the greedy floor.
    (1, 1, 3, 0, 4, 80, 92, 70, 25),
    (9, 2, 4, 3, 6, 80, 88, 62, 25),
    (25, 3, 5, 4, 7, 76, 85, 55, 20),
    (41, 4, 6, 5, 8, 72, 82, 50, 20),
)


def draws(seed):
    """Independent PCG draws for the minimum-swap persona's reaction delays."""
    mask = (1 << 64) - 1
    value = ((seed ^ 0xB055A57A) + 0x853C49E6748FEA9B) & mask
    while True:
        value = (value * 6364136223846793005 + 1442695040888963407) & mask
        x = (((value >> 18) ^ value) >> 27) & 0xFFFFFFFF
        r = value >> 59
        yield ((x >> r) | (x << ((-r) & 31))) & 0xFFFFFFFF


def loss(moves, seed, animation):
    # The first interval begins at tick one. A later interval includes the
    # disruption tick itself. Each drop also consumes a follow-up delay.
    random = draws(seed)
    unhappy = 0
    for index, count in enumerate(moves):
        wait = 60 + next(random) % 121 if index else 89 + next(random) % 91
        if count:
            unhappy += wait + animation
            for move in range(count):
                delay = 150 + next(random) % 121
                if move + 1 < count:
                    unhappy += delay
    return unhappy


def check_report(path):
    rows, rates = {}, {}
    for line in path.read_text(encoding="utf-8").splitlines():
        if re.match(r"^\| \d+ · \w+ \| On \| \d+[.]\d+ s \|", line):
            pace = [x.strip() for x in line.strip("|").split("|")]
            rates[int(pace[0].split()[0])] = float(pace[6])
        if not re.match(r"^\| \d+ · \w+ \| On \| \d+ \|", line):
            continue
        cols = [x.strip() for x in line.strip("|").split("|")]
        if len(cols) == 9:
            rows[int(cols[0].split()[0])] = cols
    assert sorted(rows) == list(range(1, 49)), "Expected 48 guarded stage swarm summary rows"
    assert sorted(rates) == sorted(rows), "Expected 48 guarded min-swap pace measurements"
    return {sid: (cols, rates[sid]) for sid, cols in rows.items()}


def verify(report):
    stages = sorted(
        (json.loads(p.read_text(encoding="utf-8")) for p in (ROOT / "content/stages").rglob("*.json")),
        key=lambda item: item["id"])
    assert [s["id"] for s in stages] == list(range(1, 49))
    used, openings, paced = set(), [], 0
    pars = []
    # All riders learn the basic neighbour sign in the opening exercise.
    taught = {"company"}
    for stage in stages:
        sid, duration = stage["id"], stage["duration"]
        _, low, high, wmin, wmax, near, far, greedy, gap = max(x for x in BANDS if x[0] <= sid)
        assert stage["lesson"] == LESSONS[(sid - 1) % 8], sid
        kinds = {token.rstrip("!").split("(")[0] for who in stage["cast"]
                 for token in stage["rules"][who] + stage["today"][who]}
        kinds = {"near" if name in ("parent", "child") else name for name in kinds}
        assert len(kinds - taught) <= 1, (sid, kinds - taught)
        if sid == 2:
            assert kinds - taught == {"avoid"}
            assert len(stage["timeline"]) == 1 and not stage["events"]
        if sid == 3:
            assert len({e["at"] for e in stage["timeline"] + stage["events"]}) == 2
        taught.update(kinds)
        for entry in stage["timeline"] + stage["events"]:
            used.add(entry["cue"])
        times = sorted(set(x["at"] for x in stage["timeline"] + stage["events"]))
        witness = ROOT / f"replays/golden/stages/{sid:02}.json"
        replay = json.loads(witness.read_text(encoding="utf-8"))
        assert replay["stageId"] == sid and replay["ticks"] == duration, sid
        moves = [0] * len(times)
        for command in replay["inputs"]:
            assert "drop" in command["event"], sid
            moves[bisect.bisect_right(times, command["tick"]) - 1] += 1
        assert low <= moves[0] <= high and wmin <= len(times) - 1 <= wmax, (sid, moves)
        if openings:
            assert moves[0] <= openings[-1] + 2, sid
            if len(openings) % 8 == 0:
                assert moves[0] <= median(openings[-8:]), (sid, openings[-8:])
        openings.append(moves[0])
        # A static stop finishes after its last solve plus a 5-second settle.
        # D27 doubles the grace cap for new players, without inserting a
        # minute of waiting or inflating the measured in-room move rate.
        pace_duration = duration
        if sid == 2:
            assert duration >= 3600
            solved = [loss(moves, seed, replay["tuning"]["animTicks"]) + 300
                      for seed in range(227, 277)]
            pace_duration = median(solved)
        on_pace = 4 * pace_duration <= 3600 * sum(moves) <= 12 * pace_duration
        if stage["venue"] == "bus" and not stage.get("tutorial"):
            assert on_pace, ("bus pace", sid, sum(moves), duration)
        paced += on_pace
        losses = [loss(moves, seed, replay["tuning"]["animTicks"]) for seed in range(227, 277)]
        expected = 100 * (duration - median(losses)) / duration
        if sid == 1:
            # Grade the actual four-second tutorial settle. Waiting for the
            # full cap in a one-swap puzzle would give an unreachable target.
            assert stage.get("tutorial") and sum(moves) == 1
            seat = replay["inputs"][0]["event"]["drop"]
            assert {seat["_0"], stage["initial"][seat["_1"]["raw"]]} == {1, 5}
            gold = int(median(24000 / (240 + t) for t in losses))
        else:
            assert not stage.get("tutorial") and near <= expected <= far, (sid, expected)
            gold = int(expected)
        # Percentage targets remain solely for old result records. The
        # campaign's human timing bands have an independent provenance check.
        authored = stage["lanterns"]
        assert authored["moves"] == sum(moves), (sid, authored["moves"], sum(moves))
        assert authored["silver"] == authored["gold"] - 5
        # INV-60 supersedes INV-52. Use integer arithmetic on both sides
        # of the 1.5 ratio and include the very first campaign edge.
        par = sum(moves)
        if pars:
            assert 2 * par <= max(3 * pars[-1], 2 * pars[-1] + 4), (sid, pars[-1], par)
        pars.append(par)
        if report:
            cols, measured_rate = report[sid]
            expected_rate = 3600 * sum(moves) / duration
            assert abs(measured_rate - expected_rate) < 0.006, (sid, measured_rate, expected_rate)
            random, informed, minimum = map(float, cols[3:6])
            assert int(cols[2]) * 60 == duration and abs(minimum - expected) < 0.006, (sid, cols)
            assert informed >= greedy and informed - random >= gap, (sid, cols)
    assert pars[:8] == [1, 2, 3, 5, 6, 7, 8, 10], pars[:8]
    assert paced == 47, paced
    assert used == CUES, used ^ CUES
    art = (ROOT / "app/Render/Gameplay/ScenicArt.swift").read_text(encoding="utf-8")
    binding = art.split("func binding(_ cue: WorldCue", 1)[1].split("\n    }", 1)[0]
    for cue in used:
        assert re.search(r"case\s+\." + cue + r"\s*:", binding), f"INV-38 missing image for {cue}"
        audio = ROOT / f"app/Assets/Sound/Drive/cue-{cue}.m4a"
        assert b"ftyp" in audio.read_bytes()[:32], f"INV-38 missing audio for {cue}"
    print(f"48 lesson sequences and lantern targets checked. {paced}/48 in pacing range. "
          f"{len(used)} cue bindings. "
          + ("Checked guarded swarm medians." if report else "Bot timing projected from replay routes."))


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--swarm", type=Path, help="Fresh stage report from make swarm STAGES=all BOTS=500")
    args = parser.parse_args()
    verify(check_report(args.swarm) if args.swarm else None)
