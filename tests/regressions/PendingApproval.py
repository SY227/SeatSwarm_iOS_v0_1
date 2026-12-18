"""Build 12. Guard against the premature update from the 27.2 Ask to Buy trace."""
from pathlib import Path
import sys

root = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(root / 'ci'))
import settlement_mutations as mutations
import release_lint

app = (root / mutations.STORE).read_text()
tests = (root / mutations.TEST).read_text()
body = release_lint.function


def check(code):
    listener = body(code, 'observeUpdates')
    assert 'guard await self.published(event) else { continue }' in listener, 'premature grant through updates'
    assert listener.index('await self.published(event)') < listener.index('await self.settle(event)')
    evidence = body(code, 'published')
    assert 'Transaction.currentEntitlements' in evidence and 'await Self.queued(key)' in evidence
    assert 'receipt.revocationDate != nil' in evidence and 'Task.isCancelled' in evidence
    queue = body(code, 'queued')
    assert 'Transaction.unfinished' in queue and '.verified(let transaction)' in queue
    assert 'key.matches(transaction)' in queue and 'key.matches(current)' in evidence
    owner = body(code, 'settle')
    # The 295a69e listener reserved ID 0, date 1797620267.313 before approval.
    # A lookup miss must never consume the right to acknowledge that same key.
    assert 'await settle(result, sale: true)' in body(code.split('#else', 1)[1], 'request')
    assert (owner.index('if let existing = Self.finishes[key]')
            < owner.index('let item = await Self.queued(key, sale: sale)')
            < owner.rindex('if let existing = Self.finishes[key]')
            < owner.index('guard let receipt = item')
            < owner.index('Self.finishes[key] = owner'))
    assert owner.count('await receipt.finish()') == 1
    pending = body(tests, 'testPendingThenApproved')
    assert (pending.index('XCTAssertTrue(gated(store))') < pending.index('session.approveAskToBuyTransaction')
            < pending.index('try await settled()'))
    assert 'XCTAssertTrue(store.finishedIDs.isEmpty)' in pending
    release_lint.unchanged_tests(tests)


check(app)
for fault in ['guard await self.published(event) else { continue }', 'key.matches(transaction)',
              'key.matches(current)', 'if let existing = Self.finishes[key]']:
    try:
        check(app.replace(fault, '', 1))
    except (AssertionError, ValueError):
        continue
    raise AssertionError(fault)
mutant = mutations.mutant(app, 'approval')
assert 'await receipt.finish()' not in mutant
mutations.transcript_controls()
print('PASS four source controls and N2 mutation generated. Hosted approval and failure require StoreKit.')
