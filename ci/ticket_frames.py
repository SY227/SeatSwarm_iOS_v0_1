"""Extract six framed hosted XCTest measurements. Never infer missing payload bytes."""
import argparse
import base64
import json
from pathlib import Path
import re
import sys

from clarity_store import archived_observation, observe, xctest_transcript

MARK = 'TicketFrame '
TEST = "Test Case '-[SeatSwarmStoreTests.TicketLayoutTests testTicketFrames]'"
STAMP = re.compile(r'20\d\d-\d\d-\d\d \d\d:\d\d:\d\d\.\d{6}[+-]\d{4} SeatSwarm\[')
FRAME = re.compile(r'\[(\d{1,5}):([A-Za-z0-9+/]+={0,2})\]')
DEVICES = {'iPhone': (874,402), 'SE': (667,375), 'iPad': (1376,1032)}


def legacy_word(prefix, body):
    # The old record could sit inside an AQ diagnostic, or abut its timestamp.
    # Only recognize an actual Apple timestamp. Never trim digits to fit Base64.
    if prefix and not STAMP.match(prefix):
        raise ValueError('Unrecognized prefix on legacy ticket')
    timestamp = STAMP.search(body)
    if timestamp:
        body = body[:timestamp.start()]
    word, separator, remainder = body.partition(' ')
    if separator and not (prefix.endswith('no plist') and remainder == 'loaded, returning false'):
        raise ValueError('Unrecognized suffix on legacy ticket')
    return word


def decode_frames(log, *, legacy=False):
    start, end = TEST + ' started.', TEST + ' passed'
    if log.count(start) != 1 or log.count(end) != 1 or log.count(MARK) != 6:
        raise ValueError('Expected six records and one completed ticket test')
    case = log.partition(start)[2].partition(end)[0]
    if case.count(MARK) != 6 or end not in log.partition(start)[2]:
        raise ValueError('Ticket data outside the passing case')
    rows = []
    required = {(name, category) for name in DEVICES for category in ('large', 'AXXXL')}
    for line in case.splitlines():
        if MARK not in line:
            continue
        prefix, _, body = line.partition(MARK)
        if legacy:
            word = legacy_word(prefix, body)
        else:
            frame = FRAME.match(body)
            if not frame or int(frame[1]) != len(frame[2]):
                raise ValueError('Invalid ticket frame length or delimiter')
            word = frame[2]
        data = base64.b64decode(word, validate=True)
        if base64.b64encode(data).decode('ascii') != word:
            raise ValueError('Noncanonical ticket payload')
        row = json.loads(data)
        key = row['device'], row['category']
        if key not in required or (row['width'], row['height']) != DEVICES[key[0]]:
            raise ValueError('Unexpected ticket device, text category or size')
        required.remove(key)
        rows.append(row)
    if required:
        raise ValueError('Incomplete ticket frame coverage')
    return rows


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('log', type=Path)
    parser.add_argument('output', type=Path)
    parser.add_argument('--legacy', action='store_true', help='Replay pre-delimiter XCTest evidence only')
    args = parser.parse_args()
    log = args.log.read_text(encoding='utf-8', errors='replace')
    parse = archived_observation if args.legacy else observe
    scope = 'Historical transcript only' if args.legacy else 'UG-3'
    result = parse(log, 'full', '26.2', 0)
    if result['result'] != 'PASS':
        sys.exit(scope + ' incomplete 26.2 hosted suite: ' + result['reason'])
    rows = decode_frames(log if args.legacy else xctest_transcript(log), legacy=args.legacy)
    print(f"{scope} verified {result['passes']} named StoreKit and presentation cases "
          f"and {result['settlements']} settlements.")
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(rows, indent=2, sort_keys=True)+'\n')


if __name__ == '__main__':
    main()
