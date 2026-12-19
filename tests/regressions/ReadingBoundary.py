"""Read the actual Build 16 Concert timeline and enforce the controller boundary."""
from pathlib import Path
import sys,json
root=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(root/'ci'))
import frame_work
record=json.loads((root/'tests/regressions/IdleConcert.json').read_text())
row,=record['work']['frames']
assert row['index']==17266 and row['tick']==3012
sample,=frame_work.validate(record['stamps'],dict(record['work'],frames=[dict(row,index=0)]))
assert sample.app==36.438542 and sample.classification=='app stall'
assert all(k in sample.named for k in ('list','Ticket','Rule note'))
assert all(k not in sample.named for k in ('Peek binding','Note layout','Ticket ink'))
def check(src):
    body=src.split('game.onReading =',1)[1].split('completionTicket.onStamp',1)[0]
    assert 'readingChanges.consume(' in body, 'Repeated readings always enter both UIKit views'
    for action, group in [('note.setTools(', 'tools'),('note.update(reading','note'),
                          ('completionTicket.update(reading','ticket'),('completionTicket.rushClock =','clock'),
                          ('completionTicket.mastery =','stamps')]:
        assert body.count(action)==1
        guard='if edits.contains(.'+group+') {'
        assert guard in body, action
        before=body.split(action)[0].rsplit(guard,1)
        assert len(before)==2 and before[1].count('{')==before[1].count('}'), action
    assert 'self.journal.observe(' in body and 'StoryLedger.observe(' in body
src=(root/'app/RideController.swift').read_text()
check(src)
for key in ['tools','note','ticket','clock','stamps']:
    try:
        check(src.replace('if edits.contains(.'+key+') {','if true {'))
    except AssertionError:
        continue
    raise AssertionError('Ungated change '+key)
print('PASS measured idle stall retained, five unconditional UI writes rejected')
