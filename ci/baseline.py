"""Offline regression checks for the original checkout and the cold simulator runner."""
import importlib.util
import json
import tempfile
from pathlib import Path
import subprocess
import sys

sys.dont_write_bytecode = True
root = Path(__file__).resolve().parents[1]
def module(name):
    spec = importlib.util.spec_from_file_location(name, root/'tools'/f'{name}.py')
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod

project = module('make_project')
pbx = root/'SeatSwarm.xcodeproj/project.pbxproj'
scheme = root/'SeatSwarm.xcodeproj/xcshareddata/xcschemes/SeatSwarm.xcscheme'
assert pbx.read_text() == project.build_project()
assert scheme.read_text() == project.build_scheme()
subprocess.run([sys.executable, str(root/'tools/make_project.py'), '--check'], check=True)
actions = (root/'.github/workflows/verify.yml').read_text()
jobs = actions.split('    container: ')[1:]
assert jobs
for job in jobs:
    install = job.index('apt-get install')
    assert 'make' in job[install:].splitlines()[0] and install < job.index('run: make ')
mutation = module('mutate')
trial = next(edit for edit in mutation.EDITS if edit[1] == 'Close cancellation one tick early')
original = (root/'core/Buffer.swift').read_text()
after = mutation.altered(original,trial[2],trial[3])
assert after != original and after.split('public func retouch')[-1] == original.split('public func retouch')[-1]
print('Baseline regressions checked: reproducible project, CI prerequisites and unique cancellation edit')


# First-boot migration on a cold runner must not delay the project gate.
qa = (root / "ci/mac-qa.sh").read_text()
assert qa.index("tools/make_project.py") < qa.index("seat_setup qa")
# A separate query and parser let us time the cold service start independently.
helper = root / "ci/simulator.py"
devices = {
    "com.apple.CoreSimulator.SimRuntime.iOS-26-2": [
        {"name": "iPhone 17 Pro", "udid": "newer-device", "state": "Booted"}],
    "com.apple.CoreSimulator.SimRuntime.iOS-18-5": [
        {"name": "iPhone 16", "udid": "compatible-device", "state": "Shutdown"}],
}
with tempfile.TemporaryDirectory(prefix="device inventory ") as directory:
    file = Path(directory) / "available.json"
    file.write_text(json.dumps({"devices": devices}))
    for sdk, expected in [("18.5", "compatible-device"), ("26.2", "newer-device")]:
        # Empty PATH proves that reading a staged inventory does not invoke xcrun.
        selection = subprocess.run([sys.executable, str(helper), str(file), sdk],
                                   env={"PATH": ""}, capture_output=True, text=True, timeout=10)
        assert selection.returncode == 0, selection.stderr
        assert selection.stdout.strip() == expected, selection.stdout
print("Device-only inventory and SDK preference passed, no macOS tools required.")
