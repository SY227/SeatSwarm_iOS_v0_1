# Seat Swarm OST v2 — Suno keeper picks

16 keepers, one per generated cue (the six stings are cut from their leads, per book p.27). Each cue had four Suno takes (A–D); the pre-pick was the take whose length was closest to target. All 16 pre-picks were measured. **No pre-pick failed a hard invariant** (clipping, a detected click at the seam), so all 16 stay as keepers. Key, tempo, vocals and seam quality still need an ear check, because the measurements are not conclusive (see below).

Labels: **measured** = computed from the audio with ffmpeg/librosa; **needs ear check** = cannot be settled by measurement. Nothing was copied into the repo.

## Picks

| Cue | Role | Game file | Take | Duration (keeper) vs target | Game-ready length vs target | Keeper LUFS → game-ready LUFS (shipped) | Tempo est. | Key estimate | Tail level at end (dB rel.) | Verdict |
|---|---|---|---|---|---|---|---|---|---:|---|
| 03 | Lead | `color-bus.m4a` | B [link](https://suno.com/song/d9f6b615-2284-4b01-8bb8-e5ade4a7b3e1) | 85.64 s vs 96 s (-10.36) | 85.50 s (-10.49) | -15.4 → -23.0 (-23.0) | 90.0 / 90 BPM (UNSURE) | C# minor (WARN) | -27.5 (PASS) | WARN |
| 06 | Lead | `color-cafe.m4a` | A [link](https://suno.com/song/cc6badaf-168a-4fb1-b851-2b2543d64ac1) | 93.52 s vs 96 s (-2.48) | 93.37 s (-2.63) | -15.4 → -23.0 (-23.0) | 90.0 / 90 BPM (PASS) | F# major (WARN) | -23.4 (PASS) | WARN |
| 18 | Lead | `color-concert.m4a` | A [link](https://suno.com/song/eed69fb9-0be9-4673-b802-914d9914275a) | 94.00 s vs 96 s (-2.00) | 93.94 s (-2.06) | -15.2 → -23.0 (-23.0) | 90.0 / 90 BPM (UNSURE) | C# major (WARN) | -62.1 (PASS) | WARN |
| 01 | Title | `opening.m4a` | A [link](https://suno.com/song/27afa074-9158-4890-a4a0-669a82d4136b) | 29.72 s vs 30 s (-0.28) | 29.72 s (-0.28) | -16.9 → -23.1 (-23.1) | 94.9 / 96 BPM (PASS) | C# major (WARN) | -3.8 (WARN) | WARN |
| 02 | Bed | `base-bus.m4a` | C [link](https://suno.com/song/96c5dc89-9733-41a9-9c86-d4eba819d34b) | 93.88 s vs 96 s (-2.12) | 93.73 s (-2.27) | -16.0 → -23.1 (-23.1) | 90.1 / 90 BPM (PASS) | C# minor (WARN) | -39.7 (PASS) | WARN |
| 05 | Bed | `base-cafe.m4a` | A [link](https://suno.com/song/6cae80e8-8b1c-446c-8b83-30713a73c01b) | 94.20 s vs 96 s (-1.80) | 94.14 s (-1.86) | -15.5 → -23.1 (-23.1) | 84.2 / 90 BPM (WARN) | F# minor (WARN) | -73.2 (PASS) | WARN |
| 08 | Bed | `base-theater.m4a` | A [link](https://suno.com/song/c30b61a5-35da-4180-ad08-061cc0779a9d) | 94.92 s vs 96 s (-1.08) | 94.78 s (-1.22) | -15.7 → -23.2 (-23.1) | 87.9 / 90 BPM (PASS) | D major (PASS) | -66.8 (PASS) | WARN |
| 09 | Lead | `color-theater.m4a` | C [link](https://suno.com/song/199b4b4b-c623-4b80-aa92-c734d7799be9) | 93.68 s vs 96 s (-2.32) | 93.53 s (-2.46) | -15.5 → -23.0 (-23.0) | 89.8 / 90 BPM (PASS) | C# major (WARN) | -72.2 (PASS) | WARN |
| 11 | Bed | `base-wedding.m4a` | B [link](https://suno.com/song/83680f77-bf3e-404a-8fa8-593ece8f9ae1) | 94.80 s vs 96 s (-1.20) | 94.66 s (-1.34) | -16.0 → -23.1 (-23.1) | 90.2 / 90 BPM (UNSURE) | F# minor (WARN) | -58.5 (PASS) | WARN |
| 12 | Lead | `color-wedding.m4a` | A [link](https://suno.com/song/b4544f0e-6dae-4ada-ac3d-a7db0a462281) | 93.60 s vs 96 s (-2.40) | 93.52 s (-2.48) | -15.1 → -23.0 (-23.0) | 90.9 / 90 BPM (UNSURE) | E major (WARN) | -26.3 (PASS) | WARN |
| 14 | Bed | `base-ferry.m4a` | D [link](https://suno.com/song/67c32c7f-1583-41c2-9e62-7bba9cb46253) | 94.80 s vs 96 s (-1.20) | 94.80 s (-1.20) | -14.5 → -23.0 (-23.1) | 93.7 / 90 BPM (UNSURE) | F# major (WARN) | -59.0 (PASS) | WARN |
| 15 | Lead | `color-ferry.m4a` | A [link](https://suno.com/song/d266c514-d79b-4fba-91f7-b13afc295d31) | 93.36 s vs 96 s (-2.64) | 93.26 s (-2.74) | -15.3 → -23.1 (-23.1) | 91.1 / 90 BPM (PASS) | C# minor (WARN) | -15.7 (WARN) | WARN |
| 17 | Bed | `base-concert.m4a` | C [link](https://suno.com/song/08705177-528a-4a48-93ca-596d1c89be27) | 90.96 s vs 96 s (-5.04) | 90.89 s (-5.11) | -15.9 → -23.1 (-23.1) | 86.2 / 90 BPM (WARN) | C# major (WARN) | +1.5 (WARN) | WARN |
| 20 | Joy | `joy.m4a` | A [link](https://suno.com/song/3a922fc8-f9c2-4e66-8397-b1fd5b5d5f08) | 94.84 s vs 96 s (-1.16) | 94.84 s (-1.16) | -17.3 → -23.1 (-23.1) | 94.1 / 90 BPM (WARN) | D major (PASS) | -43.9 (PASS) | WARN |
| 21 | Ending | `lanternNight.m4a` | D [link](https://suno.com/song/e2bcbd09-7d76-4ae7-ab29-424869d66b52) | 59.20 s vs 60 s (-0.80) | 59.20 s (-0.80) | -15.2 → -23.0 (-23.0) | 94.8 / 96 BPM (UNSURE) | C# major (WARN) | -20.9 (PASS) | WARN |
| 22 | Ending | `quietRideHome.m4a` | A [link](https://suno.com/song/d6217a3c-f1cc-4827-aa31-b8b497ca1b41) | 44.80 s vs 45 s (-0.20) | 44.80 s (-0.20) | -15.5 → -23.0 (-23.0) | 97.4 / 96 BPM (UNSURE) | F# major (WARN) | -51.4 (PASS) | WARN |

Game-ready length is after trimming leading silence over 50 ms, so it is shorter than the keeper by that trim.

## Why each keeper, and what to check by ear

- **03 Lead** (color-bus.m4a): Take B was the take closest to the 96 s target among the four (86 s logged). Longest take is D at 87 s, only 1 s longer than B (86 s). B is 10.4 s short of the 96 s loop, so the loop will need padding or a musical edit before it can replace color-bus. Other takes: D 87s, C 80s, A 65s.
- **06 Lead** (color-cafe.m4a): Take A was the take closest to the 96 s target among the four (94 s logged).  Other takes: D 93s, B 92s, C 90s.
- **18 Lead** (color-concert.m4a): Take A was the take closest to the 96 s target among the four (94 s logged).  Other takes: B 86s, D 81s, C 80s.
- **01 Title** (opening.m4a): Take A was the take closest to the 30 s target among the four (30 s logged). All four takes are 30 s. The tail stays audible (−3.8 dB relative), while the shipped opening ends in silence; check the loop. Other takes: B 30s, C 30s, D 30s.
- **02 Bed** (base-bus.m4a): Take C was the take closest to the 96 s target among the four (94 s logged).  Other takes: A 92s, D 90s, B 86s.
- **05 Bed** (base-cafe.m4a): Take A was the take closest to the 96 s target among the four (94 s logged). Tempo estimate 84.2 BPM against 90 (−6.4%), the furthest of all keepers. Check by ear; alternatives are 93, 90 and 91 s. Other takes: B 93s, D 91s, C 90s.
- **08 Bed** (base-theater.m4a): Take A was the take closest to the 96 s target among the four (95 s logged).  Other takes: C 95s, D 94s, B 92s.
- **09 Lead** (color-theater.m4a): Take C was the take closest to the 96 s target among the four (94 s logged).  Other takes: B 93s, A 88s, D 88s.
- **11 Bed** (base-wedding.m4a): Take B was the take closest to the 96 s target among the four (95 s logged).  Other takes: A 93s, C 91s, D 90s.
- **12 Lead** (color-wedding.m4a): Take A was the take closest to the 96 s target among the four (94 s logged).  Other takes: B 94s, D 93s, C 91s.
- **14 Bed** (base-ferry.m4a): Take D was the take closest to the 96 s target among the four (95 s logged).  Other takes: A 94s, B 92s, C 88s.
- **15 Lead** (color-ferry.m4a): Take A was the take closest to the 96 s target among the four (93 s logged).  Other takes: C 92s, B 86s, D 81s.
- **17 Bed** (base-concert.m4a): Take C was the take closest to the 96 s target among the four (91 s logged). The other takes are 67, 80 and 70 s, so C (91 s) is the only take near 96 s. It ends at full level (tail +1.5 dB relative to its typical level), so the loop point will jump. Other takes: B 80s, D 70s, A 67s.
- **20 Joy** (joy.m4a): Take A was the take closest to the 96 s target among the four (95 s logged). Only keeper clearly in D major (D major correlation 0.97). Tempo estimate 94.1 BPM against 90 (+4.6%); check by ear. Other takes: D 94s, C 93s, B 92s.
- **21 Ending** (lanternNight.m4a): Take D was the take closest to the 60 s target among the four (59 s logged).  Other takes: C 53s, A 52s, B 51s.
- **22 Ending** (quietRideHome.m4a): Take A was the take closest to the 45 s target among the four (45 s logged).  Other takes: B 45s, C 45s, D 45s.

## What was measured, and how far to trust it

- **Duration** (measured): every keeper is shorter than its target. 01 (−0.28 s) and 22 (−0.20 s) are within 0.5 s; 03 is 10.36 s short and 17 is 5.04 s short; the rest are 0.8–2.6 s short.
- **Loudness** (measured): keepers are −17.3 to −14.5 LUFS, 5.8 to 8.6 dB louder than the shipped files (−23.1 to −23.0 LUFS). The game-ready copies are gain-matched to each shipped file's LUFS and land within 0.1 LU of it; true peaks are −11.5 to −7.8 dBTP, all under the −6 dBTP limit.
- **Clipping** (measured): 0 clipped samples in all 16.
- **Leading silence** (measured): 11 keepers start with 60–150 ms below −50 dBFS; those were trimmed in game-ready. 14, 01, 20, 21 and 22 start within 50 ms.
- **Tempo** (measured, low confidence on sparse cues): onset-spectrum peak nearest the target. Most sit within 3%. WARN: 05 (84.2), 17 (86.2), 20 (94.1). UNSURE where the peak is weak (under 0.05 of the strongest peak): 03, 18, 11, 12, 14, 21, 22. Needs ear check.
- **Key** (measured, low confidence): pitch-class profile against D major. Only 08 and 20 read as D major. Many others read as C# major/minor or F# major/minor, and their share of D major notes is 0.58–0.72 against 0.78–0.96 for the shipped files. Suno may have used another key, but chroma estimates on mixed textures are unreliable, so this is a WARN, not a FAIL. **Needs ear check first.**
- **Vocals** (heuristic only): pyin voiced-frame share is 0.65–0.92 on keepers and 0.67–0.99 on the shipped instrumentals, so it cannot tell instruments from voices. Needs ear check.
- **Loop seam** (measured): no keeper has a boundary sample step larger than its own 99.9th-percentile step, so no click was detected. Tail level at the end relative to the track's typical level: 17 +1.5 dB, 01 −3.8 dB, 15 −15.7 dB (WARN); others −20 dB or lower. The book asks for a silent or cleared last bar. Needs ear check.
- **Melody contour, instruments, and the "Listen for" moments**: needs ear check for every cue.

## Open ear-check items

1. Key: are the keepers in D major? Check first the ones that read as C# or F# keys.
2. Vocals or erhu: confirm none.
3. Tempo feel on 05, 17 and 20.
4. Loop points, especially 17, 01 and 15.
5. Melody order for 06, 12 and 18: confirm the played order (Simon's decision).
6. Length: decide how to handle short loops (03, 17) before any file replaces a shipped one.

## How to swap a take

You have 9 Suno downloads left. To swap, pick another take of that cue from `takes.csv` (all 64 URLs are there, with Suno's logged lengths), download its MP3, and put it in place of the keeper. Then rerun the measurements. Use swaps first for any keeper that fails an ear check. For 03 or 17, no other take is longer by more than 1 s (03) or longer at all (17).

## Zip contents

- `originals/`: the 16 downloaded MP3s, renamed `<cue>_<game stem>.mp3`, unaltered.
- `game-ready/`: AAC .m4a, 32 kHz stereo, 64 kbps, game file names, loudness matched to the shipped file, leading silence over 50 ms trimmed. Not loop-edited; lengths differ from target as listed.
- `PICKS.md`, `measurements.csv`, `takes.csv`, `suno-cues.md`.

Not included: the six stings (cut from leads) and any alternative takes (not downloaded).
