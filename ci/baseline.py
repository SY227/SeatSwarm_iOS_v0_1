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
jobs = [job for job in actions.split('    runs-on: ubuntu-24.04')[1:]
        if "bash ci/swift-linux.sh" in job and "run: make " in job]
assert 'python3 ci/evidence.py' in actions and 'sha256sum --quiet --check SHA256SUMS' in actions
assert len(jobs) >= 3
for job in jobs:
    assert job.index('bash ci/swift-linux.sh') < job.index('run: make ')
installer = (root/'ci/swift-linux.sh').read_text()
assert 'command -v make python3 clang' in installer
assert installer.index('sha256sum --check') < installer.index('tar -xzf')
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

# Reproduce a hosted install deadline without Xcode. The fake runner records
# install attempts and rejects retries after unrelated failures.
with tempfile.TemporaryDirectory(prefix="cold seat ") as root_dir:
    trial = Path(root_dir)
    app = trial / '.ios-build/DerivedData/Build/Products/Debug-iphonesimulator/SeatSwarm.app'
    app.mkdir(parents=True)
    binary = app / 'SeatSwarm'
    binary.touch(mode=0o755)
    check = r'''
set -euo pipefail
ROOT="$1"
source "$2"
LOGS="$ROOT"
SIM_ID="fixture"
GITHUB_ACTIONS=true
count=0
seat_limit() {
    if [[ "$4" == install ]]; then
        ((count += 1))
        if (( count == 1 )); then return "$failure"; fi
    fi
    return 0
}
failure=124
seat_install Debug
test "$count" = 2
failure=1
count=0
if seat_install Debug; then exit 7; fi
test "$count" = 1
'''
    subprocess.run(["bash","-c",check,"cold-install",str(trial),str(root / "ci/xcode-common.sh")],
                   capture_output=True, text=True, check=True, timeout=10)
print("Hosted simulator install retries once on timeout and propagates other errors.")

# No Mac required. Preserve a space in the Xcode path, exercise both real launch commands.
with tempfile.TemporaryDirectory(prefix="Xcode test ") as temp:
    developer = Path(temp)/"Xcode 27.app/Contents/Developer"
    developer.mkdir(parents=True)
    test = r'''
set -euo pipefail
ROOT="$1"
source "$2"
seat_limit() { shift; printf '%s\n' "$@"; }
seat_show_device "$1" BOOTED-PHONE
'''
    def launch():
        return subprocess.check_output(['bash','-c',test,'test',str(developer),str(root/'ci/xcode-common.sh')],text=True).splitlines()
    old = developer/'Applications/Simulator.app'
    old.mkdir(parents=True)
    assert launch() == ['open',str(old),'--args','-CurrentDeviceUDID','BOOTED-PHONE']
    hub = developer/'../Applications/DeviceHub.app'
    hub.mkdir(parents=True)
    assert launch() == ['open','-a',str(hub),'devices://device/open?id=BOOTED-PHONE']
print('Verified Xcode 27 Device Hub and legacy Simulator launch selection.')
