"""INV-204 / N5. Replay the Concert → live OST build commands without Xcode."""
from contextlib import redirect_stdout
from hashlib import sha256
from io import StringIO
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
SWARM = Path('docs/evidence/ost-v2-install/swarm')
PLAYER = Path('app/Audio/BusAudio.swift')
sys.path.insert(0, str(ROOT/SWARM))
import summary
import evidence

# Run the real shell scripts, player patches, source stamps and aggregation.
# Fake only the Mac boundary and measurements. These are never live evidence.
STUB = r'''
seat_setup() {
    SIM_ID=fixture
    LOGS="$BUILD_DIR/$1"
    mkdir -p "$LOGS" "$ROOT/data/Documents"
}
seat_limit() {
    local documents="$ROOT/data/Documents"
    local product="$DERIVED/Build/Products/Release-iphonesimulator/SeatSwarm.app"
    case "$3" in
        xcodebuild)
            echo "$*" >> "$ROOT/builds"
            if [[ -f "$ROOT/fail-build" ]]; then return 124; fi
            mkdir -p "$product"
            cp "$ROOT/app/Audio/BusAudio.swift" "$product/SeatSwarm"
            chmod +x "$product/SeatSwarm"
            ;;
        simctl)
            case "$4" in
                get_app_container) echo "$ROOT/data" ;;
                install) cp "$6/SeatSwarm" "$ROOT/installed" ;;
                launch)
                    echo '{"tasks":[]}' > "$documents/ClarityTiming.json"
                    echo '{}' > "$documents/FrameWork.json"
                    case "$*" in
                        *-qaPerformance*) echo '{}' > "$documents/Performance.json" ;;
                        *-qaPrewarm*) echo '{}' > "$documents/Prewarm.json" ;;
                        *-qaOST*) echo '{}' > "$documents/Profile.json" ;;
                        *) return 1 ;;
                    esac ;;
                terminate) ;;
                *) return 1 ;;
            esac ;;
        *) return 1 ;;
    esac
}
'''


def check_commands(variant, concert, commands):
    if ('SWIFT_COMPILATION_MODE=singlefile' not in concert or ' clean ' in concert
            or commands != ([] if variant == 'A' else [concert])):
        raise AssertionError(f'{variant} did not reuse the Concert build: {commands}')


def builds(folder):
    def run(script, *args, failure=None):
        result = subprocess.run(['bash', str(script), *args], cwd=folder,
                                env=dict(os.environ, GITHUB_SHA='a'*40, PATH=f'{folder}:{os.environ["PATH"]}'),
                                text=True, capture_output=True, timeout=30)
        if (failure is None and result.returncode) or (failure and (
                result.returncode == 0 or failure not in result.stdout + result.stderr)):
            raise AssertionError(result.stdout + result.stderr)

    for file in ['ci/xcode-common.sh', 'ci/performance.sh', 'ci/ost_rush.sh',
                 'ci/profile_source.py', 'ci/evidence.py', PLAYER,
                 SWARM/'live.sh', SWARM/'B.patch', SWARM/'C.patch']:
        (folder/file).parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(ROOT/file, folder/file)
    (folder/'uname').write_text('#!/bin/bash\necho Darwin\n')
    (folder/'uname').chmod(0o755)
    for name in evidence.INPUTS:
        (folder/name).mkdir(exist_ok=True)
        (folder/name/'input').touch()
    for name in ['ci/ost_runtime.py', 'ci/performance.py', 'tests/regressions/ClaritySpans.py']:
        (folder/name).parent.mkdir(parents=True, exist_ok=True)
        (folder/name).touch()
    with (folder/'ci/xcode-common.sh').open('a') as f:
        f.write(STUB)

    for index, variant in enumerate('ABC', 1):
        (folder/'builds').write_text('')
        # A valid executable remains reusable even when its measured run fails.
        grading = folder/'ci/performance.py'
        if variant == 'C':
            grading.write_text("raise SystemExit('INV-173 recorded failure')\n")
            run('ci/performance.sh', failure='INV-173 recorded failure')
            grading.write_text('')
        else:
            run('ci/performance.sh')
        concert, = (folder/'builds').read_text().splitlines()
        if f'-derivedDataPath {folder}/.ios-build/DerivedData ' not in concert:
            raise AssertionError('Unexpected Concert cache')
        run(SWARM/'live.sh', 'out', str(index))
        commands = (folder/'builds').read_text().splitlines()[1:]
        check_commands(variant, concert, commands)
        try:
            check_commands(variant, concert, [concert.replace(' build', ' clean build')])
        except AssertionError:
            pass
        else:
            raise AssertionError('Accepted clean rebuild')
        if (folder/PLAYER).read_bytes() != (ROOT/PLAYER).read_bytes():
            raise AssertionError('Control changed production player')
        digest = sha256((folder/'installed').read_bytes()).hexdigest()
        if digest != summary.audit.PLAYER[variant]:
            raise AssertionError('Incorrect installed player')
        for name in [*summary.audit.VENUES, 'rush']:
            route = folder/'out'/variant/name
            tag = json.loads((route/'source.json').read_text())
            if (tag['variant'] != variant or tag['player'] != digest or tag['commit'] != 'a'*40
                    or tag['inputs'] != evidence.build_hash(folder)):
                raise AssertionError('Unbound live profile')
            counts = dict.fromkeys('staleCues mixCalm mixRipple mixFinale mixDucked duckRelease'.split(), 1)
            (route/'ClarityTiming.json').write_text(json.dumps(dict(
                route=variant+'/'+name, audioWait=[1], counters=counts)))

    # A changed executable must fail closed. A failed control build must leave A intact.
    run('ci/performance.sh')
    app = folder/'.ios-build/DerivedData/Build/Products/Release-iphonesimulator/SeatSwarm.app'
    (app/'SeatSwarm').write_text('stale product')
    run(SWARM/'live.sh', 'bad', '1', failure='missing or stale Concert build')
    run('ci/performance.sh')
    (folder/'fail-build').touch()
    run(SWARM/'live.sh', 'bad', '2', failure='FAIL live comparison B')
    if (folder/PLAYER).read_bytes() != (ROOT/PLAYER).read_bytes():
        raise AssertionError('Failed build left control player in checkout')
    if (folder/'.ios-build/DerivedData/concert.receipt').exists():
        raise AssertionError('Failed build left a stale Concert receipt')


def trials(folder):
    def revision(route, _variant):
        return json.loads((route/'source.json').read_text())['commit']

    def reject(expected):
        try:
            summary.summarize(folder)
        except ValueError as error:
            if expected not in str(error):
                raise
            return
        raise AssertionError('Accepted ' + expected)

    with patch.object(summary.audit, 'profile', revision), redirect_stdout(StringIO()):
        summary.summarize(folder)
        target = folder/'A/bus/ClarityTiming.json'
        saved = target.read_bytes()
        target.unlink()
        reject('Missing live trace')
        target.write_bytes((folder/'B/bus/ClarityTiming.json').read_bytes())
        reject('Duplicate live trial')
        target.write_bytes(saved)
        source = folder/'C/rush/source.json'
        stamp = source.read_bytes()
        source.write_text(json.dumps(dict(commit='b'*40)))
        reject('Mixed live revisions')
        source.write_bytes(stamp)

        def over_budget(route, variant):
            if variant == 'C' and route.name == 'rush':
                raise summary.audit.LosingTrial('INV-163 audio wait exceeded')
            return revision(route, variant)

        (folder/'C.result').write_text('REJECTED live comparison C')
        with patch.object(summary.audit, 'profile', over_budget):
            reject('Over-budget live traces C/rush')


if __name__ == '__main__':
    if 'mktemp -d' in (ROOT/'ci/ost_rush.sh').read_text():
        sys.exit('FAIL N5 · live trial discarded the Concert build tree')
    fixture = (ROOT/'ci/OSTRush.swift').read_text().split('\n', 1)[1]
    controller = (ROOT/'app/RideController.swift').read_text()
    if ''.join(fixture.split()) not in ''.join(controller.split()):
        sys.exit('FAIL N5 · simulator harness differs from the original live trial')
    with tempfile.TemporaryDirectory(prefix='OST cache ') as directory:
        root = Path(directory).resolve()
        builds(root)
        trials(root/'out')
    print('PASS N5 · incremental B/C, 21 stamps, clean rebuild, stale product and missing/duplicate/mixed traces rejected')
