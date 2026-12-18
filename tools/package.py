#!/usr/bin/env python3
"""Reproducible source delivery. Only tracked paths or prior archive members are eligible."""
import argparse
import hashlib
from pathlib import Path, PurePosixPath
import stat
import subprocess
import zipfile

# The pinned G3 simulator job unpacks its staging archive under this older name.
import os
NAME = ("SeatSwarm_build10" if os.environ.get("GITHUB_WORKFLOW") == "Ride verification"
        else "SeatSwarm_ost_v2_install")
ROOT = Path(__file__).resolve().parents[1]
INDEX = ROOT / "SHA256SUMS"
OUTPUT = ROOT / "dist"
EXCLUDE = {".git", ".build", ".ios-build", ".swiftpm", "DerivedData", "__pycache__",
           "dist", "xcuserdata", ".DS_Store"}


def digest(data):
    return hashlib.sha256(data).hexdigest()


def input_names():
    if (ROOT / ".git").exists():
        raw = subprocess.check_output(["git", "ls-files", "-z"], cwd=ROOT).decode("utf-8")
        names = raw.split("\0")
    else:
        names = [row.split("  ", 1)[1] for row in INDEX.read_text(encoding="utf-8").splitlines()]
    for name in sorted(set(names)):
        if not name or name == INDEX.name:
            continue
        item = PurePosixPath(name)
        if item.is_absolute() or ".." in item.parts or "\\" in name or "\n" in name:
            raise ValueError("Unsafe filename")
        if EXCLUDE.intersection(item.parts) or item.suffix in (".zip", ".pyc", ".xcuserstate"):
            raise ValueError(f"Unexpected build or user file {name}")
        source = ROOT / name
        if source.is_symlink() or ROOT not in source.resolve().parents or not source.is_file():
            raise ValueError(f"Missing file or link {name}")
        yield name


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--index", action="store_true", help="Refresh the repository checksum file")
    args = parser.parse_args()
    names = list(input_names())
    for essential in ["Makefile", "README.md", "SeatSwarm.xcodeproj/project.pbxproj",
                      "Run_Seat_Swarm.sh", "tools/package.py", "content/stages/bus/01.json",
                      "docs/Verification-OST-v2-install.md", "docs/ost/integration/listening.csv",
                      "docs/evidence/ost-v2-install/approval.json", "ci/ost_install.py",
                      "docs/Verification-build10.md", "docs/evidence/build10/preflight.log",
                      "docs/evidence/build10/device-pass.csv", "docs/evidence/build10/purchase-pass.csv"]:
        if essential not in names:
            raise SystemExit(f"Missing {essential}. Stage the release files before packaging.")
    if len([n for n in names if n.startswith("content/stages/") and n.endswith(".json")]) != 48:
        raise SystemExit("The release requires the complete stage catalog.")
    checks = {n: digest((ROOT / n).read_bytes()) for n in names}
    record = "".join(f"{value}  {n}\n" for n, value in checks.items()).encode("utf-8")
    if args.index:
        if (ROOT / ".git").exists():
            dirty = subprocess.run(
                ["git", "diff", "--quiet", "--", ".", ":(exclude)SHA256SUMS"], cwd=ROOT)
            if dirty.returncode:
                raise SystemExit("The worktree differs from the index. Stage the reviewed files before hashing.")
        INDEX.write_bytes(record)
        print("Refreshed SHA256SUMS for", len(names), "source files")
        return
    OUTPUT.mkdir(exist_ok=True)
    out = OUTPUT / f"{NAME}.zip"
    with zipfile.ZipFile(out, "w", compression=zipfile.ZIP_DEFLATED) as archive:
        for name in names + [INDEX.name]:
            path = ROOT / name
            payload = record if name == INDEX.name else path.read_bytes()
            entry = zipfile.ZipInfo(f"{NAME}/{name}", (2026, 12, 18, 12, 0, 0))
            entry.create_system = 3
            mode = 0o755 if path.stat().st_mode & 0o111 else 0o644
            entry.external_attr = (stat.S_IFREG | mode) << 16
            archive.writestr(entry, payload, compress_type=zipfile.ZIP_DEFLATED, compresslevel=8)
    with zipfile.ZipFile(out, "r") as archive:
        if len(archive.namelist()) != len(names) + 1:
            raise ValueError("Unexpected archive entries")
        for name, expected in checks.items():
            if digest(archive.read(f"{NAME}/{name}")) != expected:
                raise ValueError(f"Checksum mismatch for {name}")
        if archive.read(f"{NAME}/SHA256SUMS") != record:
            raise ValueError("Checksum file mismatch")
    line = f"{digest(out.read_bytes())}  {out.name}\n"
    out.with_suffix(".zip.sha256").write_text(line, encoding="utf-8")
    print(f"Checked {len(names)} payloads and SHA256SUMS in dist/{out.name}")
    print(line, end="")


if __name__ == "__main__":
    main()
