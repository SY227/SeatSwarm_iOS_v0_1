"""Offline regression checks for the three failures in the original checkout."""
import importlib.util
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
