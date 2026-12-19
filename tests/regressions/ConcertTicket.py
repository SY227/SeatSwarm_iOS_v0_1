"""Concert 48 at tick 11760 changes one pip. Exercise the production visibility switch."""
from pathlib import Path
import json
import shutil
import subprocess
import tempfile

root = Path(__file__).resolve().parents[2]
source = (root / 'app/Render/Story/CompletionTicket.swift').read_text()
stage = json.loads((root / 'content/stages/concert/48.json').read_text())
assert any(e['at'] == 11760 and e['side'] == 'right' for e in stage['timeline'])
ink = source.split('private func drawInk(', 1)[1].split('private static func notches(', 1)[0]
assert 'lantern(at:' not in ink, 'One pip still repaints the entire lantern row'
assert 'if changedLights { showLanterns(reading.pips) }' in source
assert source.index('showLanterns(reading.pips)') < source.index('lights = reading.pips')
assert 'Species.allCases.map' in source and 'CompletionTicket.lantern(at:' in source
prep = source.split('func prepareCounts() {', 1)[1].split('private func showCount(', 1)[0]
assert prep.index('guard !Art.playing') < prep.index('pair.dim.layer.displayIfNeeded()')
assert 'pair.lit.layer.displayIfNeeded()' in prep
switch = source.split('private func showLanterns(', 1)[1].split('\n    }', 1)[0]
assert all(term not in switch for term in ('setNeedsDisplay', 'displayIfNeeded', 'addSubview', 'removeFromSuperview'))
assert 'setNeedsLayout()' in switch

# Spy on UIView.isHidden using the same method as the live ticket. The 5→4
# change follows the simulator's first legal Cat drop on the seed 227 route.
probe = """
final class Lamp {
    var writes = 0
    var isHidden = true { didSet { writes += 1 } }
}
final class Ticket {
    var lights: [Bool] = []
    let lanterns = (0..<8).map { _ in (dim: Lamp(), lit: Lamp()) }
    var layouts = 0
    func setNeedsLayout() { layouts += 1 }
    func showLanterns(""" + switch + """
    }
    func send(_ next: [Bool]) {
        showLanterns(next)
        lights = next
        for (i, pair) in lanterns.enumerated() {
            precondition(pair.dim.isHidden == (i >= next.count || next[i]))
            precondition(pair.lit.isHidden == (i >= next.count || !next[i]))
        }
    }
}
let t = Ticket()
t.send([true,false,true,true,false,false,true,true])
for pair in t.lanterns { pair.dim.writes = 0; pair.lit.writes = 0 }
t.send([false,false,true,true,false,false,true,true])
precondition(t.layouts == 1)
let writes = t.lanterns.map { $0.dim.writes + $0.lit.writes }
precondition(writes == [2,0,0,0,0,0,0,0])
t.send([true,false,false])
t.send([])
for mask in 0..<256 {
    t.send((0..<8).map { (mask & (1 << $0)) != 0 })
}
precondition(t.layouts == 4)
"""
if shutil.which('swiftc'):
    with tempfile.TemporaryDirectory() as folder:
        path = Path(folder) / 'main.swift'
        binary = Path(folder) / 'ticket'
        path.write_text(probe)
        subprocess.run(['swiftc', '-swift-version', '5', str(path), '-o', str(binary)], check=True, timeout=90)
        subprocess.run([str(binary)], check=True, timeout=15)
    print('PASS Concert ticket · one pip at tick 11760, cast changes and all 256 light states')
else:
    print('SKIPPED compiled Concert ticket probe requires swiftc')
