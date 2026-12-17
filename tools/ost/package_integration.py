"""Reproduce a checked integration archive from a checkout or a previous export."""
from pathlib import Path
import hashlib
import sys
import subprocess

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'tools'))
import package

def main():
    expected={p: h for h,p in (s.split('  ',1) for s in (ROOT/'SHA256SUMS').read_text().splitlines())}
    if set(expected) != set(package.input_names()):
        sys.exit('Tracked files and SHA256SUMS differ')
    for path,sha in expected.items():
        if hashlib.sha256((ROOT/path).read_bytes()).hexdigest()!=sha:
            sys.exit('Stale release file '+path)
    for cmd in (['integrate.py','lint'],['check_release.py'],['integrate.py','revert']):
        subprocess.run([sys.executable,'-B','tools/ost/'+cmd[0],*cmd[1:]],cwd=ROOT,check=True)
    package.NAME='SeatSwarm_OST_v2_integration'
    package.main()

if __name__=='__main__':
    main()
