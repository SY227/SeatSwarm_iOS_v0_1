"""INV-170, INV-178 and INV-198. Validate all build configurations and the shipped IAP boundary."""
import json
import plistlib
from pathlib import Path
import re
import evidence

ROOT = Path(__file__).resolve().parents[1]
BUNDLE = 'ai.foxforgestudio.SeatSwarmPrototype'
PRODUCT = 'ai.foxforgestudio.SeatSwarm.fullJourney'


def check():
    pbx = (ROOT/'SeatSwarm.xcodeproj/project.pbxproj').read_text()
    if evidence.version(ROOT) != ('0.9.0', '16'):
        raise ValueError('Expected Seat Swarm 0.9.0 (16)')
    # Debug and Release for both the app and its hosted test bundle.
    if pbx.count('CURRENT_PROJECT_VERSION = "16";') != 4 or pbx.count('MARKETING_VERSION = "0.9.0";') != 4:
        raise ValueError('Missing or inconsistent app or test version')
    settings = re.findall(r'PRODUCT_BUNDLE_IDENTIFIER = "([^"]+)";', pbx)
    tests = 'ai.foxforgestudio.SeatSwarmStoreTests'
    if sorted(settings) != sorted([BUNDLE, BUNDLE, tests, tests]):
        raise ValueError('App or test bundle identity changed')
    plist = plistlib.loads((ROOT/'app/Info.plist').read_bytes())
    required = dict(CFBundleIdentifier='$(PRODUCT_BUNDLE_IDENTIFIER)', CFBundleVersion='$(CURRENT_PROJECT_VERSION)',
                    CFBundleShortVersionString='$(MARKETING_VERSION)', CFBundleDisplayName='Seat Swarm')
    if any(plist.get(k) != v for k,v in required.items()):
        raise ValueError('Info.plist disagrees with build settings')
    item, = json.loads((ROOT/'config/Journey.storekit').read_text())['products']
    if ((item['productID'],item['type'],item['displayPrice']) != (PRODUCT,'NonConsumable','5.99')
            or item['familyShareable'] is not False or
            f'static let productID = "{PRODUCT}"' not in (ROOT/'app/PassStore.swift').read_text()):
        raise ValueError('Catalog or runtime entitlement changed')
    print('Seat Swarm 0.9.0 (16) · '+BUNDLE+' · '+PRODUCT+' · US $5.99 · non-consumable · family sharing off')


if __name__ == '__main__':
    check()
