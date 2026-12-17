# D50 · Key calibration

Cue 17, the original concert bed, sets the D-major share floor at **0.75754**. This is the smallest measured share among the 16 Build 6 files with Suno replacements. The six derived stings are measured separately and excluded from calibration.

The [keeper notes](../../../assets/ost-v2/input/PICKS.md) describe pitch-class analysis without the original code or exact filter settings. The independent [estimator](../../../tools/ost/key_check.py) agrees with the top key in [measurements.csv](../../../assets/ost-v2/input/measurements.csv) for all 16 game-ready files. The share estimates differ, including the supplied floor of 0.78. Each integration run uses its own measured floor, at five decimal places.

## Method

1. FFmpeg decodes the entire file to 11,025 Hz mono PCM. At 512-sample intervals a constant-Q analysis measures 36 Hann-windowed frequency bins per octave from C1 through B7, with A4 at 440 Hz. Lower octaves use low-pass filtering and decimation by two.
2. Sum magnitudes across octaves and group each semitone’s three nearest bins. Divide each frame by its strongest pitch class and sum across time. Share is the fraction of that chroma mass in D, E, F#, G, A, B and C#. It measures relative spectral activity and cannot count individual notes.
3. Compare the resulting 12 values with all 24 transpositions of the Krumhansl–Kessler major and minor profiles using Pearson correlation. The strongest match supplies the estimated key. A positive result on the automatic screen requires both D major and a share at or above the floor.
4. Recheck the edited audio independently. The table below covers the source AAC files before conforming. Review audition results on the integration acceptance sheet.

Among the game-ready files only **20** clears the automated screen. **08** also reads D major but its share falls below the floor. An isolated part can favor the dominant or a relative key. Several shipped leads score highest in A major. The listening decision requires Simon to hear the intended arrangement, including the venue sting and joy layer, and sign against the corresponding audio hashes. No pitch correction was applied.

## Measured comparison

| Cue | v1 rerun | v1 supplied | Game-ready rerun | Game-ready supplied | Game-ready key | v1 key |
| --- | ---: | ---: | ---: | ---: | --- | --- |
| 01 | 0.83074 | 0.87 | 0.63379 | 0.61 | C# major | A major |
| 02 | 0.79995 | 0.83 | 0.60095 | 0.61 | C# minor | D major |
| 03 | 0.87871 | 0.89 | 0.63019 | 0.63 | C# minor | A major |
| 05 | 0.80747 | 0.83 | 0.64263 | 0.67 | F# minor | D major |
| 06 | 0.90527 | 0.91 | 0.62398 | 0.64 | F# major | A major |
| 08 | 0.8972 | 0.93 | 0.7207 | 0.74 | D major | D major |
| 09 | 0.95918 | 0.96 | 0.63842 | 0.64 | C# major | A major |
| 11 | 0.80652 | 0.84 | 0.67148 | 0.7 | F# minor | D major |
| 12 | 0.95442 | 0.96 | 0.69108 | 0.68 | E major | A major |
| 14 | 0.86926 | 0.88 | 0.65805 | 0.68 | F# major | D major |
| 15 | 0.94197 | 0.95 | 0.62559 | 0.62 | C# minor | A major |
| 17 | 0.75754 | 0.78 | 0.61749 | 0.61 | C# major | D major |
| 18 | 0.91863 | 0.92 | 0.5969 | 0.58 | C# major | A major |
| 20 | 0.92359 | 0.94 | 0.85539 | 0.88 | D major | D major |
| 21 | 0.79598 | 0.83 | 0.63114 | 0.61 | C# major | D major |
| 22 | 0.81696 | 0.83 | 0.72055 | 0.72 | F# major | D major |

| v1 sting | Measured share | Estimated key |
| --- | ---: | --- |
| 04 | 0.82870 | A major |
| 07 | 0.83519 | D major |
| 10 | 0.85242 | B minor |
| 13 | 0.85062 | A major |
| 16 | 0.85131 | E minor |
| 19 | 0.86144 | B minor |

Run from the repository root to print a JSON record for each file.

```bash
python3 -B tools/ost/key_check.py assets/ost-v2/v1/*.m4a assets/ost-v2/input/game-ready/*.m4a assets/ost-v2/v2/*.m4a
```
