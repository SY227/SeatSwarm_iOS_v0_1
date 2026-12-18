"""INV-137 regression. Optional rides share the existing Journey stickers page."""
from pathlib import Path
import re
ROOT = Path(__file__).resolve().parents[2]
source=(ROOT/'app/Render/Story/DailyJournal.swift').read_text()
test=(ROOT/'SeatSwarmStoreTests/EntryTests.swift').read_text()
sample=(ROOT/'docs/evidence/build10/913a71c/album.log').read_text()
assert sample.count('XCTAssertEqual failed: ("7") is not equal to ("5")')==3
assert 'XCTAssertEqual(archive.tableView.numberOfSections, 5)' in test
assert 'XCTAssertEqual(archive.tableView.numberOfSections, 2)' in test


def check(text):
    assert 'collecting ? 5 : 2' in text, 'Retain five album groups and two Daily groups'
    titles=text.split('titleForHeaderInSection section:',1)[1].split('titleForFooterInSection',1)[0]
    assert re.findall(r'"([^"]+)"', titles)[-5:]==[
        'Happy moments','Venue postcards','Wishes fulfilled','Journey stickers','Story stamps']
    assert 'journeyStickers.count, stamps.count' in ' '.join(text.split())
    assert 'switch journeyStickers[path.row]' in text
    for label in ('award','weekly','rush'):
        assert 'case .'+label+'(' in text


check(source)
for removed in ('collecting ? 5 : 2','journeyStickers.count','case .weekly(','case .rush(','Story stamps'):
    try:
        check(source.replace(removed,''))
    except AssertionError:
        continue
    raise AssertionError('Missing album regression control '+removed)
print('INV-137 PASS · existing five groups, two Daily sections and revised sticker rows')
