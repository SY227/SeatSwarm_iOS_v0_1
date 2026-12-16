# Rebuild the route score

The app reads the finished local assets from [Sound](../../app/Assets/Sound). Xcode needs no music tools. To regenerate the assets, use Python 3 with NumPy and SciPy, and FFmpeg with FFprobe. All source sounds come from the two scripts.

From the repository root, the first command replaces the original PCM stems and 13 cues. The second command replaces the AAC arrangements and environmental loops.

```sh
python3 -B tools/audio/render.py
python3 -B tools/audio/venues.py
```

To check existing files without rewriting them, run both commands below.

```sh
python3 -B -c 'import sys; sys.path.insert(0, "tools/audio"); import render; render.verify()'
python3 -B tools/audio/venues.py --check
```

## Arrangement

One 96 BPM waltz carries the trip. Each 32-bar arrangement uses the same 60-second harmonic progression. Entering a venue starts the new arrangement at the current point in that progression. The underlying theme runs quietly through the change. The second PCM layer comes forward when the room is happy. Returning to a map or story card brings back the main theme. Entering another stage in the same venue leaves the loops running.

| Setting | Music | Environmental sound |
| --- | --- | --- |
| Bus | Felt piano and plucked nylon | Wheels, joints in the road and a bird call |
| Café | Brushed jazz waltz with electric piano | Cups and steam |
| Theater | Strings and a low horn answer | Projector and rustling seats |
| Wedding | Harp figures under a bowed melody | Birds and garden leaves |
| Ferry | Flute and suspended bells | Wake and a harbor bell |
| Concert | Hand drums and glass bells | Crowd swells and scattered claps |

Sound controls environmental loops and short cues. Music controls the score and harmony. Up to two cues can sound together. Passenger calls lower the room sound and music using the configured ducking gain. The iOS audio session uses the ambient category.

## Checks on the supplied assets

The AAC files are mono at 32 kHz. Each 20-second ambience spans 625 AAC frames and each 60-second score spans 1,875 frames at 1,024 samples per frame. The check decodes each stream, counts samples and measures the jump from last to first sample against the root mean square of adjacent sample differences. A seam over twice that reference raises an assertion. The steady-state peak estimate combines a score, the underlying theme, harmony, ambience and the two highest cue peaks at their configured mix levels. The PCM-only estimate is separate.

Linux check commands above both exited 0. A separate rebuild in a clean directory on this toolchain gave matching SHA-256 hashes for all 26 files. Encoder versions can affect binary output on other systems.

```text
Mix peak bound -3.0 dBFS
air-bus.m4a           20.0s  222696 bytes   -35.3 dB RMS   -22.1 dB peak   boundary 0.000292  step RMS 0.002316
air-cafe.m4a          20.0s  223923 bytes   -35.4 dB RMS   -20.5 dB peak   boundary 0.000864  step RMS 0.003657
air-theater.m4a       20.0s  222901 bytes   -35.3 dB RMS   -20.9 dB peak   boundary 0.000300  step RMS 0.001718
air-wedding.m4a       20.0s  223366 bytes   -35.4 dB RMS   -21.9 dB peak   boundary 0.000194  step RMS 0.003898
air-ferry.m4a         20.0s  223565 bytes   -35.3 dB RMS   -22.3 dB peak   boundary 0.000299  step RMS 0.003361
air-concert.m4a       20.0s  223684 bytes   -35.3 dB RMS   -21.7 dB peak   boundary 0.000135  step RMS 0.002973
score-cafe.m4a        60.0s  670393 bytes   -25.7 dB RMS   -13.9 dB peak   boundary 0.000078  step RMS 0.003041
score-theater.m4a     60.0s  655245 bytes   -25.5 dB RMS   -15.5 dB peak   boundary 0.000215  step RMS 0.002560
score-wedding.m4a     60.0s  654712 bytes   -25.5 dB RMS   -14.5 dB peak   boundary 0.000229  step RMS 0.003670
score-ferry.m4a       60.0s  674502 bytes   -25.5 dB RMS   -14.7 dB peak   boundary 0.000005  step RMS 0.002883
score-concert.m4a     60.0s  672074 bytes   -25.6 dB RMS   -14.0 dB peak   boundary 0.000079  step RMS 0.002570
Steady-state conservative peak bound -1.9 dBFS
```

A separate Swift 5 language-mode fixture substituted audio player and session objects on Linux and exercised the actual mixer methods. It checked each bundled path, repeated venue entry, the two settings independently and together, pause, interruption handling and cue priority. The fixture exited 0.

```text
Six venues entered. Main theme starts 1 Current time 41.775
Four audio settings, two-voice cap, priority and ducking assertions completed.
Pause, interruption resume, return to menu and venue fade completion assertions completed.
```

These checks do not measure iOS audio latency or transport drift. On a physical phone, check two complete score loops, an app switch, a call, the silent switch, headphone changes and background music from another app.
