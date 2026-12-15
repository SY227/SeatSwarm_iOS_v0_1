#!/usr/bin/env python3
"""Validate resources and file membership before handing the target to Xcode."""
from pathlib import Path
import plistlib, json, wave, struct
from xml.etree import ElementTree as xml
root=Path(__file__).resolve().parents[1]
app=root/'app'
pbx=(root/'SeatSwarm.xcodeproj/project.pbxproj').read_text()
scheme=xml.parse(root/'SeatSwarm.xcodeproj/xcshareddata/xcschemes/SeatSwarm.xcscheme')
assert all(r.get('BlueprintIdentifier') in pbx for r in scheme.iter('BuildableReference'))
for path in [*app.rglob('*.swift'),*(root/'core').glob('*.swift')]:
    assert 'path = "'+path.name+'"' in pbx, path
for name in ('Info.plist','PrivacyInfo.xcprivacy'):
    with (app/name).open('rb') as f: contents=plistlib.load(f)
    if name=='Info.plist':
        assert 'UIApplicationSceneManifest' in contents
        assert set(contents['UISupportedInterfaceOrientations'])=={'UIInterfaceOrientationLandscapeLeft','UIInterfaceOrientationLandscapeRight'}
    else: assert not contents.get('NSPrivacyTracking')
def png(path,w,h):
    data=path.read_bytes()
    assert data[:8]==b'\x89PNG\r\n\x1a\n' and struct.unpack('>II',data[16:24])==(w,h),path
    return data[25]
assets=app/'Assets'
png(assets/'Shuttle.png',1849,851)
icon=app/'Assets.xcassets/AppIcon.appiconset'
assert png(icon/json.loads((icon/'Contents.json').read_text())['images'][0]['filename'],1024,1024)==2
riders='cat owl parrot skunk bunny duckling parentDuck dog'.split()
for rider in riders:
    for pose in (0,1):
        assert png(assets/'Cast'/f'{rider}{pose}.png',443,443) in (4,6)
for name in riders+'lift land door happy breeze journey sunshine'.split():
    with wave.open(str(assets/'Sound'/(name+'.wav')),'rb') as clip:
        assert clip.getnframes()>0 and clip.getsampwidth()==2
        if name in ('journey','sunshine'):
            assert clip.getnframes()==clip.getframerate()*60 and clip.getnchannels()==2
for name in ('ride.json','ride.hashes','bus.json','default.json','Assets','Assets.xcassets','PrivacyInfo.xcprivacy'):
    assert 'path = "'+name+'"' in pbx, name
print('App target, metadata, 18 PNGs and 15 PCM files passed.')
