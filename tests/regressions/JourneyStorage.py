"""Confirm only the intended state is removed, including after a kill during reset."""
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[2]
controller = (root/'app/RideController.swift').read_text()
assert 'func startFromBeginning()' in controller, 'No confirmed reset handler'
code = controller.split('func startFromBeginning()',1)[1].split('private func addControls(',1)[0]
assert 'guard !tour' in code and 'discard.confirm()' in code
assert 'StoryLedger.resetProgress()' in code and 'journal.resetProgress()' in code
assert not any(s in code for s in ['store.', 'PassStore', 'StoreKit', 'Transaction.', 'removePersistentDomain'])
assert 'if reset.pending' in controller and 'journey.resetProgress()' in code
assert 'journey.reset.confirm' in controller and 'Keep my progress' in controller
assert 'func resetProgress()' in (root/'app/Render/Story/StoryLedger.swift').read_text()
assert 'func resetProgress()' in (root/'app/Render/Story/DailyJournal.swift').read_text()

probe = r"""
import Foundation

let base = URL(fileURLWithPath: CommandLine.arguments[1])
let file = base.appendingPathComponent("Journey.json")
let pause = base.appendingPathComponent("PausedRide.json")
let domain = "SeatSwarm.ResetTest." + UUID().uuidString
let prefs = UserDefaults(suiteName: domain)!
defer { prefs.removePersistentDomain(forName: domain) }
let keys = ["seatSwarm.stories.v1", "seatSwarm.album.v1", "didShowJourneyRadio"]
let diagnostics = ["LastRide.json", "Profile.json", "TourReady.txt"].map { base.appendingPathComponent($0) }
func freshProcess() -> JourneyReset {
    JourneyReset(progress: file, paused: pause, defaults: prefs)
}
let before = Data("old data".utf8)
let after = Data("empty data with the same preferences".utf8)
for stop in 0...4 {
    try before.write(to: file)
    try before.write(to: pause)
    for url in diagnostics { try before.write(to: url) }
    for key in keys { prefs.set(true, forKey: key) }
    prefs.set(true, forKey: "seatSwarm.hideJournal")
    prefs.set("purchased", forKey: "unrelated")
    let reset = freshProcess()
    precondition(!reset.pending)
    try reset.prepare(after)
    precondition(reset.pending)
    if stop > 0 { try FileManager.default.removeItem(at: pause) }
    if stop > 1 { prefs.removeObject(forKey: keys[0]) }
    if stop > 2 { for key in keys { prefs.removeObject(forKey: key) } }
    if stop > 3 { try after.write(to: file) }
    let restarted = freshProcess()
    precondition(restarted.pending)
    let payload = try restarted.finish()
    precondition(payload == after && !freshProcess().pending)
    let saved = try Data(contentsOf: file)
    precondition(saved == after && !FileManager.default.fileExists(atPath: pause.path))
    for key in keys { precondition(prefs.object(forKey: key) == nil) }
    for url in diagnostics {
        let bytes = try Data(contentsOf: url)
        precondition(bytes == before)
    }
    precondition(prefs.bool(forKey: "seatSwarm.hideJournal"))
    precondition(prefs.string(forKey: "unrelated") == "purchased")
}
print("INV-211 PASS five interrupted resets, only journey files and three progress keys cleared")
"""
with tempfile.TemporaryDirectory() as temp:
    t = Path(temp)
    (t/'main.swift').write_text(probe)
    subprocess.run(['swiftc', '-swift-version', '5', str(root/'app/JourneyReset.swift'),
                    str(t/'main.swift'), '-o', str(t/'probe')], check=True)
    subprocess.run([str(t/'probe'),str(t)], check=True)
