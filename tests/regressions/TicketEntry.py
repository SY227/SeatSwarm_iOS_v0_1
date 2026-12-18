"""First change of music side in Concert 48 on 1077aed."""
from pathlib import Path
import json
import sys

root = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(root/'ci'))
import frame_work

raw = json.loads((root/'docs/evidence/build10/1077aed/ticket.json').read_bytes())
assert raw['source']['commit'] == '1077aed090691d677406f9b35bd23a95cf0e4fa3'
frame, = raw['work']['frames']
assert frame['index'] == 3202 and frame['tick'] == 3359
frame['index'] = 0
samples = frame_work.validate(raw['interval'], raw['work'])
assert samples[0].app == 37.173916 and samples[0].named['Ticket'] > 16
assert samples[0].named['Ticket ink'] > 2 and samples[0].named['list'] < 3
assert frame_work.grade(samples).stalls == 1


def check(ticket, controller):
    assert controller.index('completionTicket.layoutIfNeeded()') < controller.index('completionTicket.prepareCounts()')
    cold = ticket.split('func prepareCounts() {')[1].split('private func showCount')[0]
    assert 'guard !Art.playing' in cold and 'for number in 0...total' in cold
    assert 'label.layer.displayIfNeeded()' in cold and 'label.isHidden = true' in cold
    assert 'label !== count' in cold and 'committed[number] = (total, label)' in cold
    assert 'onStamp?' not in cold and 'accessibilityIdentifier =' not in cold
    assert 'if saved?.total == lights.count { return }' in ticket
    assert 'count.accessibilityIdentifier = nil' in ticket and 'count.isHidden = false' in ticket


controller = (root/'app/RideController.swift').read_text()
ticket = (root/'app/Render/Story/CompletionTicket.swift').read_text()
check(ticket, controller)
for marker in ('guard !Art.playing', 'number in 0...total', 'label !== count',
               'label.layer.displayIfNeeded()', 'label.isHidden = true', 'completionTicket.prepareCounts()'):
    try:
        check(ticket.replace(marker, ''), controller.replace(marker, ''))
    except (AssertionError, IndexError, ValueError):
        continue
    raise AssertionError(marker)
print('INV-173 PASS · original ticket stall, inactive labels, committed totals and six controls')
