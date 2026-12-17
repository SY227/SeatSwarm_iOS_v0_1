# D37 · Lead and arrival note audit

The generator stores a common line in `TUNE`. Its `motif` function reverses the note order for selected venues and bars before synthesis. The comparison below separates the source line from the rendered line. Each row covers the first two bars heard on a fresh visit.

| Venue | Bars | Source TUNE | Generator motif | Decoded lead | Decoded sting |
| --- | --- | --- | --- | --- | --- |
| bus | 1–2 | A4 C#5 E5 / B4 A4 | A4 C#5 E5 / B4 A4 | A4 C#5 E5 / B4 A4 | A4 C#5 E5 / B4 A4 |
| cafe | 5–6 | G4 B4 D5 / A4 F#4 | D5 B4 G4 / F#4 A4 | D5 B4 G4 / F#4 A4 | D5 B4 G4 / F#4 A4 |
| theater | 17–18 | B4 D5 / C#5 A4 | B4 D5 / C#5 A4 | B4 D5 / C#5 A4 | B4 D5 / C#5 A4 |
| wedding | 25–26 | F#5 D5 B4 / C#5 A4 | B4 D5 F#5 / A4 C#5 | B4 D5 F#5 / A4 C#5 | B4 D5 F#5 / A4 C#5 |
| ferry | 33–34 | B4 D5 G5 / E5 D5 | B4 D5 G5 / E5 D5 | B4 D5 G5 / E5 D5 | B4 D5 G5 / E5 D5 |
| concert | 13–14 | G4 B4 G5 / F#5 | G5 B4 G4 / F#5 | G5 B4 G4 / F#5 | G5 B4 G4 / F#5 |

## Method and limits

[Melody](../../ost/melody.csv) has one row per master bar. Bar and beat counts start at 1. Harmony indices use zero-based generator indexing. Blank pitch cells mean no principal melody attacks. They do not assert silence in other parts.

The checker traces the original `motif` with a recorder in place of the synthesizer. For each fresh entry it decodes the associated lead excerpt and the separate sting to mono at 8 kHz. [Attack measurements](phrase-audit.csv) show the strongest equal-tempered semitone from C4 through B5, using the Goertzel algorithm with a 160 ms Hann window. The analysis starts 180 ms after each horn or bowed-string attack and 65 ms after other attacks. Offsets are measured from the excerpt start. These are analysis settings.

Onset positions come from the score. The spectral detector chooses a note independently in each window. This tests phrase order in the two-bar quotes, not onset precision, all 48 rendered bars or listener preference.

To recheck, run `python3 -B tools/ost/melody.py --check` from the project root.
