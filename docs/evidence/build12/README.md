# Seat Swarm 0.9.0 (12) · Release checks

The [Build 11 manifest](build11.sha256) pins [295a69e](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/295a69e6d6c964a2ad042200ab376afe317ffd0d). The installed audio, rollback bank and 48 stops must match that revision. The current [gallery](../../Captures/manifest.json) names the production source. The following observations explain the fixes and the conditions for release.

## Rush Commuter

The [installed preset](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50360114924/job/155359684225) had 11 requests. The first five waited at most 0.128 ms. The last six waited 12.013, 11.910, 22.859, 75.753, 95.368 and 85.164 ms at ticks 384–385. This rules out the opening stem preparation as the source of that burst. The trace showed a 42.3 ms gap ahead of a player start and another 21.0 ms after the next wait. Build 11 did not identify the individual cues in that log.

The winning move could start a decoder, immediately preempt it, then seek the cadence ahead of later requests. Build 12 collects that update’s commands until the ticket has drawn, applies the existing priority rules and starts only voices still admitted. It retains every request timestamp. The Swift control checks ordered admission and the two-voice limit. N1 still rejects all eleven original samples as a group.

Each new Rush trace contains the original audioWait array plus cueTrace and audioWork on the same clock. RG-4 logs the name, tick, elapsed time and preceding spans for every wait. The three existing RG-4 runners still require all seven routes apiece. Preset A remains installed. The runner stops at a failed A gate.

## Ask to Buy

In [iOS 27.2 suite 2](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50360114924/job/155359684112), the app claimed transaction 0 at purchase time 1797620267.313 before simulated approval. Stop 9 opened early. The same key remained unfinished at teardown. The test reported 16/17 cases and 12/13 settlement checks. The precise StoreKit publication order was unobserved.

Previously a missed queue lookup could consume the finish key. Updates now check verified ownership and the queue. A direct sale can wait briefly for publication. The owner checks for competing deliveries after suspension, and only the queued receipt can claim the finish. Revocations still apply immediately. Tests log unfinished keys around approval, retain the original settlement window and join listeners before resetting the test history.

A local Swift test double exercised early approval events, delayed publication, a direct sale, duplicates and revocation. The control finished once. Omitting the finish left one transaction and triggered the original assertion. The hosted N2 mutation requires that specific failure and matching unfinished key. Both 26.2 and the newest required runtime must complete all nine observations. A local test double cannot establish that result.

## Wedding entry

The [audit](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50371186967/job/155398232747) recorded 100.666 ms of app CPU on Wedding frame zero. The measured span between callbacks accounted for 100.331 ms. The audio dispatch peak was 0.107 ms. No named main-thread task over 2 ms overlapped that interval, so the exact renderer operation remains unresolved.

Across the 21 earlier short traces, all four runs without a prior scene update exceeded 33 ms in frame zero. All 17 with one or two prior updates stayed within budget. On attachment, the app now times the initial render from didFinishUpdate through the next update as “Entry first presentation”. The room clock stays stopped while SpriteKit draws the initial state. The entry path applies to normal play. The replay driver, frame clock and graders are unchanged. N3 still rejects the recorded 545-interval sample.

## Release decision

Use the three Actions results on the same evidence commit. Check the two StoreKit matrices, six five-minute profiles, 21 route traces and all six RG-5 jobs. A missing or failing result leaves the automated decision open. Physical play, sandbox purchase, Instruments and listening tests LT-7 through LT-11 remain with Simon.
