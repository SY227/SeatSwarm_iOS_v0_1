"""Build 6 regression lints L1 through L7. Run on a checkout or an extracted ZIP."""
from pathlib import Path
import json
import re
import plistlib
import subprocess
import sys

root = Path(__file__).resolve().parents[1]
bad = []
def expect(ok, reason):
    if not ok:
        bad.append(reason)


def check():
    info = plistlib.loads((root/'app/Info.plist').read_bytes())
    expect(info.get('CFBundleDisplayName') == 'Seat Swarm', 'INV-79 display name')
    expect('ai.foxforgestudio.SeatSwarmPrototype' in (root/'SeatSwarm.xcodeproj/project.pbxproj').read_text(), 'INV-99 app identity')
    old = re.compile(r'Preference\s*Seat\s*Swarm|["\x27]Preference["\x27]', re.I)
    paths = [root/x for x in ['AGENTS.md','README.md','Run_Seat_Swarm.sh','Package.swift','CHANGELOG.md']]
    paths.extend(p for p in (root/'app').rglob('*') if p.suffix in ('.swift','.strings','.json','.plist'))
    paths.extend(root.rglob('*.strings'))
    paths.extend(root.glob('docs/AppStore*md'))
    for path in set(paths):
        expect(not old.search(path.read_text()), 'L1 stale product name in '+str(path.relative_to(root)))
    app = root/'app'
    rendering = app/'Render/Gameplay'
    flow = (root/'flow/RuleReadout.swift').read_text()
    controls = (app/'Render/Story/StoryControls.swift').read_text()
    scene = (rendering/'RideScene.swift').read_text()
    cabin = (rendering/'Cabin.swift').read_text()
    driver = (rendering/'RoomFurniture.swift').read_text()
    access = (app/'Input/SeatAccess.swift').read_text()
    controller = (app/'RideController.swift').read_text()
    expect('"Seat Swarm"' in controls, 'L1 title')
    expect('DeviceHub.app' in (root/'ci/xcode-common.sh').read_text(), 'Xcode 27 Device Hub')
    expect('for slot in bus.venueLayout.slots' in cabin,'L3 seat drawing must iterate the model')
    expect(not re.search(r'painting\("(dog|cat|owl|parrot|skunk|bunny|duckling|parentDuck)\d',driver), 'L3 cast art in a prop')
    expect('reserved' not in access.lower(), 'L4 stale spoken lock')
    for p in rendering.glob('*.swift'):
        if p.name != 'Cabin.swift':
            expect(not re.search(r'world\??\.seat\(',p.read_text()), 'L3 second seat painter '+p.name)
    for p in [*app.rglob('*.swift'),*(root/'core').glob('*.swift'),*(root/'stageio').glob('*.swift')]:
        code = re.sub(r'//[^\n]*','',p.read_text())
        expect(not re.search(r'\blocked\s*\(|\bcommitGuard\s*:\s*true\b',code), 'L4 hard guard in '+p.name)
    expect('canMove(' not in scene+cabin+access, 'L4 input filters')
    expect('Keep playing' in controller and 'Restart this stop?' in controller,'INV-88 restart confirmation')
    expect('Next stop' in controller and '"Map"' in controller,'INV-95 choice')
    for p in (app/'Render/Story').glob('*.swift'):
        expect('dialoguebox' not in p.read_text().lower(),'L5 dialogue node in '+p.name)
    expect('Tap Duckling' not in controls+flow+controller, 'L2 stale instruction')
    for path in sorted((root/'content/stages').glob('*/*.json')):
        row=json.loads(path.read_text())
        suffix=' stop '+str(row['id'])
        expect('reserved' not in row, 'L4 reserved'+suffix)
        expect(len(row['storyBeat'].split())<=8,'L5 storyBeat'+suffix)
        if row['id']==1:
            line=row['storyBeat'].rstrip('.')
            expect(line in flow and line.startswith('Drag Duckling'), 'L2 tutorial conflict')
        expect(not re.search(r'\b(tap|click|press|flick|pull|push|touch|slide|move)\b',row['storyBeat'],re.I), 'L2 conflicting verb'+suffix)
        expect(re.fullmatch(r'human-persona@[a-f0-9]{8,64}',row['lanterns'].get('source','')), 'L7 lantern provenance'+suffix)
    for flag in ('chains','story','dailySeat','album','surprises'):
        expect('BuildOptions.'+flag in ''.join(p.read_text() for p in app.rglob('*.swift')), 'G9 inactive flag '+flag)
    if bad:
        sys.exit('\n'.join(bad))
    subprocess.run([sys.executable,str(root/'ci/evidence.py'),'--lint'],check=True)
    subprocess.run([sys.executable,str(root/'tools/build_lanterns.py')],check=True)
    print('Build 6 L1–L7, flags, restart and result checks passed.')


if __name__=='__main__':
    check()
