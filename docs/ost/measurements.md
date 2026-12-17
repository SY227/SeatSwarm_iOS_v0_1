# Reading the OST measurements

The [installed sheet](../evidence/ost-v2/acceptance-before.csv) measures the Build 6 app. The [audition sheet](acceptance.csv) measures the same 71 delivery slots with exactly one proposed change. In that sheet, `Six/hmm.wav` names its destination slot. Its measured bytes come from [audition/hmm.wav](audition/hmm.wav). The two hash sets are in [manifest.json](manifest.json). The shipping app’s original frown remains in place until the device listening decision.

[原版驗收表](../evidence/ost-v2/acceptance-before.csv)量測第六版遊戲的 71 個音檔。[試聽版驗收表](acceptance.csv)只替換一個試聽樣本。表內的 `Six/hmm.wav` 代表預定位置，實際量測的是[試聽檔](audition/hmm.wav)。原版音效仍在遊戲裡，實機聆聽結果待填。

## Reproduce the two panels

Run from the project root with Python 3, FFmpeg and FFprobe. The measured environment used FFmpeg 7.1.6.

```bash
python3 -B tools/ost/test_measure.py
python3 -B tools/ost/measure.py --frown docs/ost/audition/hmm.wav --check
python3 -B tools/ost/measure.py --baseline --check
```

The last command reports the installed frown failure and returns a nonzero status. Removing `--check` writes the selected CSV before returning its acceptance status. The `--output` switch selects a separate report destination. Neither option modifies game audio.

The separate maintenance command `python3 -B tools/ost/measure.py --pin` records the current hashes for a reviewed delivery. It never runs in a measurement or freshness check. It does not rewrite the app’s own `Drive/manifest.json`. Every Drive entry must also match that original manifest. Recheck a changed recording against the approved take register before accepting a new hash list.

## Fields and tests

| Field | Meaning |
| --- | --- |
| file | Destination relative to `app/Assets/Sound`. The 22 score rows have two-digit cue numbers. The remaining 49 include sound effects, ambience, banks, source recordings and legacy files. |
| duration_s | Sample count at the decoder output divided by source sample rate, before any analysis downmix. |
| encoded_duration_s | FFprobe stream presentation duration. Both duration fields must match the musical target within 0.05 s. AAC packet padding accounts for the small difference on some tracks. |
| codec, sample_rate, channels, bitrate | FFprobe properties in Hz and bits per second. For music, require stereo AAC at 32 kHz. The **proposed** tolerance for “about 64 kbps” is ±10% on average bitrate. |
| lufs | FFmpeg EBU R128 integrated loudness at original channel count. Music must fall within −24 to −22 LUFS and ambience within −36 to −32 LUFS. N/A means there was no valid integrated reading. Very short effects cannot fill one 400 ms integration block. |
| true_peak_dbtp | FFmpeg EBU R128 true peak, at most −6 dBTP. The meter also runs on short clips. |
| rms_dbfs | FFmpeg astats channel 1, meaning left on stereo or the sole channel on mono. This reproduces the brief’s reference values. `overall_rms_dbfs` is astats overall RMS. The frown may not exceed chain3 at file level. Playback gain and other sounds change the balance heard in the room. |
| quote_corr | Each sting and its lead excerpt are decoded in mono at 8 kHz from the entry specified by `MOTIF_BAR`. Compare the first 3.6 s by normalized dot product. Require a value above 0.6, as in `drive_check.py`. |
| sha256, result, reasons | Exact SHA-256 digest and the decision for this delivery slot. Failed checks are named in the last field of this group. |

For each length-prefixed `.calls` bank, FFprobe and FFmpeg read the 16 original ADTS clips in sequence without the length words. Duration and loudness describe the whole bank. Bitrate is the sum of those encoded clip sizes in bits divided by decoded duration. There is no single container duration. The independent `drive_check.py --loudness` run also checks each individual call.

## Loop boundary test

The installed score contains audible harmony and effect decay in the final bars. A clear edge in the sheet does **not** certify an entirely silent bar. The score book’s empty beats and complete rests are performance directions for future takes.

- **Proposed analysis settings.** Decode each score loop to mono at 8 kHz and trim trailing AAC padding to the musical clock. Report `tail_dbfs` for the entire last bar and `edge_dbfs` for the final 3 ms. The numerical floor is −120 dBFS. For a clear edge require final RMS at or below −45 dBFS.
- **Proposed pitch check.** Inspect the first 350 ms with a Hann window. Compare the named restart fundamental with the louder of its adjacent semitones by Goertzel projection. Require at least 6 dB of contrast in `start_snr_db`. This polls the selected pitch inside an arrangement. The six bed files start on D2, the six leads and both endings on A4, the title on A5 and the comfort line on F#3. These refer to file start. A venue may first play at a later bar.
- **Measured results.** Across 16 music loops the loudest edge measured −49.3 dBFS and the lowest onset contrast was 12.0 dB. The scheduled listener still checks clicks in the full mix. Non-score audio is identified by role and has no named musical restart constraint.

分軌末小節仍可聽見和聲與殘響。驗收表中的 clear 只代表接點通過量測。全小節休止是下一輪演奏的要求。試聽時仍須在耳機和手機喇叭上確認接點、聲部平衡和按鍵回饋。

## Freshness

The byte digest, decision, identity, routing slot and encoded format must still match. Every newly decoded recording must independently clear the acceptance limits. Cross-build meter comparisons allow only the small numeric tolerances documented in `fresh()` in [measure.py](../../tools/ost/measure.py). The AAC check recognizes either the presentation length or its complete final 1,024-sample packet. The separate [negative controls](../../tools/ost/test_measure.py) exercise wrong pitch, an active tail, altered thresholds, changed hashes, stale reports and the exact 0.6 correlation boundary.
