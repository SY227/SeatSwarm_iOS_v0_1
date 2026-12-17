"""Create the checked, deterministic review archive from a checkout or extracted copy."""
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'tools'))
import package

if __name__ == '__main__':
    package.NAME = 'SeatSwarm_OST_v2'
    subprocess.run([sys.executable, '-B', 'tools/ost/check_release.py'], cwd=ROOT, check=True)
    subprocess.run([sys.executable, '-B', 'tools/ost/layout.py', '--verify'], cwd=ROOT, check=True)
    subprocess.run([sys.executable, '-B', 'tools/ost/plaintext.py', '--check'], cwd=ROOT, check=True)
    package.main()
