#!/usr/bin/env python3
"""Check the generated app target, its media and the copied stage bundle."""
import argparse
import json
import plistlib
import re
import struct
import wave
from pathlib import Path
from xml.etree import ElementTree as xml

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--bundle", type=Path, help="Also compare the installed content tree with the sources")
bundle = parser.parse_args().bundle
root = Path(__file__).resolve().parents[1]
app = root / "app"
project = root / "SeatSwarm.xcodeproj"
pbx = (project / "project.pbxproj").read_text()
scheme = xml.parse(project / "xcshareddata/xcschemes/SeatSwarm.xcscheme")
assert all(r.get("BlueprintIdentifier") in pbx for r in scheme.iter("BuildableReference"))
assert pbx.count('CURRENT_PROJECT_VERSION = "2";') == 2
assert pbx.count('MARKETING_VERSION = "0.2.0";') == 2


def phase_members(phase):
    """Trace build files to references. A navigator entry alone never compiles."""
    references = dict(re.findall(r'(\w+) = \{isa = PBXFileReference; [^\n]*?path = "([^"]+)"', pbx))
    builds = dict(re.findall(r'(\w+) = \{isa = PBXBuildFile; fileRef = (\w+);', pbx))
    group = next(line for line in pbx.splitlines() if f"isa = PBX{phase}BuildPhase;" in line)
    ids = re.findall(r'[0-9A-F]{24}', group.split("files = (")[1].split(")")[0])
    return [references[builds[uid]] for uid in ids]


sources = [p.name for folder in ("app", "core", "stageio") for p in (root / folder).rglob("*.swift")]
assert sorted(phase_members("Sources")) == sorted(sources), "Regenerate the Xcode project"
assert any((root / "stageio").rglob("*.swift")), "StageIO is missing"
resources = phase_members("Resources")
for name in ("ride.json", "ride.hashes", "bus.json", "default.json", "Assets", "Assets.xcassets",
             "PrivacyInfo.xcprivacy", "content"):
    assert resources.count(name) == 1, f"Missing or duplicate bundled resource: {name}"
assert 'lastKnownFileType = folder; path = "content";' in pbx

stages = sorted((root / "content/stages").rglob("*.json"))
assert stages, "No stage data under content/stages"
for stage in stages:
    assert isinstance(json.loads(stage.read_text(encoding="utf-8")), dict), stage
if bundle is not None:
    for source in (root / "content").rglob("*.json"):
        copied = bundle / source.relative_to(root)
        assert copied.read_bytes() == source.read_bytes(), f"Bundle content mismatch: {source}"
    print(f"Confirmed {len(stages)} bundled stage definitions in {bundle.name}.")

for name in ("Info.plist", "PrivacyInfo.xcprivacy"):
    contents = plistlib.loads((app / name).read_bytes())
    if name == "Info.plist":
        assert "UIApplicationSceneManifest" in contents
        assert set(contents["UISupportedInterfaceOrientations"]) == {
            "UIInterfaceOrientationLandscapeLeft", "UIInterfaceOrientationLandscapeRight"}
    else:
        assert not contents.get("NSPrivacyTracking")


def png(path, width=None, height=None):
    with path.open("rb") as f:
        header = f.read(26)
    assert header[:8] == b"\x89PNG\r\n\x1a\n" and header[12:16] == b"IHDR", path
    size = struct.unpack(">II", header[16:24])
    assert min(size) > 0 and (width is None or size == (width, height)), path
    return header[25]


assets = app / "Assets"
venues = {stage.parent.name for stage in stages}
for venue in sorted(venues):
    exterior = assets / "Venues" / f"{venue}.jpg"
    jpeg = exterior.read_bytes()
    assert jpeg.startswith(b"\xff\xd8\xff") and jpeg.endswith(b"\xff\xd9"), exterior
    if bundle is not None:
        assert (bundle / exterior.relative_to(app)).is_file(), f"Missing exterior for {venue}"
icon = app / "Assets.xcassets/AppIcon.appiconset"
assert png(icon / json.loads((icon / "Contents.json").read_text())["images"][0]["filename"], 1024, 1024) == 2
images = sorted(assets.rglob("*.png"))
for image in images:
    png(image)
png(assets / "Shuttle.png", 1849, 851)
riders = "cat owl parrot skunk bunny duckling parentDuck dog".split()
for rider in riders:
    for pose in (0, 1):
        assert png(assets / "Cast" / f"{rider}{pose}.png", 443, 443) in (4, 6)
sounds = riders + "lift land door happy breeze journey sunshine".split()
for name in sounds:
    with wave.open(str(assets / "Sound" / (name + ".wav")), "rb") as clip:
        assert clip.getnframes() > 0 and clip.getsampwidth() == 2
        if name in ("journey", "sunshine"):
            assert clip.getnframes() == clip.getframerate() * 60 and clip.getnchannels() == 2
print(f"Checked {len(sources)} app sources, {len(stages)} stage files, {len(venues)} venue backdrop{'s' if len(venues) != 1 else ''}, "
      f"{len(images)+1} PNGs and {len(sounds)} PCM files.")
