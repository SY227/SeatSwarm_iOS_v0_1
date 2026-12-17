# Seat Swarm · OST v2 verification

**December 16, 2026 · Score and audition package**
[Book](ost/SeatSwarm_Suno_Prompt_Book.pdf) · [Editable sources](ost/README.md) · [Cue reader](ost/SeatSwarm_Suno_Reader.html) · [Plain text](ost/SeatSwarm_Suno_Prompts.txt)

## Delivery

The [ost-v2 branch](https://github.com/SY227/SeatSwarm_iOS_v0_1/tree/ost-v2) starts at [Build 6](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/b676fbc9170cbd27f4afbfd020b432d3fbcfe3cb). The Git tree preserves every app asset, all music and the runtime. The only Swift package change excludes a Python regression test from the Swift test target. There is no release tag or merge.

The book and the review set pass the automated score checks. **The installed frown still fails.** The WAV in [audition](ost/audition/README.md) must stay separate until the device test. The [installation gate](../tools/ost/check_release.py) checks the original hashes and requires a recorded LT-2 pass tied to the candidate hash if that sound changes.

The commit ID and outer ZIP digest accompany delivery. They depend on the completed tree and archive. Rebuild with `make ost-package`, then verify the resulting file against `dist/SeatSwarm_OST_v2.zip.sha256`. The ZIP contains [SHA256SUMS](../SHA256SUMS) for individual files.

## Invariants

[Before](evidence/ost-v2/baseline.log) records the first failure and a diagnostic pass over the original 27 pages. [After](evidence/ost-v2/final.log) records the 35-page book and the review mix. “Review” uses identical Build 6 assets except the staged frown. A pass for the book records what its instructions and tables say. Device listening is a separate decision.

| ID | Check | Before | Review | Measurement |
| --- | --- | --- | --- | --- |
| INV-100 | One cue page per index row and all timing fields | Fail · 0/22 complete | Pass · 22/22 | [OL-1](../tools/ost/lint.py) compares p.3 and pp.4–25 |
| INV-101 | Path and musical duration | Pass | Pass · 22/22 | [Decodes](ost/acceptance.csv) and ffprobe within 0.05 s |
| INV-102 | Links and outline | Pass · 25 index links | Pass · 30 links and 44 bookmarks | OL-2, target pages and return links |
| INV-103 | Venue groups and stops | Pass | Pass · 6/6 | Headers, [scope check](../ci/scope.py), stops 01–48 |
| INV-104 | First-visit offsets | Pass | Pass · 6/6 | OL audit of entryBar and [master](ost/melody.csv), two seconds per elapsed bar |
| INV-105 | Harmony and D37 order | Fail · 3 target differences | Pass · declared differences | 48 generator voicings, six leads and six stings, [56 note probes](evidence/ost-v2/phrase-audit.csv) |
| INV-106 | English and Traditional Chinese pitch order | Pass | Pass · 22/22 | OL-3 compares each paragraph and its pitch tokens |
| INV-107 | Music format and level | Pass | Pass · 22/22 | Stereo AAC, 32 kHz, about 64 kbps, −23.1 to −22.7 LUFS, max −8.7 dBTP |
| INV-108 | Cleared loop join and starting note | Pass for edges | Pass for 16 edges | [Probe](ost/measurements.md) measures the final 3 ms and first 350 ms. See qualification below. |
| INV-109 | Quote correlation above 0.6 | Pass | Pass · 6/6 | [Drive check](../tools/audio/drive_check.py) and independent sheet, 0.829–0.976 |
| INV-110 | Mix instructions and frown no louder than chain3 | Fail | Pass for A · installed fail | p.28, [file RMS](evidence/ost-v2/frown/variants.csv) and [generator replay](../tools/ost/frown.py) |
| INV-111 | Grounded moments, up to 12 words | Fail · longest 33 | Pass · longest 10 | OL story audit of all 22 [cue anchors](ost/cues.json) |
| INV-112 | Layout and complete Chinese line | Fail · p.26 | Pass · 35 pages | [150 dpi proofs](evidence/ost-v2/proofs/manifest.json), 40,357 glyphs and zero collisions |
| INV-113 | Consistent roles, venues and classifiers | Fail · p.8 | Pass · 22/22 | OL-4 and [wording replay](../tests/regressions/test_ost.py) |
| INV-114 | Sound files and triggers | Fail · missing | Pass · 71 paths | [Routing](ost/routing.csv), 28 grouped routes and [runtime checks](../tools/ost/routing.py) |
| INV-115 | One passing row per delivered asset | Fail · 70/71 | Pass for A · 71/71 | [Original](evidence/ost-v2/acceptance-before.csv) and [review](ost/acceptance.csv). Original game remains at 70. |
| INV-116 | Traceability of replacement takes | Fail · register absent | Pass · no replacements | [66 reserved slots](ost/takes.csv), [selection and hash tests](../tools/ost/takes.py) |
| INV-117 | Energy rule and parts | Fail · labels alone | Pass · 22/22 | [Parts](ost/parts.csv), p.34 and OL index comparison |
| INV-118 | Story coverage and content freeze | Fail · coverage missing | Pass | OL-10 and [source inventory](evidence/ost-v2/game.sha256). No change to venues, stops, riders or rules. |
| INV-119 | Game name and unobstructed play | Pass | Pass | OL-7 and recheck of Build 6 frame captures. Each of three device profiles passed 54/54 play frames with 8 pt minimum gap. |

**Limits of the loop test.** Final edges measured at most −49.3 dBFS against a proposed −45 dBFS threshold. Restart fundamentals exceeded adjacent semitones by at least 12 dB. Whole final bars contain decay or accompaniment in the reference recordings. The full-bar rests in the prompts are directions for new edits. Those rests and a click-free device loop remain unverified. [Method and tolerances](ost/measurements.md).

[Page 8](evidence/ost-v2/proofs/page-08.jpg) now reads 六隻茶杯. [Page 26](evidence/ost-v2/proofs/page-26.jpg) begins the Chinese tempo sentence with 在. The baseline lost that character without a glyph collision. [All page proofs](evidence/ost-v2/proofs) include six contact sheets. Both reader editions passed playback of the 22 recordings, the three comparison WAVs and 44 exact copy checks at desktop size. The layout run covered 22 cues at 11 widths, including a manual-copy fallback. [Reader test output](evidence/ost-v2/reader.log).

## D37 · Which notes to play

Use the written TUNE order for the new prompts. It matches the explicit note edits requested for pp.9, 15 and 21. The installed generator reverses these notes before synthesis. Both recorded parts agree with the generator’s performed order. The lead and sting pages identify each target and reference, and p.26 compares all six venues. Bus, theater and ferry agree already. [Decoded comparisons](evidence/ost-v2/phrase-audit.md) · [Decision log](decisions.md).

| Entry | v2 target | Lead and sting in Build 6 |
| --- | --- | --- |
| Café 5–6 | G4 B4 D5 / A4 F#4 | D5 B4 G4 / F#4 A4 |
| Wedding 25–26 | F#5 D5 B4 / C#5 A4 | B4 D5 F#5 / A4 C#5 |
| Concert 13–14 | G4 B4 G5 / F#5 | G5 B4 G4 / F#5 |

## Mix comparison

File RMS in dBFS uses channel 1 or mono. Gains apply later. The cap is two concurrent cues. Music and ambience duck by 6 dB with a documented 46 ms attack. Page 28 labels the proposed listening order separately. In Build 6 frown, stamp, sign and chain share top priority, followed by all-happy, rider, world and foley. The 0.18 opening gain belongs to the bus sting.

| Sound | Build 6 | Review | Playback |
| --- | ---: | ---: | --- |
| Bus bed | −24.0 | −24.0 | Constant power |
| Bus lead | −27.0 | −27.0 | 0.42, 0.61, 0.28 by lap |
| Joy | −24.8 | −24.8 | 0.48 × comfort share |
| Bus sting | −26.4 | −26.4 | 0.18 opening, 0.52 last 1.2 s on settlement |
| Frown | −15.727 | −28.123 | 1.0, same 281 ms B3 G3 |
| Chain3 | −25.294 | −25.294 | 0.8 normally, 0.38 under a rider call |
| Stamp | −31.527 | −31.527 | 0.82 on ticket fill |
| Sign tick / chord | −31.0 / −34.0 | −31.0 / −34.0 | 0.82 |
| All happy | −25.1 | −25.1 | 0.82 |
| Lift / land | −27.8 / −25.3 | −27.8 / −25.3 | 0.82 |
| Ambience | −35.4 to −34.2 | −35.4 to −34.2 | Follows ducking |
| World | −34.7 to −31.1 | −34.7 to −31.1 | 0.82 × duck |

A changes the generator gain to 0.24. Its file is 2.829 dB below chain3. At 0.38 playback gain the chain can still fall below the frown, which is why LT-2 must include a rider call. B only changed modeled player gain and failed the file limit. C also passed the meter and shortened the release. Both alternatives were reverted in a temporary clone of the Build 6 tree. The local removal commits were B `d0123f6be8510a0f05f1dbb9cb3f9908bd910f83` and C `7308b2673dfdfdb0270c3eab2f5b5d2087f9bb94`. [Patches and trial IDs](ost/audition/README.md) · [replay data](evidence/ost-v2/frown/native.json).

## Takes, listening and release status

For every cue 01–22 the Suno counts are zero generated, zero kept and zero deleted. No Suno generation session or recorded takes were available. The native frown variants are separate. The [listening sheet](ost/listening.md) gives the selection procedure, pass criteria and reasons each test remains open.

| Test | Status and reason |
| --- | --- |
| LT-1 · Recognition | Pending a five-person blind panel |
| LT-2 · Frown and reward | Pending a phone and five listeners, including the reduced chain level during calls |
| LT-3 · Headphones | Pending two full loops per venue on headphones |
| LT-4 · Speaker | Pending an iPhone at 50% volume |
| LT-5 · System audio | Pending a phone for interruptions, silent mode, background and toggle behavior |
| LT-6 · Traditional Chinese | Pending an independent reader. Pitch parity was machine checked. |

[Score workflow](../.github/workflows/ost.yml) covers OG-1, OG-2 and OG-4 through OG-7. [Ride verification](../.github/workflows/verify.yml) retains OG-3 and the existing Swift tests. Use the [branch runs](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions?query=branch%3Aost-v2) for hosted results. The original game’s loudness run passed 210/210 Drive checks. Its scope excludes the separate Six frown test. No new music, gameplay UI, rules, venues, rider species or release tag were added. Installation and a release decision remain open.

## Checked inputs

~~~text
cb1123533f62975d4e89d45ce418d525be2c15d70da07d95921983399faf1e46  docs/ost/SeatSwarm_Suno_Prompt_Book.pdf
99ed45bfa688bb19c5789b139a07cf321f1bdf58ec854035db83de448b3dae58  docs/ost/acceptance.csv
20911f0389462f2bee300238f8a402a7f80b3abfe8709c6bd6e6fd113d260a94  docs/ost/takes.csv
~~~
