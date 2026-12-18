# Build 10 · Full Journey settlement

**A is the only design retained in the target.** The first comparison measured source-level ownership and offline behavior. [The recorded run](portable.log) also confirms that each alternative applied cleanly in isolation and that removing it restored both Swift files byte for byte. B and C fail necessary conditions before any purchase. No hosted result is inferred from that comparison.

| Design | App finish sites | Test finish sites | Launch | Decision |
| --- | ---: | ---: | --- | --- |
| A · App owns settlement | 1 | 0 | Inspect unfinished transactions, then refresh owned entitlements locally. | Keep for native testing. Purchase and update delivery also enter the same owner. |
| [B · Sync at launch](B.patch) | 1 | 0 | Ask the App Store to sync. Only updates can finish a transaction. | Reject. Launch needs a network operation and cannot recover an outstanding purchase from the local entitlement alone. |
| [C · Test cleanup](C.patch) | 1 | 1 | The app lacks recovery. The test attempts to finish receipts before observing the transaction list. | Reject. The test can conceal the issue reported by the player. |

## Reproduce the checks

Run `python3 -B ci/settlement_mutations.py --portable` from the checkout root. This checks the two mutation sites, exercises the verdict parser against synthetic transcripts and compares A, B and C in temporary directories. Both patch files are examples of rejected changes. Neither should be applied to the working checkout.

On a Mac with the Xcode and iOS 26.2 pair, run `python3 -B ci/settlement_mutations.py`. This uses a disposable copy of the project and the real StoreKit Test fixture. The unmodified host must first pass both new tests, including transaction settlement. Two independent edits then change only the application code.

| Edit | Required XCTest failure |
| --- | --- |
| Remove the launch drain | `testUnfinishedAtLaunchIsSettled` fails the assertion for launch settlement. The test isolates the initial scan from the later refresh and update listener. |
| Restore the old grant-only entitlement scan | `testRefreshFinishesVerifiedEntitlement` fails the assertion for refresh settlement. Ownership remains valid, so a missing grant cannot explain the result. |

Only the designated XCTest assertion counts. A surviving mutant, wrong failure, skipped test, setup error, compile error, timeout or crash fails verification. The runner records logs, source digests, runtime selection and observed verdicts under `.ios-build/settlement-mutations-*/`. The two full runtime matrices, the separate cold probes and the iOS 26.5 setup diagnostic remain independent requirements. See [the red baseline](../../preflight.log) for the Build 9 failures.
