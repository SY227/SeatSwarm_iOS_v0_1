# Phase 2 source acceptance

[Source 8029db3](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/8029db3def5229a3452df9b74e2348b17162095f) was built from a clean archive. The [native compile](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50249419767/job/154980884184) covered Debug and Arcade. [Swift](source.log) ran 204 tests. The two Rush passes agreed on 1,008 wave witnesses and replay digest 11758942111780959368. The [pacing study](../swarm/pacing/README.md) contains all three candidates and the retained implementation.

The [layout job](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50249419767/job/154980884342) captured both departure boards at four widths, 16 Rush and Remix views including three-stamp fixtures, and 16 standard views with their selected states. The [layout checks](layout.log) were repeated on the downloaded data. The [tour](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50249419767/job/154980884323) recorded 27 Debug and 27 Release screens. Both 18,600-tick replays matched. All 13 JPEGs in the [manifest](manifest.json) have the same source digest.

G1 correctly rejected the previous gallery on this source commit. The evidence-only successor imports the fresh gallery and requests the complete release matrix. Physical verification remains separate.
