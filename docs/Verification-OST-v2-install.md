# Seat Swarm · OST v2 installation

**0.9.0 (11) · December 18, 2026.** This candidate installs the 22 edits Simon requested. The iPhone listening sheet and release decision remain open.

| Revision | Where to verify |
| --- | --- |
| Delivery branch | [release-ready](https://github.com/SY227/SeatSwarm_iOS_v0_1/tree/release-ready) |
| Build 10 input | [b2d4f18](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/b2d4f18d8e9f9d3fe485121400b85bf8bc5e7dea) · [original checksums](evidence/ost-v2-install/build10.sha256) |
| Gallery source | The Build 11 [capture manifest](Captures/manifest.json) records the exact source SHA. Check the build field before using it. |
| Gallery commit | [History of the manifest](https://github.com/SY227/SeatSwarm_iOS_v0_1/commits/release-ready/docs/Captures/manifest.json). The Build 11 gallery must immediately follow its source. |

## Acceptance record

[Preflight](evidence/ost-v2-install/preflight.log) includes local Build 10 runs, the same revision’s hosted Swift check and the required failed v2 identity check before the swap. Local Linux lacked Swift. The previous hosted run establishes only the starting point. Read the final Actions results alongside this source record.

| Gate | Source evidence or required observation |
| --- | --- |
| INV-189 | **Pass.** [Approved hashes](evidence/ost-v2-install/approval.json) match 22 installed AAC files and the manifest. The other 50 sound files consist of 49 unchanged payloads and the updated manifest. All 17 cue and call entries are unchanged. |
| INV-190 | **Pass.** [210 of 210 checks](evidence/ost-v2-install/loudness.log). No clipping in the 22 tracks, introductory pair or 36 mixes. |
| INV-191 | **Pass.** [16 loops and six quotes](evidence/ost-v2-install/loops.csv). The loudest final 3 ms measured −91.972 dBFS. Correlations range from 0.9940 to 0.9985. |
| INV-192 | **Native gate.** RG-4 grades three concert and three stress profiles. Each preset also runs a solved Rush wave on a concert runner. Require zero stale cues, player builds, art misses and renders during play. Check p99 ≤ 50 ms, maximum ≤ 150 ms, app CPU p95 ≤ 16.7 ms and peak ≤ 33 ms. Only the exact existing Core Audio diagnostic is allowed. |
| INV-193 | **Native gate.** Require calm, ripple, finale, duck and recovery, with zero unsafe gain events. [Portable negative controls](evidence/ost-v2-install/runtime-controls.log) test the grader. They cannot establish simulator behavior. |
| INV-194 | **Pass.** [Restore and reinstall](evidence/ost-v2-install/static-and-mutants.log) reproduced both banks exactly. |
| INV-195 | [Distribution check](../ci/ost_scope.py) compares every indexed payload with the Build 10 inventory and rejects unexpected files. The only change inside app is the 23 approved Drive paths. |
| INV-196 | **External gate.** Check all three delivery runs below on the same SHA. The source commit cannot certify a later workflow result. |
| INV-197 | [G3](../ci/upgrade_gallery.py) checks the 13 Release JPEGs and production fingerprint. On a release-ready push it also checks the parent and restricts the gallery commit. |
| INV-198 | **Pass.** [All four configurations](../ci/release_identity.py) use 0.9.0 (11). The bundle, Full Journey non-consumable and US $5.99 price are unchanged. |

## Levels

The [full table](evidence/ost-v2-install/loudness.csv) includes target and decoded durations, clipped sample counts and outcomes. Each entry below gives integrated LUFS followed by true peak in dBTP. The music band is −24 to −22 LUFS and the peak ceiling is −6 dBTP. The duration tolerance is strictly less than 45 ms.

| Venue | Base · 96 s | Color · 96 s | Sting · 4 s |
| --- | ---: | ---: | ---: |
| Bus | -23.1 / -8.9 | -23.0 / -9.1 | -22.8 / -9.1 |
| Cafe | -23.0 / -8.9 | -23.0 / -9.4 | -23.1 / -10.5 |
| Theater | -23.2 / -10.8 | -23.1 / -7.8 | -23.0 / -11.0 |
| Wedding | -23.1 / -9.5 | -23.1 / -11.0 | -23.0 / -12.6 |
| Ferry | -23.0 / -9.4 | -23.2 / -9.3 | -22.9 / -13.8 |
| Concert | -23.1 / -7.9 | -23.0 / -9.7 | -23.1 / -10.5 |

| Track or pair | Seconds | LUFS / dBTP |
| --- | ---: | ---: |
| opening | 30 | -23.1 / -8.5 |
| joy | 96 | -23.1 / -10.3 |
| lanternNight | 60 | -23.0 / -8.6 |
| quietRideHome | 45 | -23.0 / -11.3 |
| firstBus | 30 | -23.2 / -8.7 |

The two gain columns show the color and joy weights. Base uses the remaining power.

| Color | Joy | Bus | Café | Theater | Wedding | Ferry | Concert |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 0.42 | 0 | -23.2 / -9.2 | -23.1 / -9.1 | -23.2 / -10.1 | -23.2 / -9.4 | -23.0 / -10.1 | -23.1 / -8.8 |
| 0.42 | 0.48 | -23.2 / -9.3 | -23.1 / -9.8 | -23.2 / -10.0 | -23.2 / -10.0 | -23.1 / -9.2 | -23.1 / -8.6 |
| 0.61 | 0 | -23.2 / -9.7 | -23.1 / -9.3 | -23.2 / -10.0 | -23.2 / -9.1 | -23.1 / -9.9 | -23.0 / -9.2 |
| 0.61 | 0.48 | -23.2 / -9.3 | -23.1 / -10.2 | -23.2 / -9.8 | -23.2 / -9.9 | -23.1 / -9.9 | -23.1 / -9.2 |
| 0.28 | 0 | -23.2 / -8.9 | -23.1 / -8.9 | -23.2 / -10.3 | -23.1 / -9.8 | -23.0 / -9.6 | -23.1 / -8.3 |
| 0.28 | 0.48 | -23.2 / -9.5 | -23.1 / -9.9 | -23.2 / -10.1 | -23.2 / -9.9 | -23.1 / -9.1 | -23.1 / -8.6 |

### Duration check on Ubuntu

[RG-1 on 5e2c4f4](evidence/ost-v2-install/ffmpeg-clock.log) rejected the unaltered ferry sting at 3.90 s and several full mixes at 95.90 s. FFmpeg 6.1.1 reported the start of the last 100 ms EBU block as the progress time. The checker now counts PCM frames after the loudness filter. The [regression](../tests/regressions/OSTDuration.py) requires a complete four-second clip to pass with a 3.90 s progress time and a short clip to fail even when progress says 4.00 s. The audio bytes, EBU settings, peak limit and 45 ms tolerance are unchanged.

## Negative controls

All six temporary changes were rejected by the intended [checks](evidence/ost-v2-install/static-and-mutants.log). Only the signal controls were re-encoded. No processed copy entered the app.

| Control | Rejection |
| --- | --- |
| v1 opening left installed | INV-189, wrong SHA-256 |
| Ferry sting raised by 4 dB | INV-190, −19.1 LUFS |
| Opening cut during an active phrase | INV-191, final 3 ms at −15.774 dBFS |
| FLAC master added | RL-18, prohibited format |
| Stray AAC added | RL-17, unapproved entry |
| Opening removed | RL-17, missing entry |

## Transition choice

**Keep A.** In the [21 offline comparisons](evidence/ost-v2-install/swarm/README.md), A and C tied at 8.563 dB for the largest adjacent 50 ms level change. B reached 10.802 dB. C improved the modeled call margin by 2.831 dB but offered no transition improvement. The tie rule preserves the current player and duck settings. B and C remain disposable test patches only. The live comparison runs the same six venues and Rush on the simulator and stores its observations in the three RG-4 concert artifacts.

## Verification and CI

Run `make ost-install-check` on a clean extraction with FFmpeg, ffprobe and Python 3 with NumPy. Logs and measurements go under `.ios-build/ost-install/`. Linux reports Apple-only collection as skipped. Run `make upgrade-check` for the full suite. The three [historical checks](evidence/ost-v2-install/historical.log) validate the original audition and selection records in an isolated, hash-verified copy. The Drive meter runs on the current installation. The older reports describe v1.

- [Seat Swarm release checks](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/workflows/clarity.yml?query=branch%3Arelease-ready) include the upgrade, native profiles, StoreKit, layout, variant comparisons and replays.
- [Ride verification](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/workflows/verify.yml?query=branch%3Arelease-ready) includes Swift, iOS compilation and the G3 gallery.
- [Day-one unlock](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/workflows/unlock.yml?query=branch%3Arelease-ready) checks the payment boundary, hosted tests and both historical music commands.
- The dedicated [OST](../.github/workflows/ost.yml) and [integration](../.github/workflows/ost-integration.yml) workflows do not run on release-ready pushes. Listening remains open regardless of automated results.

## Simon’s iPhone listening pass

Use a working copy of [listening.csv](ost/integration/listening.csv). Keep the blank original with the archive. Each D36 row identifies an installed v2 file. LT-11 identifies the installed manifest. Complete the listener, device, date, result and notes columns after listening.

1. At 50% speaker volume, hear two full loops in each venue. Note clicks, gaps and level jumps. Repeat on headphones or AirPods. Check rider calls, swaps, Rush and quiet frowns, especially the concert frown and café crossing.
2. LT-7 covers key clashes against joy and the original sting. Automatic key review is unresolved for 21 of 22 edits. Only joy cleared it. For LT-8, check phrase order in 06/07, 12/13 and 18/19. Use LT-9 for vocals, erhu and requested instruments.
3. Use LT-10 for each listening route, transition and sting. Confirm that Lantern Night and Quiet Ride Home carry into the return menu. Use LT-11 for the silent switch, interruption, background and return, and both audio toggles.
4. Record D36 one track at a time. Confirm the proposed build number before release. If a track fails, Simon decides whether to approve an individual replacement or restore the full bank.

## Rollback

Run `make ost-revert-check` to exercise the complete rollback in a temporary directory. For an actual local rollback on a separate working copy, run `python3 -B ci/ost_approval.py restore`. It validates the complete installed set, restores the 22 original files from `assets/ost-v2/v1/` and reproduces the [original manifest](evidence/ost-v2-install/manifest-v1.json). Run `python3 -B ci/ost_approval.py install` to return that copy to the approved v2 set. A v1 or mixed tree must fail Build 11 identity checks. Use the original Build 10 revision for a complete pre-installation release.
