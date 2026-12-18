"""Reproduce the incoming scene's remaining 35.336 ms stall on a24446c."""
from pathlib import Path
import json
import sys

root = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(root/'ci'))
import frame_work

raw = json.loads((root/'docs/evidence/build10/a24446c/handoff.json').read_bytes())
assert raw['source']['commit'] == 'a24446c7e221d6e041e55644a3785d2eccd7af9c'
assert raw['pair']['selection'] == 1 and raw['pair']['sample'] == 0
frames = frame_work.validate(raw['stamps'], raw['work'])
assert len(frames) == 3 and frames[0].tick == frames[1].tick == 0
assert frames[1].named['Main between callbacks'] > 34
assert frames[1].named['Note paper draw'] < 2
assert frame_work.grade(frames).stalls == 1
assert round(frame_work.grade(frames).peak, 3) == 35.336

def check(source):
    start = source.index('afterProfileEntry(rendered: true)')
    detach = source.index('canvas.presentScene(nil)')
    attach = source.index('canvas.presentScene(crowd)')
    completion = source.index('CATransaction.setCompletionBlock')
    assert start < source.index('CATransaction.begin()') < detach < completion < attach
    assert detach < source.index('crowd.bindArtwork()') < completion
    assert attach < source.index('entry.end()') < source.index('CATransaction.commit()')
    bind = source.split('func bindArtwork() {')[1].split('private var phases')[0]
    assert 'sign.show(lines[i]' in bind
    assert all(token not in bind for token in ('cache.place', 'read?(', 'call?(', 'update('))
    live = source.split('override func update(_ currentTime:')[1]
    assert live.index('ClarityTiming.beginFrame(') < live.index('read?(') < live.index('call?(')
    assert live.index('cache.place') < live.index('sign.show(lines[i]') < live.index('guard t >= warmup')
    assert 'for (i, rider) in crowd.enumerated()' in live and 'for (i, sign) in wishes.enumerated()' in live
    assert 'if i < 48' in source and 'for i in 0..<200' in source and 'phase.isMultiple(of: 4)' in live

source = (root/'app/Debug/StressRoom.swift').read_text()
check(source)
for edit in ('canvas.presentScene(nil)', 'crowd.bindArtwork()', 'sign.show(lines[i]', 'ClarityTiming.beginFrame('):
    try:
        check(source.replace(edit, ''))
    except (AssertionError, ValueError, IndexError):
        continue
    raise AssertionError(edit)
print('INV-173 PASS · outgoing graph detached before presentation, all live callbacks and selections retained')
