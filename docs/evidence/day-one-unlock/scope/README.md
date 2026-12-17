# D54 · What the soundtrack checks cover

[The parent revision](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/bfba55879ee3b448a53b760b2d5c4544a0072133) supplies [the archived checksum list](bfba558.sha256). Its SHA-256 is pinned in [the unlock scope check](../../../../ci/unlock_scope.py). The files ending in `.before` are the original source bytes for the small set of app and project files that this release may change. Each must independently match the parent checksum list.

The old book and integration checks pin the entire app, including the Xcode target list. The new test target and entitlement code necessarily change that digest. The following checks preserve both versions of the evidence.

1. `python3 -B ci/unlock_scope.py check` inspects the **current checkout**. It compares the complete game, settings, soundtrack files, audio tools, soundtrack workflows and StoreKit configuration with their parent digests. Only the explicitly allowed Swift and project paths may differ, and their exact current hashes must match [approved.json](approved.json). Missing, additional and linked files fail the check.
2. During `make ost-check` and `make ost-integrate-check`, the two inventory checks run in a disposable folder with the original app sources restored for those specific paths. Every production file in that folder must match the parent index. The scripts, sounds, stems, original takes, prompts and manifests come from the live checkout. The checker compares the regenerated integration sheet to the frozen original before exporting any CI copy.
3. Current app behavior is tested separately by the unlock tests. Audio routing and the Drive loudness measurements run on the live game files. The historical inventory result alone is insufficient to certify the new ticket, purchase paths or device behavior.

The explicit maintenance command `python3 -B ci/unlock_scope.py --record` records reviewed source hashes for an intentional change to an allowed path. It cannot record a new audio file, content change or OST manifest. Keep this command outside CI. Run the read-only check on the final sources and refresh the project checksum list after reviewing a source change.
