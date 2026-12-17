#!/usr/bin/env python3
"""Construct the 48-bar score table and verify the twelve performed phrases.

Run without arguments to regenerate. Use --check to verify without writes.
Only Python's standard library and FFmpeg are required.
"""
import argparse
import ast
import csv
import io
import math
from pathlib import Path
import struct
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
SOURCES = ROOT / 'tools/audio'
SOUND = ROOT / 'app/Assets/Sound/Drive'
CSV = ROOT / 'docs/ost/melody.csv'
EVIDENCE = ROOT / 'docs/evidence/ost-v2'
NAMES = 'C C# D D# E F F# G G# A A# B'.split()

# Key the chord label by bass note AND all pitch classes of the actual voicing.
CHORDS = {
    ('D', 'D F# A C# E'): 'Dmaj9', ('C#', 'A C# E B'): 'Aadd9/C#',
    ('B', 'B D F# A C#'): 'Bm9', ('A', 'F# A C# E'): 'F#m7/A',
    ('G', 'G B D F#'): 'Gmaj7', ('F#', 'D F# A C#'): 'Dmaj7/F#',
    ('E', 'E G B D F#'): 'Em9', ('A', 'A C# E G B'): 'A9',
    ('A', 'A C# E G'): 'A7', ('F#', 'F# A C# E'): 'F#m7',
    ('C', 'C E G B D'): 'Cmaj9', ('A', 'A D E B'): 'Asus4add9',
    ('D', 'D F# A B E'): 'D6/9'
}


def pitch(midi):
    return NAMES[midi % 12] + str(midi // 12 - 1)


def chord(notes):
    pcs = {NAMES[n % 12] for n in notes}
    for (bass, classes), name in CHORDS.items():
        if NAMES[notes[0] % 12] == bass and pcs == set(classes.split()):
            return name
    raise ValueError(f'Unknown voicing {notes}')


def source(file):
    return ast.parse((SOURCES / file).read_text(encoding='utf-8'), file)


def literal(tree, name):
    for stmt in tree.body:
        if isinstance(stmt, ast.Assign) and getattr(stmt.targets[0], 'id', '') == name:
            return ast.literal_eval(stmt.value)
    raise ValueError(f'Missing score constant {name}')


def trace_motif(tree):
    """Run the original motif with an event recorder instead of its synthesizers.

    Isolating this single function avoids importing drive's writer, RNG and DSP
    dependencies. The optional doubled string on the horn is not a lead note.
    """
    fn = next(node for node in tree.body if isinstance(node, ast.FunctionDef)
              and node.name == 'motif')
    scope = dict(__builtins__=dict(enumerate=enumerate, len=len, min=min),
                 TUNE=literal(tree, 'TUNE'), LEADS=literal(tree, 'LEADS'),
                 voice=lambda key, length, which: complex(key, 1),
                 note=lambda *args: 0j)
    # The imaginary component carries the scalar gain through multiplication.
    def add(events, onset, encoded, pan):
        if encoded.imag:
            events.append((onset, round(encoded.real / encoded.imag)))
    scope['add'] = add
    exec(compile(ast.Module(body=[fn], type_ignores=[]), 'drive.py', 'exec'), scope)
    return scope['motif']


def rows():
    tree = source('drive.py')
    play = trace_motif(tree)
    tune, harmony = literal(tree, 'TUNE'), literal(tree, 'HARMONY')
    entries = literal(tree, 'MOTIF_BAR')
    venues = literal(source('venues.py'), 'VENUES')
    voicings = literal(source('render.py'), 'CHORDS')
    if (len(tune) != 48 or len(harmony) != 48 or len(venues) != 6
            or len(set(entries.values())) != 6 or set(entries) != set(venues)):
        raise ValueError('Expected 48 bars and six distinct venue entries')
    output = []
    for b, raw in enumerate(tune):
        notes = voicings[harmony[b]]
        row = dict(bar=b+1, tune_pitches=' '.join(map(pitch, raw)),
                   harmony_index=harmony[b], chord=chord(notes),
                   voicing=' '.join(map(pitch, notes)),
                   entry_venue=next((k for k in venues if entries[k] == b), ''))
        for idx, venue in enumerate(venues):
            events = []
            play(events, 0, 1, b, idx)
            row[venue+'_beats'] = ' '.join(f'{1+t:.2f}' for t, _ in events)
            row[venue+'_pitches'] = ' '.join(pitch(k) for _, k in events)
        output.append(row)
    return output


def text_csv(data):
    buf = io.StringIO()
    writer = csv.DictWriter(buf, fieldnames=data[0].keys(), lineterminator='\n')
    writer.writeheader()
    writer.writerows(data)
    return buf.getvalue()


RATE = 8000


def decode(name, seconds):
    data = subprocess.check_output([
        'ffmpeg', '-v', 'error', '-nostdin', '-ss', str(seconds), '-i', str(SOUND/name),
        '-t', '4', '-ac', '1', '-ar', str(RATE), '-f', 'f32le', '-'
    ])
    if len(data) != 4*4*RATE:
        raise ValueError(f'Incomplete two-bar excerpt of {name}')
    return struct.unpack(f'<{4*RATE}f', data)


def strongest(samples, start):
    """Find the strongest semitone in C4–B5, independent of the expected note."""
    n = round(.16 * RATE)
    first = round(start * RATE)
    if first < 0 or first+n > len(samples):
        raise ValueError(f'Window outside excerpt at {start}s')
    x = [v * (0.5 - 0.5 * math.cos(2 * math.pi * i / (n-1)))
         for i, v in enumerate(samples[first:first+n])]
    def power(key):
        a = 2 * math.cos(2 * math.pi * 440 * 2**((key-69)/12) / RATE)
        prev = older = 0.
        for v in x:
            prev, older = v + a*prev - older, prev
        return prev*prev + older*older - a*prev*older
    energy, key = max((power(k), k) for k in range(60, 84))
    if energy <= 0:
        raise ValueError('No note detected')
    return pitch(key)


def audit(table):
    records = []
    for row in table:
        venue = row['entry_venue']
        if not venue:
            continue
        first = row['bar'] - 1
        lead = decode(f'color-{venue}.m4a', 2*first)
        sting = decode(f'sting-{venue}.m4a', 0)
        for j, bar in enumerate(table[first:first+2]):
            beats = bar[venue+'_beats'].split()
            raw = bar['tune_pitches'].split()
            played = bar[venue+'_pitches'].split()
            if not (beats and len(beats) == len(raw) == len(played)):
                raise ValueError(f'Expected one lead attack per note, bar {bar["bar"]}')
            for t, target, actual in zip(beats, raw, played):
                offset = 2*j + (float(t)-1)*2/3
                # Rounded offsets are for the report only. Avoid the slow onset
                # of horn and bowed strings when choosing a measurement window.
                check = offset + (.180 if venue in ('theater', 'wedding') else .065)
                records.append(dict(
                    venue=venue, bar=bar['bar'], beat=t, onset_s=f'{offset:.6f}',
                    sample_start_s=f'{check:.6f}', tune=target, motif=actual,
                    decoded_lead=strongest(lead, check), decoded_sting=strongest(sting, check)))
    return records


def report(records):
    before = [
        '# D37 · Lead and arrival note audit', '',
        'The generator stores a common line in `TUNE`. Its `motif` function reverses '
        'the note order for selected venues and bars before synthesis. The comparison '
        'below separates the source line from the rendered line. Each row covers the '
        'first two bars heard on a fresh visit.', '',
        '| Venue | Bars | Source TUNE | Generator motif | Decoded lead | Decoded sting |',
        '| --- | --- | --- | --- | --- | --- |',
    ]
    for venue in sorted({r['venue'] for r in records},
                        key=('bus','cafe','theater','wedding','ferry','concert').index):
        subset = [r for r in records if r['venue']==venue]
        bars = sorted({r['bar'] for r in subset})
        fields = [venue, '–'.join(map(str,bars))]
        for k in ('tune', 'motif', 'decoded_lead', 'decoded_sting'):
            fields.append(' / '.join(' '.join(r[k] for r in subset if r['bar']==b) for b in bars))
        before.append('| ' + ' | '.join(fields) + ' |')
    before += [
        '', '## Method and limits', '',
        '[Melody](../../ost/melody.csv) has one row per master bar. Bar and beat counts '
        'start at 1. Harmony indices use zero-based generator indexing. Blank pitch '
        'cells mean no principal melody attacks. They do not assert silence in other parts.',
        '', 'The checker traces the original `motif` with a recorder in place of the '
        'synthesizer. For each fresh entry it decodes the associated lead excerpt and '
        'the separate sting to mono at 8 kHz. [Attack measurements](phrase-audit.csv) '
        'show the strongest equal-tempered semitone from C4 through B5, using the '
        'Goertzel algorithm with a 160 ms Hann window. The analysis starts 180 ms '
        'after each horn or bowed-string attack and 65 ms after other attacks. '
        'Offsets are measured from the excerpt start. These are analysis settings.',
        '', 'Onset positions come from the score. The spectral detector chooses a note '
        'independently in each window. This tests phrase order in the two-bar quotes, '
        'not onset precision, all 48 rendered bars or listener preference.',
        '', 'To recheck, run `python3 -B tools/ost/melody.py --check` from the project root.'
    ]
    return '\n'.join(before)+'\n'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true', help='Reject stale or missing evidence')
    args=parser.parse_args()
    table = rows()
    records = audit(table)
    mismatches = [r for r in records if r['motif'] != r['decoded_lead']
                  or r['motif'] != r['decoded_sting']]
    differences = sorted({r['venue'] for r in records if r['tune'] != r['motif']})
    print('D37 performed order differs from TUNE in entry quotes for ' +
          (', '.join(differences) or 'no venues'))
    if mismatches:
        raise ValueError(f'INV-105 rendered phrase mismatch {mismatches}')
    for path, text in [(CSV, text_csv(table)), (EVIDENCE/'phrase-audit.csv', text_csv(records)),
                       (EVIDENCE/'phrase-audit.md', report(records))]:
        if args.check:
            if not path.is_file() or path.read_text(encoding='utf-8') != text:
                raise ValueError(f'Stale or missing {path.name}. Review melody and contour decisions.')
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(text.encode('utf-8'))
    print(f'INV-105 | {len(table)} voicings, six lead and six sting excerpts, '
          f'{2*len(records)} decoded pitch checks matched the performed order.')


if __name__=='__main__':
    try:
        main()
    except (ValueError, OSError, subprocess.CalledProcessError) as exc:
        sys.exit(str(exc))
