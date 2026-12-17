"""UG-1, D53-D59. Check the typed policy, the three purchase actions and their boundaries."""
from pathlib import Path
import json
import re
import subprocess
import sys
import evidence, unlock_scope

ROOT=Path(__file__).resolve().parents[1]
def require(value,label):
    if not value:raise ValueError(label)
def read(path):return (ROOT/path).read_text()
def code(s):return re.sub(r'//[^\n]*|/\*.*?\*/','',s,flags=re.S)
def words(s):return ' '.join(code(s).split())
def check():
    evidence.lint(ROOT)
    store=code(read('app/PassStore.swift'))
    control=words(read('app/RideController.swift'))
    daily=words(read('stageio/DailySeat.swift'))
    story=words(read('app/Render/Story/StoryControls.swift'))
    gate=words(read('app/Render/Story/JourneyTicket.swift'))
    show=control.split('private func showPass()')[1].split('private func notice')[0]
    require('enum Entitlement:' in daily and 'entitlement: Entitlement' in daily and
            '!inRoom && !daily && !tour && storyFlow && !entitlement.grantsAccess && id > 8' in daily
            and 'case .empty: return self' in daily,'INV-133/141 wrong policy')
    require('!store.preview' not in control and 'store.full' not in control and
            'if store.entitlement.showsStore && !tour && !inRoom' in control and
            'if catalogue.scene === game { catalogue.presentScene(nil) }' in show,
            'UL-1 pause and gate boundaries')
    require('gate' not in code(read('app/Render/Story/DailyJournal.swift')).lower().replace('delegate','')
            or 'PassStore' not in read('app/Render/Story/DailyJournal.swift'),'UL-1 daily')
    for f in (ROOT/'app').rglob('*.swift'):
        s=code(f.read_text())
        if f.name!='PassStore.swift':require(not re.search(r'\bimport\s+StoreKit\b|\.purchase\s*\(',s),'UL-1 '+str(f))
        require(not re.search(r'UNUserNotificationCenter|requestAuthorization|registerForRemoteNotifications',s),'UL-3 notifications')
    print('UL-1/3 PASS · purchase API isolation, INV-74 input boundary and no notification requests')
    settings=story.split('private func settings()')[1].split('private func signChoices')[0]
    require(not re.search(r'\b(timer|countdown|limited|hurry|expires?|discount|last chance|offer ends|today only|remind me)\b|asyncAfter|scheduledTimer|requestReview',gate+' '+show+' '+settings,re.I),'UL-2 pressure copy or scheduling')
    require(gate.count('.install(')==3 and re.findall(r'\.install\("journey\.([a-z]+)"',gate)==['buy','restore','back']
        and 'Restore purchases' in gate and 'Back to map' in gate and 'Unlock full journey' in gate
        and 'price: store.price' in show and 'displayPrice' in store and '$5.99' not in gate+show+settings
        and show.count('store.request(restore:')==2 and show.count('backToMap()')==1,'UL-4 ticket actions')
    print('UL-2/4 PASS · localized price, buy/restore/back, neutral fallback, no countdown or pressure')
    for f in [ROOT/'README.md',ROOT/'CHANGELOG.md',*list((ROOT/'docs').glob('*day-one-unlock.md'))]:
        require(not re.search(r'Preference\s*Seat\s*Swarm', f.read_text(),re.I),'UL-5 '+str(f))
    require('The first eight journey stops are free.' in read('docs/AppStore.md'),'UL-5 free listing')
    arcade=store.split('#if SEAT_ARCADE',1)[1].split('#else',1)[0]
    require(not re.search(r'StoreKit|Transaction|AppStore\.|Product\.',arcade) and 'Entitlement.arcade' in arcade,'UL-6 Arcade source')
    item,=json.loads(read('config/Journey.storekit'))['products']
    require(item['familyShareable'] is False and item['displayPrice']=='5.99' and item['type']=='NonConsumable'
            and item['productID']=='ai.foxforgestudio.SeatSwarm.fullJourney' and
            'static let productID = "'+item['productID']+'"' in store,'UL-7 product')
    print('UL-5/6/7 PASS · Seat Swarm, Arcade source, unchanged non-consumable and Family Sharing')
    subprocess.run([sys.executable,'-B',str(ROOT/'ci/check-package.py')],check=True)
    unlock_scope.check()
if __name__=='__main__':
    try:check()
    except (ValueError,IndexError,KeyError) as exc:sys.exit(f'Unlock lint failed: {exc}')
