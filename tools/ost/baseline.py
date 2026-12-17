"""Read a v1 book without staging that historical PDF for distribution."""
from pathlib import Path
import hashlib, sys, subprocess
p=Path(sys.argv[1])
print('Original book SHA-256 '+hashlib.sha256(p.read_bytes()).hexdigest(),flush=True)
print('Build 6 b676fbc. Diagnostic run collects each defect before editing. Blank logs created later are not take evidence.',flush=True)
for name,args in [('lint',['--book',str(p),'--baseline']),('melody',['--check']),('measure',['--baseline','--check']),('layout',['--book',str(p)])]:
    r=subprocess.run([sys.executable,'-B',f'tools/ost/{name}.py',*args])
    print(name,'exit',r.returncode,flush=True)
print('Original book had no repository routing table, acceptance register, or take log. Diagnostic observations do not release the mix.',flush=True)
