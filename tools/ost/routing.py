#!/usr/bin/env python3
"""INV-114. Expand the bilingual routing page to one record per sound file.

Run with --write after a routing change, then check in the generated CSV.
The default is read-only. No bank, fallback, inactive effect or legacy WAV
is excluded. A reference to a reused mix or a silent action owns no file.
"""
import argparse
import csv
import io
import json
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[2]
SOUND = ROOT / 'app/Assets/Sound'
SOURCE = Path(__file__).with_name('routes.json')
OUTPUT = ROOT / 'docs/ost/routing.csv'
BASE = ROOT / 'docs/evidence/ost-v2/music-before.json'
COLUMNS = ('file', 'cue', 'group', 'trigger_en', 'trigger_zh', 'mode', 'entry',
           'notes_en', 'notes_zh', 'source')


def require(ok, message):
    if not ok:
        raise ValueError(message)


def read(name):
    return (ROOT / name).read_text(encoding='utf-8')


def expand(label, venues, riders):
    """Expand exactly the same notation that a reader sees in the PDF."""
    if label == 'Six/chain2.wav … chain8.wav':
        return [f'Six/chain{n}.wav' for n in range(2, 9)]
    if ' · ' in label:
        return label.split(' · ')
    if '{' not in label:
        return [label]
    prefix, items, suffix = re.fullmatch(r'([^{}]*)\{([^{}]+)\}([^{}]*)', label).groups()
    values = {'venue': venues, 'rider': riders}.get(items, items.split(','))
    return [prefix + item + suffix for item in values]


def inputs():
    audio = read('app/Audio/BusAudio.swift')
    logic = read('core/Stage.swift')
    venues = re.search(r'enum Venue[^\{]+\{\s*case ([\w, ]+)', logic)[1].strip().split(', ')
    riders = re.findall(r'"(\w+)"', audio.split('let passengers = [')[1].split(']')[0])
    bars = dict(re.findall(r'case \.(\w+): return (\d+)', audio.split('func entryBar(')[1].split('}')[0]))
    require(len(venues) == 6 and set(venues) == set(bars) and len(riders) == 8,
            'Recheck venues, first-visit offsets and the eight call banks')
    families = {family: [name[1:] for name in names.split(', ')]
                for names, family in re.findall(r'case ([.,\w ]+): return \.(\w+)', logic.split('extension State')[0])}
    return audio, venues, riders, bars, families


def audit_runtime(audio):
    # Inspect the live trigger code, not settings copy, shell scripts or test fixtures.
    scene = read('app/Render/Gameplay/RideScene.swift')
    controller = read('app/RideController.swift')
    journal = read('app/Render/Story/DailyJournal.swift')
    ticket = read('app/Render/Story/CompletionTicket.swift')
    voices = read('app/Audio/CallRotation.swift')
    require('album.save()' in journal and not re.search(
        r'AVAudioPlayer|AudioServicesPlay|\.cue\(|\.sound\.|onStamp\b', journal),
        'Revisit the silent album and award actions')
    require('completionTicket.onStamp' in controller and 'game.sound.cue("stamp")' in controller
            and 'if started && stamped && superview != nil { onStamp?() }' in ticket,
            'The stamp trigger no longer matches the completion ticket')
    require('daily ?? stages.first' in controller and 'templates[deal.venue]' in read('stageio/DailySeat.swift')
            and 'sound.enter(bus.stage.venue)' in scene, 'Recheck Daily Seat venue selection')
    require('game.sound.pause()' in controller and 'enabled && showingResult' in controller
            and 'game.sound.start()' in controller, 'Recheck pause and result audio')
    require('lanternGoal = 100' in read('flow/Journey.swift'), 'Recheck ending threshold')
    require('cue(count >= 3 ? "ruleChord" : "ruleTick")' in audio
            and re.findall(r'sound\.signsSatisfied\(([^)]+)\)', scene) == ['1'],
            'Check the live sign chord dispatch before describing it as inactive')
    require('next.stage.id > 4 && joined.count >= 2' in read('flow/LandingFeel.swift')
            and 'sound.chain(effect.chain.count)' in scene and 'sound.cue("hmm")' in scene,
            'Recheck the frown and chain triggers')
    require('enum Mood: Int, CaseIterable { case upset, uneasy, content, delighted }' in voices
            and 'variant + 1) % 4' in voices and 'now + 20' in voices and 'now + 8' in voices,
            'Recheck voice count and cooldowns')
    for marker in ['theme == "firstBus" ? "opening"', 'load("sting-bus")', 'load("color-"',
                   '"base-" + $0.rawValue', 'name: "sting-" +', 'load("joy")', 'load("air-"',
                   'cadence.duration - 1.2', 'color?.currentTime = offset', 'joy?.currentTime = offset',
                   'playheads[venue.rawValue]', 'player ?? load(name, "wav", "Assets/Sound")',
                   'loop.numberOfLoops = sting ? 0 : -1', 'case .menu where EndingKind']:
        require(marker in audio, f'Check changed runtime audio contract near {marker}')
    playback = audio.split('private final class AudioPlayback:')[1]
    story = playback.split('func story(')[1].split('func enter(')[0]
    require(re.search(r'case \.opening:\s*select\(nil, name: "firstBus"\)', story)
            and re.search(r'default:\s*select\(nil, name: "base-bus"\)', story)
            and 'game.sound.story(page, next: destination)' in controller,
            'INV-207 requires the opening postcard and menu to use separate music')
    require(not re.search(r'"(?:journey|sunshine)(?:\.wav)?"', audio),
            'Check legacy WAV playback claims')


def audit(groups):
    audio, venues, riders, bars, families = inputs()
    audit_runtime(audio)
    rows = [row for group in groups for row in group['rows']]
    by = {r['key']:r for r in rows}
    require(len(rows) == len(by), 'Duplicate event group')
    require(by['opening']['paths'] == ['Drive/opening.m4a'] and
            by['menu']['paths'] == ['Drive/base-bus.m4a'], 'INV-207 opening or menu route changed')
    found = [p for row in rows for p in row['paths']]
    installed = {p.relative_to(SOUND).as_posix() for p in SOUND.rglob('*')
                 if p.is_file() and p.relative_to(SOUND).as_posix() != 'Drive/manifest.json'}
    require(len(found)==len(set(found)), 'Duplicate asset path in routes.json')
    require(set(found)==installed, f'Unrouted or nonexistent asset(s) {sorted(set(found)^installed)}')
    shared = {'album':('No added sound','Silent · —'), 'daily':('Same venue mix','Loop · venue'),
              'overlays':('Current venue mix','Resume · saved')}
    for key,(label,play) in shared.items():
        row = by[key]
        require(not row['paths'] and (row['files'],row['play']) == (label,play),
                f'Unexpected extra sound for {key}')
    for r in rows:
        key = r['key']
        require(r['en'] and r['zh'] and ' · ' in r['play'], f'Missing bilingual trigger or entry for {key}')
        # One CSV owner per asset. The bus reuses the already-playing menu bed.
        reuse = by['menu']['paths'] if key == 'stage-bus' else []
        require(r.get('references', []) == reuse, f'Unexpected shared stem in {key}')
        if key not in shared:
            require(r['paths'] and expand(r['files'], venues, riders) == reuse + r['paths'],
                    f'Printed abbreviation disagrees with CSV for {key}')
        if 'labels' in r:
            require(len(r['labels']) == len(r['labels_zh']) == len(r['paths']), f'Incomplete labels in {key}')
        require(bool(r.get('detail')) == bool(r.get('detail_zh')), f'Unpaired detail in {key}')
    for i, venue in enumerate(venues):
        row = by['stage-'+venue]
        stops = sorted(json.loads(p.read_text(encoding='utf-8'))['id']
                       for p in (ROOT/'content/stages'/venue).glob('*.json'))
        n = int(bars[venue])
        sec = n*2
        require(stops == list(range(i*8+1, i*8+9)) and row['en'].startswith(f'{stops[0]:02}–{stops[-1]:02}')
                and row['play'] == f'Loop · {sec//60}:{sec%60:02}' and f'第 {n+1} 小節' in row['zh']
                and row.get('references', []) + row['paths'] ==
                [f'Drive/{stem}-{venue}.m4a' for stem in ('base','color')],
                f'Stage, asset or entry mismatch for {venue}')
    require(by['sting']['play'] == 'Once · 0 / 2.80 s', 'Check sting and completion offsets')
    require(by['joy']['play'] == 'Loop · in sync', 'Check comfort-layer clock')
    for family in ('view','noise','smell'):
        require(by[family]['paths'] == [f'Drive/cue-{name}.m4a' for name in families[family]],
                f'World cue family changed for {family}')
    foley = re.findall(r'"(\w+)"', audio.split('let foley = [')[1].split(']')[0])
    require({name+'.wav' for name in foley} == {
        file for key in ('moves','events','ticket','signs','happy') for file in by[key]['paths']},
        'BusAudio foley keys differ from the table')
    return rows


def emit(rows):
    records = json.loads(BASE.read_text(encoding='utf-8'))
    cues = {row['file']:num for num,row in records.items()}
    require(len(cues)==22 and set(cues).issubset({path for r in rows for path in r['paths']}),
            'Missing named cue from the Build 6 comparison set')
    vignettes = json.loads(read('content/vignettes.json'))
    out = io.StringIO()
    writer = csv.writer(out,lineterminator='\n')
    writer.writerow(COLUMNS)
    for r in rows:
        key = r['key']
        mode,entry = r['play'].split(' · ')
        for j, path in enumerate(r['paths']):
            trigger,zh = r['en'], r['zh']
            en_note,zh_note = r.get('detail',''),r.get('detail_zh','')
            source = 'app/Audio/BusAudio.swift'
            row_mode, row_entry = mode, entry
            if 'labels' in r:
                trigger += ' · ' + r['labels'][j]
                zh += ' · ' + r['labels_zh'][j]
            if key == 'sting':
                card = vignettes[j]
                require(path == 'Drive/sting-'+card['venue']+'.m4a', 'Postcard order mismatch')
                source = 'content/vignettes.json'
                dialog = f"{card['voice']} → {card['answer']}"
                en_note += f' Postcard calls at 0.75 s and 2.12 s, {dialog}.'
                zh_note += f' 明信片於第 0.75、2.12 秒觸發 {dialog}。'
            if key in ('moves','events','signs','chains','frown','happy'):
                source = 'app/Render/Gameplay/RideScene.swift'
            if key=='ticket':
                source = 'app/Render/Story/CompletionTicket.swift'
            if key in ('view','noise','smell'):
                source = 'core/Stage.swift'
            if key=='chains':
                en_note,zh_note = 'Enabled from stop 5, one committed move.', '從第 5 站起，一次換位生效後觸發。'
            if key=='calls':
                source = 'app/Audio/CallRotation.swift'
            if path=='ruleChord.wav':
                row_mode,row_entry = 'Standby','0:00 if requested'
            if key=='archive':
                source='tools/audio/venues.py'
            writer.writerow((path,cues.get(path,''),key,trigger,zh,row_mode,row_entry,en_note,zh_note,source))
    return out.getvalue()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_mutually_exclusive_group()
    commands.add_argument('--write', action='store_true', help='Regenerate routing.csv')
    commands.add_argument('--check', action='store_true', help='Verify only (default)')
    args = parser.parse_args()
    rows = audit(json.loads(SOURCE.read_text(encoding='utf-8')))
    result = emit(rows)
    if args.write:
        OUTPUT.write_bytes(result.encode('utf-8'))
    require(OUTPUT.read_text(encoding='utf-8') == result, 'Stale routing.csv. Re-run routing.py --write')
    print(f"INV-114 PASS · {sum(len(r['paths']) for r in rows)} unique audio paths, "
          f"{len(rows)} grouped routes including Daily Seat, album and overlays.")


if __name__=='__main__':
    try:
        main()
    except (ValueError, KeyError, OSError, IndexError, TypeError, AttributeError) as exc:
        sys.exit(f'INV-114 FAIL · {exc}')
