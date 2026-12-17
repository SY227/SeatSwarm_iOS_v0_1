# Seat Swarm · OST v2 integration

**December 16, 2026 · Listening build**
[Listening room](ost/integration/Listen.html) · [Instructions](ost/integration/README.md) · [Decisions](decisions.md) · [Manifest](ost/integration/manifest.json) · [Acceptance](ost/integration/acceptance.csv)

**The game plays the 22 Build 6 tracks.** All 16 Suno selections have length-matched edits, and the six sting cuts use those new leads. The 22 edits and their 24-bit FLAC masters are available for comparison. No one has signed off on the sound on a phone. Only cue 20 cleared both automatic key tests.

## 1. Delivery

The [integration branch](https://github.com/SY227/SeatSwarm_iOS_v0_1/tree/ost-v2-integration) starts at [db0c63a](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/db0c63ae2a91f575ff859753a87064a627b9f419). The outer ZIP digest and final commit accompany delivery because they depend on the finished tree. The self-contained archive includes [SHA256SUMS](../SHA256SUMS). No protected branch, release tag or installed app asset changed.

The [baseline](evidence/ost-v2-integration/baseline.log) compares the unchanged player and 22 installed files with the 16 inputs. The [final run](evidence/ost-v2-integration/final.log) decodes the staged edits and verifies the actual selection. A passing integration test means the player receives an approved source or the verified fallback. Listening can remain open for an unselected edit.

## 2. Invariants

| Gate | Before integration | Final result and evidence |
| --- | --- | --- |
| INV-120 | Missing selector | Pass. [22 rows](ost/integration/manifest.json) with 16 keeper lineages. Stings inherit the parent’s URL, take and source hashes. |
| INV-121 | No decision sheet | Pass for installed choices. 0 v2 selected. [Forced selection rejected](evidence/ost-v2-integration/mutations.log). |
| INV-122 | 22 original music and 49 other assets | Pass. [Original bank](../assets/ost-v2/v1/) matches the 22 pinned hashes. The 49 remaining audio files are unchanged. |
| INV-123 | 22/22 shipped and 16/16 input | Pass. 22/22 edited stereo AAC, 32 kHz, within 10% of 64 kbps. [Probes](ost/integration/measurements.csv). |
| INV-124 | 22/22 shipped and 16/16 matched inputs | Pass. Edits −23.2 to −22.8 LUFS. Highest true peak −7.8 dBTP, no clipped samples. |
| INV-125 | 1/16 matched inputs above floor in D | Open on 21/22 edits. Cue 20 passes the automatic test. Original selection retained. [Calibration](ost/integration/key-method.md). |
| INV-126 | 0/16 matched input lengths | Pass for 22 edit lengths. Exact presentation spans. Opening and quiet ending decode with 16 and 24 ms of packet padding. Musical downbeats still need LT-10. |
| INV-127 | 13 shipped stems synchronized, input group fails | Pass for installed set. All 13 edits decode to 96 s. Audible alignment of independently performed parts is open at LT-10. |
| INV-128 | 16/16 shipped joins, 12/16 supplied joins | Pass for 16 edited loops. Each boundary step is within its own channel limit. Last 3 ms at or below −45 dBFS. |
| INV-129 | Shipped 6/6, no supplied cuts | Pass for all six selected quotes. All six new cuts exceed 0.6. LT-8 remains open on three new pairs. |
| INV-130 | −6 dB, 2 cues, 46 ms | Pass for preservation. Frown −15.727 and chain3 −25.294 dBFS RMS are unchanged. The separate INV-110 defect remains open. |
| INV-131 | No independent rollback bank | Pass. [Selected and reverted builds](evidence/ost-v2-integration/selected.log) reproduce the original Drive manifest and all its file hashes. |
| INV-132 | Seat Swarm, six venues, 48 stops | Pass. 165 production files outside Sound match. Scope and existing iPhone, SE and iPad frames pass. No music UI added. |

[Input and original measurements](evidence/ost-v2-integration/baseline.csv) · [60-file audit](ost/integration/measurements.csv) · [Original score checks](evidence/ost-v2-integration/preservation.log) · [210/210 loudness checks](evidence/ost-v2-integration/drive.log) · [CI](../.github/workflows/ost-integration.yml)

## 3. Source and edit by cue

All edits passed the format, file level, duration and applicable boundary tests. Each remains unapproved. K means key review, P means performed phrase order, G means the shared pulse still needs listening. Every cue also requires its applicable listening rows and a separate D36 decision. An empty automatic key concern does not grant approval.

| Cue | File and take | Active | Edit key / share | Open | Proposal |
| --- | --- | --- | --- | --- | --- |
| 01 | opening.m4a · [A](https://suno.com/song/27afa074-9158-4890-a4a0-669a82d4136b) | v1 | C# major / 0.634 | K | Trim 0 s, pad 0.28 s, fade last bar, -6.2 dB. |
| 02 | base-bus.m4a · [C](https://suno.com/song/96c5dc89-9733-41a9-9c86-d4eba819d34b) | v1 | C# minor / 0.601 | K G | Trim 0.145 s, repeat 60–62 s, pad 0.265 s, fade last bar, -7.1 dB. |
| 03 | color-bus.m4a · [B](https://suno.com/song/d9f6b615-2284-4b01-8bb8-e5ade4a7b3e1) | v1 | C# minor / 0.626 | K G | Trim 0.135 s, repeat 58–70 s, trim tail 1.505 s, fade last bar, -7.7 dB. |
| 04 | sting-bus.m4a · via 03 [B](https://suno.com/song/d9f6b615-2284-4b01-8bb8-e5ade4a7b3e1) | v1 | C# major / 0.620 | K | Cut 0–4 s from 03, 9 ms edges, +2.9 dB. Preserve the 2.80–4.00 s tail. |
| 05 | base-cafe.m4a · [A](https://suno.com/song/6cae80e8-8b1c-446c-8b83-30713a73c01b) | v1 | F# minor / 0.643 | K G | Trim 0.06 s, repeat 74–76 s, trim tail 0.14 s, fade last bar, -7.6 dB. |
| 06 | color-cafe.m4a · [A](https://suno.com/song/cc6badaf-168a-4fb1-b851-2b2543d64ac1) | v1 | F# major / 0.624 | K P G | Trim 0.15 s, repeat 76–78 s, pad 0.63 s, fade last bar, -7.6 dB. |
| 07 | sting-cafe.m4a · via 06 [A](https://suno.com/song/cc6badaf-168a-4fb1-b851-2b2543d64ac1) | v1 | F# major / 0.625 | K P | Cut 8–12 s from 06, 9 ms edges, +0.9 dB. Preserve the 2.80–4.00 s tail. |
| 08 | base-theater.m4a · [A](https://suno.com/song/c30b61a5-35da-4180-ad08-061cc0779a9d) | v1 | D major / 0.718 | K G | Trim 0.14 s, pad 1.22 s, fade last bar, -7.5 dB. |
| 09 | color-theater.m4a · [C](https://suno.com/song/199b4b4b-c623-4b80-aa92-c734d7799be9) | v1 | C# major / 0.638 | K G | Trim 0.145 s, repeat 86–88 s, pad 0.465 s, fade last bar, -7.6 dB. |
| 10 | sting-theater.m4a · via 09 [C](https://suno.com/song/199b4b4b-c623-4b80-aa92-c734d7799be9) | v1 | C# major / 0.636 | K | Cut 32–36 s from 09, 9 ms edges, +0.4 dB. Preserve the 2.80–4.00 s tail. |
| 11 | base-wedding.m4a · [B](https://suno.com/song/83680f77-bf3e-404a-8fa8-593ece8f9ae1) | v1 | F# minor / 0.673 | K G | Trim 0.14 s, repeat 28–30 s, trim tail 0.66 s, fade last bar, -7.1 dB. |
| 12 | color-wedding.m4a · [A](https://suno.com/song/b4544f0e-6dae-4ada-ac3d-a7db0a462281) | v1 | E major / 0.688 | K P G | Trim 0.08 s, repeat 80–82 s, pad 0.48 s, fade last bar, -8.1 dB. |
| 13 | sting-wedding.m4a · via 12 [A](https://suno.com/song/b4544f0e-6dae-4ada-ac3d-a7db0a462281) | v1 | C# minor / 0.662 | K P | Cut 48–52 s from 12, 9 ms edges, -0.6 dB. Preserve the 2.80–4.00 s tail. |
| 14 | base-ferry.m4a · [D](https://suno.com/song/67c32c7f-1583-41c2-9e62-7bba9cb46253) | v1 | F# major / 0.657 | K G | Trim 0 s, pad 1.2 s, fade last bar, -8.6 dB. |
| 15 | color-ferry.m4a · [A](https://suno.com/song/d266c514-d79b-4fba-91f7-b13afc295d31) | v1 | C# minor / 0.625 | K G | Trim 0.1 s, repeat 76–78 s, pad 0.74 s, fade last bar, -7.9 dB. |
| 16 | sting-ferry.m4a · via 15 [A](https://suno.com/song/d266c514-d79b-4fba-91f7-b13afc295d31) | v1 | C# major / 0.652 | K | Cut 64–68 s from 15, 9 ms edges, +3.5 dB. Preserve the 2.80–4.00 s tail. |
| 17 | base-concert.m4a · [C](https://suno.com/song/08705177-528a-4a48-93ca-596d1c89be27) | v1 | C# major / 0.618 | K G | Trim 0.07 s, repeat 68–72 s, pad 1.11 s, fade last bar, -7.2 dB. |
| 18 | color-concert.m4a · [A](https://suno.com/song/eed69fb9-0be9-4673-b802-914d9914275a) | v1 | C# major / 0.597 | K P G | Trim 0.065 s, repeat 74–76 s, pad 0.065 s, fade last bar, -7.8 dB. |
| 19 | sting-concert.m4a · via 18 [A](https://suno.com/song/eed69fb9-0be9-4673-b802-914d9914275a) | v1 | C# major / 0.575 | K P | Cut 24–28 s from 18, 9 ms edges, +0.0 dB. Preserve the 2.80–4.00 s tail. |
| 20 | joy.m4a · [A](https://suno.com/song/3a922fc8-f9c2-4e66-8397-b1fd5b5d5f08) | v1 | D major / 0.857 | G | Trim 0 s, repeat 84–86 s, trim tail 0.84 s, fade last bar, -5.9 dB. |
| 21 | lanternNight.m4a · [D](https://suno.com/song/e2bcbd09-7d76-4ae7-ab29-424869d66b52) | v1 | C# major / 0.631 | K | Trim 0 s, pad 0.8 s, fade last bar, -7.8 dB. |
| 22 | quietRideHome.m4a · [A](https://suno.com/song/d6217a3c-f1cc-4827-aa31-b8b497ca1b41) | v1 | F# major / 0.719 | K | Trim 0 s, pad 0.2 s, fade last bar, -7.5 dB. |

### Loop and sting checks

[Edit recipes](ost/integration/recipes.json) record the trim, repeated section, gain, detected tempo and grid offset for each take. A 5 ms onset analysis estimates accents against the target bar. It does not prove audible agreement. Edits start with decoded MP3 audio. Repeats use the same performance with 80 ms equal-power overlaps. Silence is confined to padding within the last bar. The edge ramp is 9 ms.

| Loop | Input seconds | Input last 3 ms | Edited last 3 ms | Edit tail RMS |
| --- | ---: | ---: | ---: | ---: |
| 01 | 29.72 | -29.249 | -120.0 | -26.454 |
| 03 | 85.505 | -50.49 | -91.972 | -27.975 |
| 15 | 93.26 | -44.214 | -120.0 | -37.8 |
| 17 | 90.89 | -26.934 | -120.0 | -32.298 |
| 21 | 59.2 | -43.365 | -120.0 | -42.719 |

Levels are dBFS, with a −120 dBFS numerical floor. The seam test compares each channel’s wrap to its 99.9th-percentile step and uses the louder channel at the presentation edge. Tail RMS measures the entire last bar. The last bar can include a fade.

| Lead → sting | Entry | 3.6 s correlation | Last 1.2 s RMS | D46 target for LT-8 |
| --- | ---: | ---: | ---: | --- |
| 03 → 04 | 0 s | 0.998522 | -29.398 | — |
| 06 → 07 | 8 s | 0.995882 | -23.934 | D5 B4 G4 / F#4 A4 |
| 09 → 10 | 32 s | 0.994599 | -24.739 | — |
| 12 → 13 | 48 s | 0.994029 | -25.338 | B4 D5 F#5 / A4 C#5 |
| 15 → 16 | 64 s | 0.996752 | -23.764 | — |
| 18 → 19 | 24 s | 0.994141 | -23.293 | G5 B4 G4 / F#5 |

Each cut lasts 4.000 s. The settlement tail starts at 2.80 s. The 04-over-01 mix measured −23.2 LUFS and −8.7 dBTP on the edit set. Correlation shows a cut matches its lead. It cannot establish that Suno played the prescribed notes.

## 4. Key calibration

The original estimator was described without its source. The [rerun](../tools/ost/key_check.py) decodes mono at 11,025 Hz and folds seven octaves of constant-Q pitch energy into 12 classes. It measures the fraction on D E F# G A B C# and matches major and minor profiles. We used the lowest D-major share among the 16 corresponding Build 6 files, **0.75754 on 17**, excluding the six stings. The supplied floor was 0.78. All 16 supplied top-key labels matched. The D-major edits were 08 at 0.71835 and 20 at 0.85655. Only 20 cleared the recalibrated floor. No pitch shift, respeed or time stretching was used.

## 5. Integration trials

The independent [trial selectors](evidence/ost-v2-integration/swarm/) ran on local branches from the exact db0c63a tree, mirrored as dfd6eba. Its tree ID is `ee1b62c16d51ef7183c0dd2bceb01dfb800e9908`. The common harness and identical input banks were supplied to each checkout. The local SHAs below identify the versioned selector patches. They are separate from the remote integration commits.

| Trial | Installed v2 | Edits | Runtime change | Result | Local SHA |
| --- | ---: | ---: | ---: | --- | --- |
| [A · Unedited files only](evidence/ost-v2-integration/swarm/A.log) | 0 | 0 | 0 | Kept | `7ed2970918f42066aecfeddcf0ea85753864e9dc` |
| [B · Per-file runtime lookup model](evidence/ost-v2-integration/swarm/B.log) | 0 | 0 | 1 | Deleted | `5d0dd6db3bf9ef4629008dbe39d35ce700fd11f6` |
| [C1 · Conformed set](evidence/ost-v2-integration/swarm/C1.log) | 0 | 22 | 0 | Deleted | `b915181a521f467112070c138649e464e6e25ab6` |

All three selectors returned the original 22 paths. A won the tie on edits and runtime change. B exercised valid, stale and missing paths in a runtime model. No alternative Swift player was installed. The C1 branch was removed after [saving its patch and SHA](evidence/ost-v2-integration/swarm/removal.log). Its [masters and AAC comparisons](../assets/ost-v2/v2/) are retained exclusively for listening. C2 was omitted because there was no pitch-shift approval.

## 6. Listening gates

**No human or device listening result has been claimed.** [143 blank records](ost/integration/listening.csv) are linked to exact hashes. [Browser playback checks](evidence/ost-v2-integration/player.log) exercised all 60 sources in both players, a layered seam, the opening, settlement and CSV export. They do not supply a human judgment.

| Gate | Pending evidence |
| --- | --- |
| LT-7 | Simon compares key and clashes against joy and the original sting. |
| LT-8 | Confirm the played order in 06/07, 12/13 and 18/19. |
| LT-9 | Check for vocals, erhu and requested instruments in the 16 keepers and edits. |
| LT-10 | Hear two full loops per venue on headphones and an iPhone speaker at 50%. Check joins, feel and listening notes. |
| LT-11 | On a phone, check silent mode, interruption, background, return and toggles. |
| D36 | Simon’s device decision remains blank for each proposed edit. |

## 7. Release limits

AC-15 through AC-19 and AC-21 through AC-24 pass for the current selection. AC-18 has zero installed v2 files. AC-20 passes the quote measurement and remains open for the performed-order decision. No take was regenerated or removed from the supplied material. The input log lists 64 generations, with media supplied for 16. No account access was used. No merge, release, phone installation, frown adjustment, story or gameplay change was made.

Use [the review and rollback guide](ost/integration/README.md) to repeat the checks. The [integration workflow history](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions?query=branch%3Aost-v2-integration) records the hosted results.
