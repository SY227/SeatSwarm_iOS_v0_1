"""Produce the copy-ready UTF-8 edition without Chromium or a PDF."""
import argparse
from html import escape
from xml.etree import ElementTree as ET

from appendix import addenda
from book import (cgoal, cpremise, ctitle, cues, direction, docs, goal, grid,
                  gridinfo, labels, premise, production, quote, quotes,
                  subtitle, title)

TARGET = docs / 'SeatSwarm_Suno_Prompts.txt'
EN = 'Suno Styles / English'
ZH = 'Suno 提示詞 / 繁體中文'


def item(row):
    return f'{row[0]} / {row[1]}\n{row[2]}\n{row[3]}'


def metadata(c):
    return (f"{c['lead']} / {c['tc']} · {c['bpm']} BPM · D major · 3/4 · "
            f"{c['n']} bars · {c['dur']} s · LV {c['e']} {labels[c['e']-1]}")


def cue_map():
    lines = ['CAMPAIGN CUE MAP / 曲目總覽']
    for c in cues:
        if c['role'] not in ('color', 'sting'):
            lines.append(f"\n{c['area'].upper()} / {c['town']} · {c['scope']}")
        lines.append(f"{c['id']}  {c['title']} / {c['zt']} · {metadata(c)} · {c['fn']}")
    return '\n'.join(lines)


def cue_page(c):
    lines = [f"{c['id']}  {c['title']} / {c['zt']}", metadata(c),
             f"{c['area']} / {c['town']} · {' '.join(c['where'].split())}",
             '', 'Moment / 遊戲時刻', c['mo'], c['zm'],
             '', EN, c['en'], '', ZH, c['zh'],
             '', 'Listen for / 試聽重點', c['ear'], c['ze']]
    if c['role'] in ('color', 'sting'):
        target, reference = quote(c['key'])
        if target != reference:
            lines.extend(['', 'V2 target / 新版音序  ·  ' + ' / '.join(target),
                          'Build 6 / 現有錄音  ·  ' + ' / '.join(reference)])
    lines.extend(['', 'app/Assets/Sound/Drive/' + c['asset']])
    return '\n'.join(lines)


def score():
    chords = '\n'.join(f'{i*8+1:02}–{i*8+8:02}    ' + '  |  '.join(row)
                       for i, row in enumerate(grid))
    pairs = ['Venue  |  Cues  |  Bar  |  In  |  V2 target / 新版音序  |  Build 6 / 現有錄音']
    pairs.extend('  |  '.join(row) for row in quotes)
    return '\n\n'.join(['MASTER SCORE / 和弦表與進場位置 · PDF p. 26 · 90 BPM · D major · 3/4',
                        item(gridinfo[0]), chords, item(gridinfo[1]),
                        '\n'.join(pairs), item(gridinfo[2])])


def table(kind, columns, rows):
    # Preserve each record on one line, even in the acceptance appendix.
    data = '\n'.join('  |  '.join(row) for row in [columns, *rows])
    return '<table>' + escape(data) + '</table>'


def heading(en, zh, label):
    return f'<title>{escape(en)} / {escape(zh)}</title>'


def appendix_page(number, kind, section, body, footer):
    """Reuse the bilingual appendix text and measurements from appendix.py."""
    root = ET.fromstring('<page>' + body.replace('&nbsp;', ' ') + '</page>')
    lines = [section]

    def cell(element):
        return ' '.join(' '.join(element.itertext()).split())

    for el in root:
        cls = el.get('class', '')
        if el.tag == 'title':
            lines.append(cell(el))
        elif el.tag == 'h3':
            lines.extend(['', el.text.strip() + ' / ' + cell(el[0])])
        elif el.tag == 'table':
            lines.extend(['', el.text])
        elif cls.startswith('rgrid'):
            lines.append('  |  '.join(map(cell, el)))
        elif cls == 'trial':
            lines.extend(['', cell(el[0]) + ' · ' + cell(el[1][0]),
                          *map(cell, el[1][1])])
        else:
            lines.extend(['', *map(cell, el)])
    return '\n'.join(lines)


def build():
    cover = (f'{title}\n{subtitle} / {ctitle}\n'
             'Suno prompt book · OST v2 · 22 instrumental cues · English / 繁體中文\n\n'
             f'{premise}\n{cpremise}\n\n'
             'Select Instrumental. Copy the paragraph below one Suno heading per cue. '
             'Use the same language for takes A, B and C.\n'
             '選擇純器樂。每首只複製一個語言版本的 Suno 提示詞正文。A、B、C 三版均用同一語言。\n\n'
             f'{gridinfo[1][2]}\n{gridinfo[1][3]}')
    musical = '\n\n'.join(['MUSICAL DIRECTION / 配樂方向', goal + '\n' + cgoal,
                            *map(item, direction)])
    edit = '\n\n'.join(['PRODUCTION / 從生成、剪接到實機試聽', *map(item, production),
                        '3/4 · Seconds = bars × 3 × 60 ÷ BPM · 每小節三拍\n'
                        '90 BPM · 2 bars = 4 s · 48 bars = 96 s · tail = 2.80–4.00 s'])
    sections = [cover, musical, cue_map(), *map(cue_page, cues), score(), edit,
                *addenda(appendix_page, table, heading)]
    return ('\n\n' + '─' * 56 + '\n\n').join(sections) + '\n'


def validate(text):
    lines = text.splitlines()
    for header, key in ((EN, 'en'), (ZH, 'zh'), ('Moment / 遊戲時刻', 'mo'),
                        ('Listen for / 試聽重點', 'ear')):
        starts = [i + 1 for i, line in enumerate(lines) if line == header]
        if len(starts) != 22 or [lines[i] for i in starts] != [c[key] for c in cues]:
            raise ValueError('Missing or altered text under ' + header)
        if key in ('en', 'zh'):
            if any(lines[i + 1] != '' for i in starts):
                raise ValueError('Split prompt under ' + header)
        else:
            partner = 'zm' if key == 'mo' else 'ze'
            if [lines[i + 1] for i in starts] != [c[partner] for c in cues]:
                raise ValueError('Missing translation under ' + header)


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--check', action='store_true', help='Check the saved copy without writing')
    args = cli.parse_args()
    expected = build()
    if not args.check:
        TARGET.write_bytes(expected.encode('utf-8'))
    saved = TARGET.read_bytes().decode('utf-8')
    validate(saved)
    if saved != expected:
        raise SystemExit('Stale text edition. Run python3 -B tools/ost/plaintext.py')
    print('UTF-8 · 44/44 verbatim single-line prompts · 22/22 bilingual moments and listening notes')
