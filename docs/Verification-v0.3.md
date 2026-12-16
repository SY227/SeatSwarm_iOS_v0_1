# Diorama Drive · Build 3 verification

December 15, 2026 · `0.3.0` · [v0.3](https://github.com/SY227/SeatSwarm_iOS_v0_1/tree/v0.3)

## Automated results

The [Swift run](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/49709452895) used the updated 48-stage catalogue, bakery preference, campaign witnesses and simulation in this package. A subsequent [rendering run](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/49710290572) replaced the texture loader, added the preview recording and included a local StoreKit test scheme. The first run's screen captures predate the texture fix.

| Check | Measured result |
| --- | --- |
| Swift 6.0.3 · [make verify](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/49709452895/job/153126112448) | 77 release tests passed. The classic traces and all 48 room recordings matched. Both 48-stage compatibility campaigns finished. |
| [Extended tests](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/49709452895/job/153126112505) | 77 passed with DEEP=1. |
| [Mutation suite](../swarm/reports/mutations.md) | 47 of 47 changes detected, zero survivors or infrastructure errors. |
| [Stage swarm](../swarm/reports/stages.md) | 24,000 sessions, 500 per stage. All 32,600 minimum-swap windows passed across both guard settings. Zero blocks and zero faults across 687,896 improvement probes. |
| [Classic stress test](../swarm/reports/nightly.md) | 5,000 sessions of 18,000 ticks per guard setting. Zero unresolved searches, stalls or latency and invariant failures. |
| [Stage curve](../tools/check_curve.py) | 40 of 48 stages in the 4–12 swaps per minute band. All guarded greedy floors and random-bot gaps passed. All nine world cues have picture and sound bindings. |
| [Geometry model](../ci/diorama.py) | 479,995 of 480,000 painted cushion samples mapped to the intended seat in the SE layout. The lowest stage accuracy was 99.99%. Four viewport profiles checked. |
| [Rider model](../ci/readability.py) | Eight of eight passed. Silhouette overlap ranged from 0.589 to 0.789, grayscale difference from 21.18 to 32.53 at 96 pixels. Minimum modeled SE height was 44.42 points. |
| [Audio measurements](../tools/audio/Loudness.log) | 207 of 207 checks passed. The 59 music and mix samples measured −23.4 to −22.8 LUFS with a maximum true peak of −8.7 dBTP. The voice bank contains 128 distinct calls. |

The geometry tests sample the painted seat pads. They do not model a player's hand. The readability test composites the existing RGBA riders with the new pose transforms on gray. It does not establish that players identify the emotions correctly. The [test register](invariants.md) lists the checks for INV-01 through INV-43.

### Scoring and compatibility

The old campaign runner intentionally retains its weighted happy-time ending for compatibility. It recorded 428,940 of 469,620 ticks in happy rooms on the solver path and zero on the idle path. Build 3 awards lanterns in the live journey and uses 100 out of 144 for Lantern Night. Journey tests cover both sides of that threshold, replay bests, migration and the return to the map. The stage sampler runs each stage to its cap for comparison. Tutorial scoring uses the shorter four-second settle window, producing 59% for gold and 54% for silver. The one-swap tutorial's full-cap median was 97.95%, above the planned early-game range. That exception avoids an almost unattainable tutorial award.

## Simulator evidence

The first native tour produced red placeholder textures in all six venues, despite passing the replay and UI hierarchy checks. The old runtime atlas used extensionless names. Build 3 now caches each venue's rendered images as direct SpriteKit textures and preloads them together. The [capture check](../ci/check-capture.py) rejected all six faulty overview images. All eight new iPhone 17 Pro Max screenshots passed the same pixel check, including the six corrected venue overviews. The [gallery](Diorama/) contains reduced-size copies.

The [clean simulator build](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/49710290572/job/153128924282) ran Xcode 26.6 on an iPhone 17 Pro simulator with iOS 26.5. Both Debug and Release completed the 18,600-tick replay with hash `20ec41eedc13b23c`. Both galleries were inspected, 27 screens each. The checks include pause visibility, seat geometry, room labels and the three zoom levels for each venue. The [same source](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/49710290572/job/153128924016) passed all 77 portable tests after the rendering fix.

| Concert sample | Frames | Duration | Median | 95th percentile | Peak | Above 25 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Debug | 246 | 4.19 s | 16.67 ms | 16.67 ms | 64.16 ms | 2 |
| Release | 247 | 4.21 s | 16.67 ms | 16.67 ms | 56.79 ms | 3 |

The [iPhone 17 Pro Max recording](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/49710290572/job/153128924414) checked one committed tutorial exchange and an all-happy room. Its eight landscape captures measured 2868 × 1320. The simulator recording dropped frames during scene changes. Treat the edited preview as a gameplay illustration. It is unsuitable for timing measurements.

## Device and human checks still open

No physical iPhone or iPad measurements or first-time player sessions were collected. The [playtest](Playtest.md) covers five-minute performance and thermal measurements, the silent switch, Bluetooth, interruptions, haptics, VoiceOver, iPad window resizing, the first swap and emotional readability. A zero-volume radio control uses output volume and cannot detect every silent-switch state. StoreKit is wired for an eight-stage free chapter and a one-time unlock. The local $5.99 product is a test fixture. Real storefront setup, purchase and restore testing remain open.

## Scope of this build

The fixes ship together in Build 3 without a separate 0.2.1 release. The renderer uses generated cutaway layers at a 2,532-pixel base width and existing painted backgrounds. It reuses the original crossing plates and adds a separate concert treatment. The full repaint at 3,300 pixels, newly drawn 768-pixel rider poses, a neighbor-only wedding aisle rule and shifting windward spray are deferred. The ferry currently uses fixed draft locations. The iOS source ZIP is for local building and testing. It contains no signing credentials or signed application.
