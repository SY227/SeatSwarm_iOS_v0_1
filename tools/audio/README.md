# Build 5 audio

Xcode copies the finished sounds from [Sound](../../app/Assets/Sound). The app requires no network access or audio build tools. The 96-second music layers, story themes, crossings, sounds from the street and rider calls are in [Drive](../../app/Assets/Sound/Drive).

## What to listen for

Each venue has a 48-bar accompaniment and melody in 3/4 at 90 BPM. All six arrangements follow the same harmonic map so they can share the glass, flute and strings of the joy layer. More comfortable riders bring those instruments forward. On each lap, the melody changes prominence through three mixes. A visit to the map remembers the venue’s playhead until the app exits.

| Stop | Score | Place |
| --- | --- | --- |
| Bus | Felt piano, plucked chords and light brushes | Wheels, road seams and a bird call |
| Café | Electric piano and a walking bass | Cups and steam |
| Theater | Strings and a low horn | Projector and rustling seats |
| Wedding | Harp figures under a bowed melody | Birds and garden leaves |
| Ferry | A flute above swaying keys | Wake and a harbor bell |
| Concert | Hand drums and glass bells | Crowd and scattered claps |

Each first visit cues a four-bar phrase. The four-second crossing quotes its opening two bars in the same rhythm and voice, with a plucked bass and a bell. The phrases start on bars 1, 5, 17, 25, 33 and 13 respectively in the table above. The music returns to the saved bar on later visits.

The 30-second opening grows from a music box into an ensemble. The bus vignette adds its short arrival phrase to this music. The full 60-second Lantern Night finale and 45-second solo piano Quiet Ride Home can play on into the menu. Skipping a scene never waits on the music.

Each animal has 16 calls. The four moods use separate pitch contours and each has four takes. Each bank stores a little-endian UInt32 byte count followed by one complete ADTS stream, repeated in mood order. Listener time determines the 20-second animal and 8-second room cooldowns. A fast-forwarded world does not speed up the animals’ voices. A checked sign plays a bell, with simultaneous checks voiced together. All-happy plays a single swell on each transition into a settled room.

The pure Swift [VoiceAllocator](../../flow/VoiceAllocator.swift) handles playback order. A stamp can interrupt lower-priority audio and repeated stamps wait for the same player to finish. The cap is three voices, with two configured by default. Rider calls, stamps and the swell lower music, ambience and street cues by 6 dB with a 46 ms attack. See Audio ducking in [the glossary](../../docs/glossary.md) and the `duckDb` and `maxCues` settings in [default.json](../../tuning/default.json).

## Checks

Run from the repository root. The manifest check needs only Python 3. The second command compares each decoded crossing with the melody at its entry bar, then meters the music, representative endpoint mixes, voices, effects and ambience with FFmpeg. The standalone Swift check verifies cooldown boundaries and rotation.

```sh
python3 -B tools/audio/drive_check.py
python3 -B tools/audio/drive_check.py --loudness
swift test --filter VoiceAllocatorTests
mkdir -p .build
swiftc app/Audio/CallRotation.swift tools/audio/CallTests.swift -o .build/seat-calls
.build/seat-calls
```

The meter uses EBU R128 integrated loudness and true peak. Targets are −23 LUFS ±1 for music and −36 to −32 LUFS for ambience, with peaks no higher than −6 dBTP. It checks each music layer on its own and all three lead levels at zero and full comfort. The checks do not measure the final iPhone speaker mix. On a device, check two complete loops, repeated swaps, the silent switch, music and stamp balance at 50% volume, voice ducking, AirPods, interruptions and return from the background.

## Regeneration

These commands overwrite the generated files. Use Python 3 with NumPy, SciPy, FFmpeg and FFprobe. The original WAV clips provide the source voices, and the original venue renderer supplies the six environmental loops. The Drive script creates the adaptive material and its SHA-256 manifest. The last command generates two original bell accents and the paper stamp. The five superseded v0.2 scores are retired. AAC output can vary by encoder version.

```sh
python3 -B tools/audio/render.py
python3 -B tools/audio/venues.py
python3 -B tools/audio/drive.py
python3 -B tools/audio/signs.py
```
