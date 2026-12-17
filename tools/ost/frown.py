"""D38. Replay three isolated reaction edits, without writing to the game.

Run python3 -B tools/ost/frown.py from a checkout or extracted archive.
Only --record writes a file, the experimental metrics CSV. The LT-2 decision
is separate from these sample measurements and software gain calculations.
"""
from pathlib import Path
import argparse
import csv
import hashlib
import io
import json
import math
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import wave

ROOT = Path(__file__).resolve().parents[2]
EVIDENCE = ROOT / "docs/evidence/ost-v2/frown"
AUDITION = ROOT / "docs/ost/audition"
GENERATOR = "tools/audio/seat_cues.py"
PLAYER = "app/Audio/BusAudio.swift"
CLIP = "app/Assets/Sound/Six/hmm.wav"
BASE = "d13e58f926c5a9130b6aef7c5b00e83f0f9124fd"
TREE = "d0ea05d57a5f611fd9d44752b4f77a7597346e80"
ARCHIVE = "a092e33ba156ec45e1ab6aad4fcdfc3b9ddbdeebc4f538513a8e64ab638476a2"


def require(ok, message):
    if not ok:
        raise ValueError(message)


def git_id(kind, data):
    return hashlib.sha1(f"{kind} {len(data)}\0".encode() + data).hexdigest()


def tree_id(trees, changes, folder=""):
    """Only changed directories need their Git entries in the receipt."""
    body = bytearray()
    for mode, old, name in trees[folder]:
        path = f"{folder}/{name}" if folder else name
        value = tree_id(trees, changes, path) if path in trees else changes.get(path, old)
        body += f"{mode} {name}\0".encode() + bytes.fromhex(value)
    return git_id("tree", body)


def check_revision(row, key, tree, parent):
    data = row["body" if key == "commit" else "undo"]
    require(data.startswith(f"tree {tree}\nparent {parent}\n"), f"Wrong {key} tree or parent")
    require(git_id("commit", data.encode()) == row[key], f"Invalid {key} object")


def file_stats(path):
    log = subprocess.run(
        ["ffmpeg", "-nostdin", "-hide_banner", "-i", str(path),
         "-af", "astats", "-f", "null", "-"], check=True,
        capture_output=True, text=True).stderr
    return tuple(float(re.findall(rf"{label} level dB: ([-.\d]+)", log)[-1])
                 for label in ("RMS", "Peak"))


def read_clip(path):
    with wave.open(str(path), "rb") as f:
        size = f.getnframes()
        require((f.getframerate(), f.getsampwidth(), f.getnchannels()) == (24000, 2, 1),
                "D38 requires the original mono 24 kHz PCM format")
        return struct.unpack(f"<{size}h", f.readframes(size))


def fundamentals(data):
    # Choose non-overlapping 80 ms windows within the two notes. Search
    # fundamentals only. These estimates do not substitute for listening.
    estimates = []
    for offset in (0.022, 0.170):
        start = round(24000 * offset)
        section = data[start:start + 1920]
        def power(hz):
            factor = math.tau * hz / 24000
            r = i = 0.0
            for j, sample in enumerate(section):
                r += sample * math.cos(factor * j)
                i += sample * math.sin(factor * j)
            return r * r + i * i
        estimates.append(max(range(155, 290), key=power))
    return estimates


def fingerprint(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--record", action="store_true", help="rewrite the measurement table")
    args = parser.parse_args()
    rec = json.loads((EVIDENCE / "native.json").read_text())
    require(rec["base"] == BASE and rec["tree"] == TREE and
            tree_id(rec["trees"], {}) == TREE, "Unexpected D38 study base")
    require(rec["remaining"] == ["audition/D38-A"], "Trial branch list differs")
    chain = (ROOT / CLIP).with_name("chain3.wav")
    chain_rms, _ = file_stats(chain)
    stamp_rms, _ = file_stats(ROOT / "app/Assets/Sound/stamp.wav")
    require(fingerprint(AUDITION / "hmm.wav") == ARCHIVE, "Invalid audition WAV")
    rows = []
    for option in ("original", "A", "B", "C"):
        with tempfile.TemporaryDirectory(prefix="seat-d38-") as tmp:
            work = Path(tmp)
            render = work / CLIP
            for path in (PLAYER, GENERATOR):
                (work / path).parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(ROOT / path, work / path)
            if "2688 if wooden" in (work / GENERATOR).read_text():
                subprocess.run(["git", "apply", "-R", str(AUDITION / "A.patch")],
                               cwd=work, check=True)
            if option != "original":
                patch = (AUDITION if option == "A" else EVIDENCE) / f"{option}.patch"
                subprocess.run(["git", "apply", str(patch)], cwd=work, check=True)
            subprocess.run([sys.executable, "-B", GENERATOR], cwd=work, check=True)
            digests = {path: git_id("blob", (work / path).read_bytes())
                       for path in (GENERATOR, PLAYER, CLIP)}
            revised = tree_id(rec["trees"], digests)
            if option == "original":
                require(revised == TREE, "Original experiment inputs differ from Build 6")
            else:
                receipt = rec["branches"][option]
                check_revision(receipt, "commit", revised, BASE)
                if option != "A":
                    check_revision(receipt, "revert", TREE, receipt["commit"])
            gain = 1.0
            if option == "B":
                # The B Swift source was staged. Its gain is evaluated numerically.
                gain = float(re.search(r'if name == "hmm" \{ effect.volume = ([0-9.]+) \}',
                                       (work / PLAYER).read_text())[1])
            rms, peak = file_stats(render)
            modeled = rms + 20 * math.log10(gain)
            data = read_clip(render)
            hz = fundamentals(data)
            require(abs(hz[0] - 247) <= 7 and abs(hz[1] - 196) <= 6, "B3 G3 shape lost")
            if option == "original":
                original = data
            if option == "A":
                require(fingerprint(render) == ARCHIVE, "Patch does not regenerate audition WAV")
                require(stamp_rms < rms <= chain_rms + 20 * math.log10(.8), "Wrong A level")
                require(len(original) == len(data) == 6744, "A altered the timing")
                error = max(abs(x - .24 * y) for x, y in zip(data, original))
                require(error < 1, "A altered the waveform beyond quantization")
            rows.append([option, f"{len(data) / 24000:.3f}", *hz, f"{rms:.3f}",
                         f"{peak:.3f}", f"{gain:.2f}", f"{modeled:.3f}",
                         "PASS" if rms <= chain_rms else "FAIL", fingerprint(render)])
    table = io.StringIO()
    writer = csv.writer(table, lineterminator="\n")
    writer.writerow(["trial", "duration_s", "first_hz", "second_hz", "file_rms_dbfs",
                     "sample_peak_dbfs", "gain", "modeled_rms_dbfs", "file_rule", "sha256"])
    writer.writerows(rows)
    log = EVIDENCE / "variants.csv"
    if args.record:
        log.write_text(table.getvalue(), encoding="utf-8")
    require(log.read_text(encoding="utf-8") == table.getvalue(), "Stale D38 measurement table")
    print(f"D38 replay verified. Chain 3 {chain_rms:.3f} and stamp {stamp_rms:.3f} dBFS RMS.")
    print(f"Isolated A {rows[1][4]} dBFS RMS. LT-2 requires device listening before release.")


if __name__ == "__main__":
    main()
