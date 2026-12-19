"""Seat Swarm OST v2 installation gates. Preserve the result of every independent step."""
import os
from pathlib import Path
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT/'.ios-build/ost-install'
PY = [sys.executable, '-B']


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    results = {}

    def report(key, status, reason=''):
        print(f'{key:23} {status} {reason}'.rstrip(), flush=True)
        results[key] = status

    def run(key, *commands):
        path = OUT/(key.split()[0] + '.log')
        status = 'PASS'
        with path.open('w') as log:
            for command in commands:
                print('$', *command, file=log, flush=True)
                try:
                    proc = subprocess.run(command, cwd=ROOT, text=True, errors='replace',
                                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
                except OSError as exc:
                    print(exc, file=log)
                    status = 'BLOCKED'
                    continue
                log.write(proc.stdout)
                if proc.returncode:
                    status = 'BLOCKED' if 'BLOCKED' in proc.stdout else 'FAIL'
                    print('\n'.join(proc.stdout.splitlines()[-12:]))
                else:
                    for line in proc.stdout.splitlines():
                        if line.startswith(('INV-19', 'PASS ', 'Gallery source ', 'Seat Swarm 0.9.0')):
                            print(line)
        report(key, status, path.relative_to(ROOT))

    run('lint RL/CL/UL', *[PY+[f'ci/{name}_lint.py'] for name in ('release','clarity','unlock')])
    run('runtime-controls', PY+['ci/ost_runtime.py','controls'], PY+['tests/regressions/OSTProfiles.py'],
        PY+['tests/regressions/Build12Traces.py'], PY+['tests/regressions/PendingApproval.py'],
        PY+['tests/regressions/StagePresentation.py'], PY+['tests/regressions/WinningLanding.py'],
        PY+['tests/regressions/RushCPU.py'], PY+['tests/regressions/RushFrame.py'],
        PY+['tests/regressions/OSTReuse.py'], PY+['tests/regressions/Gallery14.py'],
        PY+['tests/regressions/ConcertVisibility.py'], PY+['tests/regressions/ReadingBoundary.py'],
        PY+['tests/regressions/HUDReuse.py'], PY+['tests/regressions/JourneyStorage.py'],
        PY+['tests/regressions/MenuMusic.py'], PY+['tests/regressions/ArrivalFeedback.py'],
        PY+['tests/regressions/ConcertChange.py'], PY+['tests/regressions/ConcertOrder.py'],
        PY+['tests/regressions/ConcertFooter.py'], PY+['tests/regressions/ConcertBurst.py'],
        PY+['tests/regressions/ConcertTicket.py'], PY+['tests/regressions/SettlementQueue.py'])
    run('routing INV-207', PY+['tools/ost/routing.py'], PY+['tools/ost/plaintext.py','--check'])
    run('assets INV-189', PY+['ci/ost_approval.py','assets'])
    missing = [name for name in ('ffmpeg','ffprobe') if not shutil.which(name)]
    if subprocess.call(PY+['-c','import numpy'], stderr=subprocess.DEVNULL):
        missing.append('numpy')
    for name, number in [('loudness', 190), ('loops', 191)]:
        key = f'{name} INV-{number}'
        if missing:
            report(key, 'BLOCKED', 'missing ' + ', '.join(missing))
        else:
            run(key, PY+['ci/ost_levels.py', name, '--out', str(OUT)])
    profiles = os.environ.get('OST_PROFILES')
    for name, number in [('runtime', 192), ('mix', 193)]:
        key = f'{name} INV-{number}'
        if sys.platform != 'darwin':
            report(key, 'SKIPPED', 'requires Release simulator profiles on macOS')
        elif not shutil.which('xcrun') or not shutil.which('swiftc'):
            report(key, 'BLOCKED', 'Xcode required')
        else:
            run(key, PY+['ci/ost_runtime.py',name]+(['--profiles',profiles] if profiles else []))
    run('rollback INV-194', PY+['ci/ost_approval.py','rollback'])
    run('scope INV-195', PY+['ci/ost_scope.py'])
    run('inventory-mutants', PY+['ci/ost_approval.py','mutants'])
    if missing:
        report('signal-mutants', 'BLOCKED', 'missing ' + ', '.join(missing))
    else:
        run('signal-mutants', PY+['tests/regressions/OSTDuration.py'],
            PY+['ci/ost_levels.py','mutants','--out',str(OUT)])
    report('workflows INV-196', 'SKIPPED', 'verify all three completed runs externally on the final SHA')
    run('gallery INV-197', PY+['ci/upgrade_gallery.py'])
    run('identity INV-198', PY+['ci/release_identity.py'])
    print('Listening remains OPEN · LT-7 through LT-11 and D36 require Simon on iPhone.')
    return 2 if 'BLOCKED' in results.values() else int('FAIL' in results.values())


if __name__ == '__main__':
    sys.exit(main())
