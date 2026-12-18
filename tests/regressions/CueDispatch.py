"""INV-163. Exercise the audio mailbox and loop-clock policy without an audio device."""
from pathlib import Path
import json
import sys
import shutil
import subprocess
import tempfile

root = Path(__file__).resolve().parents[2]
source = (root/'app/Audio/BusAudio.swift').read_text()


# Preserve the measured failure and require a nonblocking producer path.
sys.path.insert(0, str(root/'ci'))
from frame_work import grade, validate
sample = json.loads((root/'docs/evidence/build10/8b913ae/handoff.json').read_text())
frame, = sample['work']['frames']
assert frame['index'] == 4991 and frame['tick'] == 5111
frame['index'] = 0
samples = validate(sample['interval'], sample['work'])
assert samples[0].named['audio'] > 33 and grade(samples).stalls == 1


def check(code):
    signal = code.split('private func scheduleAndUnlock()')[1].split('private func wakeOwner()')[0]
    assert 'notifier.async' in signal and 'CFRunLoop' not in signal, 'Producer still wakes the owner inline'
    assert 'notifier.sync' not in code and 'owner' in code.split('private func wakeOwner()')[1]
    assert 'thread.qualityOfService = .userInteractive' in code
    assert 'CFRunLoopPerformBlock(loop, mode)' in code
    assert 'CFRunLoopWakeUp(loop)' in code and 'waitUntilDone:' not in code
    assert 'mailbox.attach(CFRunLoopGetCurrent())' in code
    assert 'Self.mailbox.post(action)' in code
    assert 'if let base, clock.due(now)' in code
    assert code.count('clock.arm(') == 2
    assert code.count('ClarityTiming.record("audioWait", since: requestedAt, cue:') == 2
    assert 'ClarityTiming.record("audioWait", since: requestedAt, cue: name)' in code
    assert 'ClarityTiming.record("audioWait", since: requestedAt, cue: "resolve")' in code
    assert 'CueDeadline.stale(name, requestedAt: requestedAt, now: arrival)' in code
    for name in ('Room mix', 'Score clock', 'Stem mix'):
        assert f'ClarityTiming.begin("{name}")' in code


check(source)
for removed in ('CFRunLoopWakeUp(loop)', 'clock.due(now)', 'mailbox.attach(CFRunLoopGetCurrent())',
                '.userInteractive', 'clock.arm(', 'since: requestedAt', 'notifier.async'):
    try:
        check(source.replace(removed, ''))
    except AssertionError:
        continue
    raise AssertionError(f'Undetected audio mutation {removed}')
print('Cue dispatch source checks and seven negative controls passed.')

# Compile the production scheduler and clock on the pinned Swift runner. The test
# uses a live CFRunLoop, including a publication race, a wake from idle, a
# recursive post during delivery and multiple independent producers.
if not shutil.which('swiftc'):
    print('SKIPPED live mailbox controls require swiftc.')
    raise SystemExit(0)

production = source[source.index('private final class AudioMailbox'):source.index('/// Audio runs')]
probe = """
private let q = AudioMailbox()
private let online = DispatchSemaphore(value: 0)
private let done = DispatchSemaphore(value: 0)
private let nested = DispatchSemaphore(value: 0)
private let lock = NSLock()
private var seen = [Int]()
func append(_ value: Int) {
    lock.lock()
    seen.append(value)
    lock.unlock()
}
q.post {
    append(-1)
    q.post { append(-3); nested.signal() }
}
q.post { append(-2) }
let thread = Thread {
    let timer = Timer(timeInterval: 120, repeats: true) { _ in }
    RunLoop.current.add(timer, forMode: .default)
    q.attach(CFRunLoopGetCurrent())
    online.signal()
    CFRunLoopRun()
}
thread.start()
precondition(online.wait(timeout: .now() + 5) == .success)
precondition(nested.wait(timeout: .now() + 5) == .success)
precondition(seen == [-1, -2, -3])
Thread.sleep(forTimeInterval: 0.01)
DispatchQueue.concurrentPerform(iterations: 4) { producer in
    for i in 0..<500 {
        let item = 500 * producer + i
        q.post { append(item) }
    }
}
q.post {
    done.signal()
    CFRunLoopStop(CFRunLoopGetCurrent())
}
precondition(done.wait(timeout: .now() + 5) == .success)
precondition(seen.count == 2003)
for p in 0..<4 {
    let range = (500*p)..<(500*p+500)
    precondition(seen.filter { range.contains($0) } == Array(range))
}
private var clock = LoopProbe()
var polls = 0
var wraps = 0
var last = 24.0
clock.arm(now: 0, position: last, duration: 96)
for sample in 1...1800 {
    let now = Double(sample) / 6
    if clock.due(now) {
        polls += 1
        let current = (now + 24).truncatingRemainder(dividingBy: 96)
        if current + 1 < last { wraps += 1 }
        last = current
        clock.arm(now: now, position: current, duration: 96)
    }
}
precondition(wraps == 3 && polls < 50)
clock.arm(now: 301, position: 95.9, duration: 96)
precondition(clock.due(301.2))
print("Audio mailbox delivered 2,003 commands in order per producer. Detected all three score loops.")
"""
with tempfile.TemporaryDirectory() as folder:
    path = Path(folder)/'main.swift'
    path.write_text('import Foundation\nimport CoreFoundation\n' + production + probe)
    binary = Path(folder)/'cue'
    subprocess.run(['swiftc', '-swift-version', '5', str(path), '-o', str(binary)], check=True, timeout=60)
    subprocess.run([str(binary)], check=True, timeout=25)
