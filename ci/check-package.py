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
assert pbx.count('CURRENT_PROJECT_VERSION = "17";') == 4
assert pbx.count('MARKETING_VERSION = "0.9.0";') == 4


def target_line(name):
    return next(line for line in pbx.splitlines()
                if "isa = PBXNativeTarget;" in line and f"name = {name};" in line)


def phase_members(phase, target="SeatSwarm"):
    """Trace the actual target to its phase, build files and file references."""
    references = dict(re.findall(r'(\w+) = \{isa = PBXFileReference; [^\n]*?path = "([^"]+)"', pbx))
    builds = dict(re.findall(r'(\w+) = \{isa = PBXBuildFile; fileRef = (\w+);', pbx))
    phases = target_line(target).split("buildPhases = (")[1].split(")")[0]
    group, = [line for line in pbx.splitlines() if f"isa = PBX{phase}BuildPhase;" in line
              and line.strip().split(" ")[0] in phases]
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
    assert not list(bundle.rglob("*.storekit")), "A StoreKit test configuration leaked into the app"
    assert not list(bundle.rglob("*.xctest")), "A test target leaked into the app"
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
sounds = riders + "lift land door happy breeze ruleTick ruleChord stamp journey sunshine".split()
for name in sounds:
    assert (assets / "Sound" / (name + ".wav")).is_file(), f"Missing audio for {name}"
clips = sorted(assets.rglob("*.wav"))
for path in clips:
    with wave.open(str(path), "rb") as clip:
        assert clip.getnframes() > 0 and clip.getsampwidth() == 2, path
        if path.stem in ("journey", "sunshine"):
            assert clip.getnframes() == clip.getframerate() * 60 and clip.getnchannels() == 2, path
tracks = {f"air-{venue}" for venue in venues}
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
            if source.is_relative_to(assets / "Sound"):
                assert copied.read_bytes() == source.read_bytes(), f"Changed bundled sound: {source}"
print(f"Checked {len(sources)} app sources, {len(stages)} stage files, {len(venues)} venues, "
      f"{len(images)+1} PNGs, {len(paintings)} JPEGs, {len(clips)} PCM files and {len(audio)} AAC tracks.")

# The local store is a development fixture. Production uses the signed Apple storefront.
store = json.loads((root / "config/Journey.storekit").read_text())
product, = store["products"]
assert product["displayPrice"] == "5.99" and product["type"] == "NonConsumable"
assert product["familyShareable"] is False, "Family Sharing decision is still open"
assert product["productID"] == "ai.foxforgestudio.SeatSwarm.fullJourney"
assert f'productID = "{product["productID"]}"' in (app / "PassStore.swift").read_text()
assert not any(name.endswith(".storekit") for name in resources)
test_scheme = xml.parse(project / "xcshareddata/xcschemes/LocalStore.xcscheme")
assert test_scheme.find(".//StoreKitConfigurationFileReference") is not None
assert scheme.find(".//StoreKitConfigurationFileReference") is None
assert test_scheme.find(".//CommandLineArgument").get("argument") == "-store"

name = "SeatSwarmStoreTests"
test_sources = sorted(p.name for p in (root / name).rglob("*.swift"))
assert test_sources and sorted(phase_members("Sources", name)) == test_sources, "Regenerate the hosted tests"
assert phase_members("Resources", name) == ["Journey.storekit"]
host_id = target_line("SeatSwarm").split()[0]
test_id = target_line(name).split()[0]
assert f"TestTargetID = {host_id};" in pbx
assert pbx.count('TEST_HOST = "$(BUILT_PRODUCTS_DIR)/SeatSwarm.app/SeatSwarm";') == 2
assert pbx.count('BUNDLE_LOADER = "$(TEST_HOST)";') == 2
assert all(r.get("BlueprintIdentifier") == host_id for r in scheme.iter("BuildableReference"))
hosted = xml.parse(project / "xcshareddata/xcschemes" / f"{name}.xcscheme")
assert hosted.find("TestAction").get("shouldUseLaunchSchemeArgsEnv") == "YES"
assert hosted.find("TestAction").get("buildConfiguration") == "Debug"
assert hosted.find("TestAction/MacroExpansion/BuildableReference").get("BlueprintIdentifier") == host_id
testable, = hosted.findall("TestAction/Testables/TestableReference")
assert testable.get("skipped") == testable.get("parallelizable") == "NO"
assert testable.find("BuildableReference").get("BlueprintIdentifier") == test_id
assert hosted.find("LaunchAction/StoreKitConfigurationFileReference").get("identifier") == "../../config/Journey.storekit"
arg, = hosted.findall("LaunchAction/CommandLineArguments/CommandLineArgument")
assert arg.get("argument") == "-store" and arg.get("isEnabled") == "YES"
print(f"Checked the product, isolated test fixture and {len(test_sources)} hosted test sources.")
