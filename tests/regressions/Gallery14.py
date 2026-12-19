"""D102 / INV-205. Reject incomplete and duplicated Release galleries even at recording time."""
from pathlib import Path
import re
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'ci'))
import evidence


def rejects(check, reason):
    try:
        check()
    except ValueError as error:
        if reason in str(error):
            return
        raise
    raise AssertionError(f'N6 accepted {reason}')


additions = ('rush remix postcard guideStill guideDrag guideLanded arriving viewLandmark wrongSide viewSunlight viewWater happy resetConfirm freshMenu').split()
screens = ('opening menu map settings bus cafe theater wedding ferry concert '
           'transition lanternNight quietRideHome').split() + list(additions)
names = {f'Release-{screen}.jpg' for screen in screens}
assert names == evidence.REQUIRED, f'INV-205 gallery mismatch {names ^ evidence.REQUIRED}'

# The host must acknowledge the same stops in order, even when it only saves a subset.
tour = (ROOT / 'app/Debug/Tour.swift').read_text().split('var zoom:', 1)[0]
stops = re.findall(r'\w+', ' '.join(re.findall(r'^\s*case (.+)$', tour, re.M)))
assert set(screens) <= set(stops) and len(stops) == len(set(stops))
for script, pattern in (('mac-qa.sh', r'^screens=\((.+)\)$'),
                        ('unlock-gallery.sh', r'^for name in (.+); do$'),
                        ('store-capture.sh', r'^for shot in (.+); do$')):
    assert re.search(pattern, (ROOT / 'ci' / script).read_text(), re.M)[1].split() == stops, script
index = (ROOT / 'docs/Captures/README.md').read_text()
assert set(re.findall(r'\((Release-\w+\.jpg)\)', index)) == names

with tempfile.TemporaryDirectory() as tmp:
    root = Path(tmp)
    for path in evidence.INPUTS:
        (root / path).mkdir()
        (root / path / 'source').write_text('test')
    gallery = root / 'docs/Captures'
    gallery.mkdir(parents=True)
    # Distinct byte fixtures exercise the hash checks only and never enter the gallery.
    for name in names:
        (gallery / name).write_bytes(b'\xff\xd8\xff' + name.encode() + b'\xff\xd9')

    def check(commit=None):
        evidence.gallery(root, gallery, ('0.9.0', '14'), commit)

    check('a' * 40)
    check()
    for screen in additions:
        image = gallery / f'Release-{screen}.jpg'
        original = image.read_bytes()
        image.unlink()
        rejects(check, 'Unexpected or missing captures')
        image.write_bytes((gallery / 'Release-transition.jpg').read_bytes())
        rejects(check, 'Duplicated capture')
        rejects(lambda: check('b' * 40), 'Duplicated capture')
        image.write_bytes(original)
        check()
        print(f'N6 rejected missing and duplicate {image.name}')
print('INV-205 PASS · 27 Release screens and all tour acknowledgements')
