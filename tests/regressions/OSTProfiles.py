"""The seven-route trials must run outside the 40-minute UI job."""
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[2]
ui = (ROOT/'ci/clarity-shots.sh').read_text()
workflow = (ROOT/'.github/workflows/clarity.yml').read_text()
profiles = workflow.split('\n  profiles:\n', 1)[1].split('\n  summary:\n',1)[0]
if 'ost-swarm' in ui:
    sys.exit('FAIL RG-2 must not boot a second simulator for audio trials')
if not all(part in profiles for part in ('matrix.iteration', "matrix.kind == 'performance'",
                                         'iteration: [1, 2, 3]', 'swarm/live.sh')):
    sys.exit('FAIL requires three isolated RG-4 audio trials')
if 'swarm/summary.py profiles' not in workflow:
    sys.exit('FAIL missing aggregate route check')
print('PASS separate UI and performance jobs with three isolated soundtrack trials')
