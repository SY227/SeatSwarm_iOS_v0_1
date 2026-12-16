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
assert pbx.count('CURRENT_PROJECT_VERSION = "3";') == 2
assert pbx.count('MARKETING_VERSION = "0.3.0";') == 2


def phase_members(phase):
    """Trace build files to references. A navigator entry alone never compiles."""
    references = dict(re.findall(r'(\w+) = \{isa = PBXFileReference; [^\n]*?path = "([^"]+)"', pbx))
    builds = dict(re.findall(r'(\w+) = \{isa = PBXBuildFile; fileRef = (\w+);', pbx))
    group = next(line for line in pbx.splitlines() if f"isa = PBX{phase}BuildPhase;" in line)
    ids = re.findall(r'[0-9A-F]{24}', group.split("files = (")[1].split(")")[0])
    return [references[builds[uid]] for uid in ids]


sources = [p.name for folder in ("app", "core", "stageio", "flow") for p in (root / folder).rglob("*.swift")]
assert sorted(phase_members("Sources")) == sorted(sources), "Regenerate the Xcode project"
assert any((root / "stageio").rglob("*.swift")), "StageIO is missing"
assert any((root / "flow").rglob("*.swift")), "SeatFlow is missing"
resources = phase_members("Resources")
for name in ("ride.json", "ride.hashes", "bus.json", "default.json", "Assets", "Assets.xcassets",
             "PrivacyInfo.xcprivacy", "content"):
    assert resources.count(name) == 1, f"Missing or duplicate bundled resource: {name}"
assert 'lastKnownFileType = folder; path = "content";' in pbx

stages = sorted((root / "content/stages").rglob("*.json"))
assert len(stages) == 48, f"Expected 48 campaign stages, found {len(stages)}"
for stage in stages:
    assert isinstance(json.loads(stage.read_text(encoding="utf-8")), dict), stage
if bundle is not None:
    assert len(list((bundle / "content/stages").rglob("*.json"))) == len(stages), "Unexpected stage count in app"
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
assert venues == {"bus", "cafe", "theater", "wedding", "ferry", "concert"}
for venue in sorted(venues):
    exterior = assets / "Venues" / f"{venue}.jpg"
    assert exterior.is_file(), f"Missing exterior for {venue}"
for name in ("Dawn", "Menu", "Map", "Stop0", "Stop1", "Stop2", "Stop3", "Night", "Quiet"):
    assert (assets / "Story" / f"{name}.jpg").is_file(), f"Missing story artwork for {name}"
paintings = sorted(assets.rglob("*.jpg"))
for image in paintings:
    jpeg = image.read_bytes()
    assert jpeg.startswith(b"\xff\xd8\xff") and jpeg.endswith(b"\xff\xd9"), image
icon = app / "Assets.xcassets/AppIcon.appiconset"
assert png(icon / json.loads((icon / "Contents.json").read_text())["images"][0]["filename"], 1024, 1024) == 2
images = sorted(assets.rglob("*.png"))
for image in images:
    png(image)
png(assets / "Shuttle.png", 1849, 851)
for prop, size in {"Bus": (960, 600), "Lantern": (512, 768), "Blanket": (640, 384), "Ticket": (640, 384)}.items():
    assert png(assets / "Props" / (prop + ".png"), *size) == 6, f"Missing transparency in {prop}"
riders = "cat owl parrot skunk bunny duckling parentDuck dog".split()
for rider in riders:
    for pose in (0, 1):
        assert png(assets / "Cast" / f"{rider}{pose}.png", 443, 443) in (4, 6)
sounds = riders + "lift land door happy breeze journey sunshine".split()
for name in sounds:
    assert (assets / "Sound" / (name + ".wav")).is_file(), f"Missing audio for {name}"
clips = sorted(assets.rglob("*.wav"))
for path in clips:
    with wave.open(str(path), "rb") as clip:
        assert clip.getnframes() > 0 and clip.getsampwidth() == 2, path
        if path.stem in ("journey", "sunshine"):
            assert clip.getnframes() == clip.getframerate() * 60 and clip.getnchannels() == 2, path
tracks = {f"air-{venue}" for venue in venues} | {f"score-{venue}" for venue in venues - {"bus"}}
audio = sorted(assets.rglob("*.m4a"))
assert tracks <= {p.stem for p in audio if p.parent == assets / "Sound"}, "Missing venue audio"
for path in audio:
    payload = path.read_bytes()
    assert payload[4:8] == b"ftyp" and b"moov" in payload and b"mdat" in payload, path
if bundle is not None:
    for source in assets.rglob("*"):
        if source.is_file() and not source.name.startswith("."):
            copied = bundle / source.relative_to(app)
            assert copied.is_file() and copied.stat().st_size, f"Missing bundled media: {source}"
print(f"Checked {len(sources)} app sources, {len(stages)} stage files, {len(venues)} venues, "
      f"{len(images)+1} PNGs, {len(paintings)} JPEGs, {len(clips)} PCM files and {len(audio)} AAC tracks.")

# The local store is a development fixture. Production uses the signed Apple storefront.
store = json.loads((root / "config/Journey.storekit").read_text())
product, = store["products"]
assert product["displayPrice"] == "5.99" and product["type"] == "NonConsumable"
assert product["productID"] in (app / "PassStore.swift").read_text()
assert "Journey.storekit" not in resources
test_scheme = xml.parse(project / "xcshareddata/xcschemes/LocalStore.xcscheme")
assert test_scheme.find(".//StoreKitConfigurationFileReference") is not None
assert scheme.find(".//StoreKitConfigurationFileReference") is None
assert test_scheme.find(".//CommandLineArgument").get("argument") == "-store"
print("Checked the local StoreKit product and its isolation from the default scheme.")
