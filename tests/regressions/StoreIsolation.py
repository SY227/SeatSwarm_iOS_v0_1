"""The cold checkout must not race an old launch or a reused StoreKit test history."""
from pathlib import Path
import csv
root = Path(__file__).resolve().parents[2]
with (root/'docs/evidence/build10/a44f459/store-27.2.csv').open() as f:
    rows = list(csv.DictReader(f))
assert len(rows) == 10 and rows[0]['result'] == 'PASS'
assert [r['result'] for r in rows if r['selection']=='full'] == ['FAIL']*3
assert sum(13-int(r['settlements']) for r in rows if r['selection']=='full') == 4

def guard(app, tests):
    start = app.split('func start()')[-1].split('private func observeUpdates')[0]
    request = app.split('func request(restore: Bool)')[-1]
    assert 'startup = Task' in start and 'await startup?.value' in request, 'Checkout can race an in-flight launch'
    assert request.index('await startup?.value') < request.index('try await purchase(pass)')
    assert 'await observer.value' in app and 'observer.cancel()' in app
    assert 'for task in finishes.values { await task.value }' in app
    teardown = tests.split('addTeardownBlock {',1)[1].split('session.resetToDefaultState()',1)[0]
    assert 'await PassStore.closeTestHistory()' in teardown
    assert teardown.index('await PassStore.closeTestHistory()') < teardown.index('session.clearTransactions()')
    setup = tests.split('private func waitForCatalog')[1].split('private func gated')[0]
    assert 'Transaction.unfinished' in setup and '!outstanding' in setup and 'Transaction.all' in setup
    assert '.finish()' not in tests and 'Self.session = session' in tests
    assert 'XCTAssertTrue(gated(store))' in tests.split('func testPendingThenApproved()')[1].split('try session.approve')[0]

app=(root/'app/PassStore.swift').read_text()
test=(root/'SeatSwarmStoreTests/PassStoreTests.swift').read_text()
guard(app, test)
for edit in ('await startup?.value', 'observer.cancel()', 'await PassStore.closeTestHistory()', 'Transaction.all'):
    try:
        guard(app.replace(edit,''),test.replace(edit,''))
    except AssertionError:
        continue
    raise AssertionError(edit)
print('INV-166 isolation PASS · 27.2 failure fixture and four lifecycle controls verified')
