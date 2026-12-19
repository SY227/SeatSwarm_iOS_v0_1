# D95 · Venue transitions and music ducking

**Keep A for the candidate.** The largest change between adjacent 50 ms windows was 8.563 dB for A and C. B raised the quietest window by 1.165 dB but increased the largest jump by 2.239 dB at the café. C gave the rider call more room while leaving the handoff unchanged. The tie rule favors A. Check the café crossing and the concert frown on the phone. A gain difference alone cannot establish audibility.

| Preset | Crossfade | Rider and frown duck | Largest 50 ms change | Quietest window | Mean call margin | Mean frown margin |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| A · current | 380 ms | −6 dB | 8.563 dB | −36.330 dBFS | +7.245 dB | −4.033 dB |
| [B · longer fade](B.patch) | 600 ms | −6 dB | 10.802 dB | −35.165 dBFS | +7.245 dB | −4.033 dB |
| [C · stronger duck](C.patch) | 380 ms | −9 dB | 8.563 dB | −36.330 dBFS | +10.076 dB | −1.913 dB |

Only A remains in the app. Both controls are reversible patches on the original player. The [PCM study](study.py) applies each in an isolated directory, reads the changed parameters and checks that reversing the patch restores the exact player bytes. It pins the source for the player, allocator, stem policy and tuning. [Measured results](study.log) include all 21 runs. The install checks separately cover the 36 full stem mixes, individual loop boundaries and sting quotes.

## Reproduction

Run from the repository root with Git, FFmpeg and Python with NumPy.

```sh
python3 -Bu docs/evidence/ost-v2-install/swarm/study.py
```

1. Decode the reviewed v2 AAC at 32 kHz. Use the opening at second 4, each venue's sting, then the venue entry bar after a 1.5 s crossing. Rush uses the bus. The player schedules incoming stems 60 ms ahead. Estimate fade levels with linear ramps beginning at playback, preserving the outgoing tail. Compare 14 contiguous stereo RMS windows over the first 700 ms of each change. Use the largest absolute adjacent-window change as the primary measure of the handoff. A natural musical attack can also change this value.
2. Measure a full 96 s loop at lead 0.42 and half comfort. The six distinct mixes range from −23.2 to −23.0 LUFS. Their maximum true peak is −8.7 dBTP. The wrap column is an absolute sample step. The tail column is the louder channel's last 3 ms RMS with a −120 dBFS display floor. Neither rejected patch changes the looping source.
3. In a separate nine-second window at the venue entry, trigger the first uneasy cat take at tick 60, the frown at 180 and chain three at 240. Use player gains 0.82, 0.12 and 0.8, respectively. Apply the 46 ms attack and 340 ms release to the music. The ripple lasts 1 s. Model a change from half to full comfort at tick 385. Resolve at 420 in campaign and 385 in Rush using the final 1.2 s of the corresponding sting. Dynamic LUFS and peak columns describe this short ducked excerpt. INV-190 applies to the full unducked music. The margin is cue RMS minus music RMS over that cue. The frown stays below chain three in the separate INV-110 test at both chain gains.
4. As a sensitivity check, place an isolated frown at the 57 nominal landings from the golden drop timelines for stops 1, 9, 17, 25, 33 and 41, plus the first Rush landing. Account for the entry offset and lead changes across laps. The median margin rises from −4.757 dB with A to −2.612 dB with C. These forced probes do not predict how often a real player would hear a frown.

## Release simulator

The [live comparison](live.sh) runs each candidate through the same six campaign stages and a solver-verified bus Rush wave with seed 227. The Release simulator app drives the normal audio queue and scene clock. A reuses the Concert binary. B and C each rebuild their control player incrementally in the same job’s DerivedData. The simulator also generates its own ambient events, calls and actual comfort fractions. Offline measurements cannot certify queue wait, stale cues, frame timing, duck recovery, Core Audio diagnostics or listening quality.

```sh
bash docs/evidence/ost-v2-install/swarm/live.sh .ios-build/ost-swarm
```

The three RG-4 concert jobs run A, B and C separately after recording their unmodified concert. Each uploads its seven traces under `performance-ost/`. The summary job checks all 21 rows together. All 21 measurements must complete. A numeric budget violation rejects a control. A failure of A, missing measurement or build error fails the job. The three concert and three stress profiles check the retained player separately. Confirm the native job outcomes for the delivered revision before release.

The [first native attempt](first-trial.log) recorded a 69.783 ms peak in B’s wedding entry. The main thread spent 69.166 ms between the first two callbacks. The ferry profile never exported and the C build timed out on the same host. With both the iPad and iPhone simulator booted, the combined screen and audio job reached 40 minutes before A compiled. These incomplete results cannot certify any preset. Each new trial uses one iPhone runner and a fresh process per route. The frame limits, seven routes and six long profiles stay unchanged.
