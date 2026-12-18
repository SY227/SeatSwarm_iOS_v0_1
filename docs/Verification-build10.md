# Seat Swarm · Build 10 verification

**Release held for verification.** This package contains the Phase 1 foundation for iOS 0.9.0 (10). Simon controls the merge, the release decision and App Store Connect. A version number alone conveys no approval.

[Release branch](https://github.com/SY227/SeatSwarm_iOS_v0_1/tree/release-ready) · [Starting revision](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/758f624250ea7982611acc2462cd3112189d06c8) · [Failing preflight](evidence/build10/preflight.log) · [Evidence index](evidence/build10/README.md)

## Starting blockers

| Check | Evidence on Build 9 | Work in this phase |
| --- | --- | --- |
| StoreKit | [iOS 27.2](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50175412960/job/154734122604) finished 6/9. Two failed full suites left a transaction after the restore-failure case and one after the ticket tap. | One verified settlement owner, an unfinished scan, entitlement settlement, two recovery tests and two deletion mutations. Retain all 15 existing tests and add two. |
| Simulator | Earlier long wall intervals lacked measured render work. The 758f624 series was queued at preflight. | Capture CPU plus wall time for every frame. Charge nested work once. The hardware rule still rejects a long wall interval. |
| Captures | G1 and UG-1 rejected the older ebeac54 manifest. | Rebuild the gallery using G3. Keep the full source fingerprint and the hash of each JPEG. |
| Queue | All five workflows lacked cancellation. | Cancel a superseded push or PR on its own ref. Keep manual and scheduled work independent. |

## Reproduction

Verify the archive with `shasum -a 256 -c SHA256SUMS` inside the extracted project. Use `make release-check` with the pinned Swift version. macOS adds the hosted suites, two mutation tests, native UI checks, 20 Debug and Release replay pairs and three captures in each scene. Each blocking runtime must pass nine isolated runs plus cold cancellation. iOS 26.5 receives no purchase credit for a known setup failure. Each five-minute profile must meet the same audio, artwork and layout rules.

[Settlement study](evidence/build10/swarm/passstore/README.md) · [Decision log](decisions.md) · [Invariant register](invariants.md)

## Progression rule

RG-1 through RG-5, G1 through G3 and UG-1 through UG-5 must all be green on one SHA before work on INV-179 through INV-188 starts. The upgrade entry point is blocked until then. No solver wave count, feel result or editorial rating is inferred from portable tests. Use the evidence index for the latest measured state.

## Manual handoff

Leave the [device worksheet](evidence/build10/device-pass.csv) and [sandbox worksheet](evidence/build10/purchase-pass.csv) blank until the corresponding flows are available and tested on hardware. The worksheets cover the complete requested scope, including gated features. Keep credentials out of both sheets. Confirm [App Store Connect](AppStoreConnect-day-one-unlock.md) and sign both sheets before release.
