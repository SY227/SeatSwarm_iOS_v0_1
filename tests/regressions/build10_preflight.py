"""Build 10 failing-first executable checks. Run from the checkout root."""
import subprocess
from pathlib import Path
import sys

def read(name):
    return Path(name).read_text() if Path(name).is_file() else ''

store = read('app/PassStore.swift')
cases = read('SeatSwarmStoreTests/PassStoreTests.swift')
clock = read('app/Debug/ClarityTiming.swift')
metric = read('ci/release_metrics.py') + read('ci/frame_work.py')
project = read('SeatSwarm.xcodeproj/project.pbxproj')
checks = {
  '171 verified settlement': 'Transaction.unfinished' in store and 'func settle(' in store and store.count('.finish()') == 1,
  '172 settlement regression': all(x in cases for x in ['testUnfinishedAtLaunchIsSettled','testRefreshFinishesVerifiedEntitlement']),
  '173 per-frame work': 'FrameWork.json' in clock and 'FrameWork.json' in metric,
  '174 dual clock fixtures': Path('tests/regressions/FrameWork.py').is_file(),
  '175 render preparation': 'SKView render preparation' in clock,
  '176 cancellation': all('cancel-in-progress:' in p.read_text() for p in Path('.github/workflows').glob('*.yml')),
  '177 gallery': subprocess.call([sys.executable,'-B','ci/evidence.py']) == 0,
  '178 build identity': 'CURRENT_PROJECT_VERSION = 10;' in project or 'CURRENT_PROJECT_VERSION = "10";' in project,
}
for key, value in checks.items():
    print('INV-'+key, 'PASS' if value else 'FAIL')
sys.exit(int(not all(checks.values())))
