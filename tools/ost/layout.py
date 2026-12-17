#!/usr/bin/env python3
"""OST v2 INV-112 / OL-5. Render the entire score and inspect its text geometry."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import sys

import fitz
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
BOOK = ROOT / 'docs/ost/SeatSwarm_Suno_Prompt_Book.pdf'
PROOF = ROOT / 'docs/evidence/ost-v2/proofs'
DPI = 150
TILES = 6
TW, TH = 360, 510
GAP = 8


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def glyphs(page):
    """Use individual glyphs, not paragraph rectangles that can include empty space."""
    cells, lines = [], []
    # No TEXT_MEDIABOX_CLIP. A letter outside the page must still be reported.
    page_data = page.get_text("rawdict", flags=0, clip=fitz.INFINITE_RECT())
    for block in page_data["blocks"]:
        for line in block.get("lines", ()):
            # Chromium's CJK Type 3 fonts paint their own glyphs and report zero
            # alpha in some MuPDF versions. Suppress only invisible title shadows.
            chars = [c for s in line["spans"]
                     if s.get("alpha", 255) > 0 or s["font"].endswith("T3")
                     for c in s["chars"]]
            label = ''.join(c["c"] for c in chars).strip()
            if not label:
                continue
            line_id = len(lines)
            lines.append((line["bbox"][1], line["bbox"][0], label))
            for char in chars:
                letter = char["c"]
                if letter.strip() and letter not in ('\u200b', '\u200d', '\ufeff'):
                    x, y, right, bottom = char["bbox"]
                    cells.append((y, x, right, bottom, line_id, letter))
    return cells, sorted(lines)


def check_geometry(cells, width, height):
    """Sweep a band of visible glyphs. Ignore tiny rounding and ordinary pair kerning."""
    # Conservative safety margins inside the book's normal 40 / 18 pt text insets.
    recent = []
    collisions = set()
    margins = set()
    failures = []
    for item in sorted(cells):
        y, x, r, b, line, glyph = item
        if (x < 24 or r > width - 24 or y < 10 or b > height - 10 or glyph == '\ufffd'):
            if line not in margins:
                failures.append(f'clipped/missing glyph {glyph!r} at ({x:.1f}, {y:.1f})')
                margins.add(line)
        recent = [v for v in recent if v[3] > y]
        for sy, sx, sr, sb, other, letter in recent:
            dx = min(r, sr) - max(x, sx)
            if dx <= .3:
                continue
            dy = min(b, sb) - y
            small_h = min(sb - sy, b - y)
            small_w = min(sr - sx, r - x)
            # Shared borders and negative kerning need not be collisions. A cross-line
            # overlap must affect a substantial part of both the width and height.
            if other == line and abs(sx - x) < .01 and abs(sy - y) < .01:
                # Several decoded letters in a ligature can share the same origin.
                continue
            threshold = .65 if other == line else .32
            if dx <= threshold * small_w or dy <= .24 * small_h:
                continue
            pair = tuple(sorted((other, line)))
            if pair not in collisions:
                failures.append(f'overlapping glyphs {letter!r} and {glyph!r} at ({x:.1f}, {y:.1f})')
                collisions.add(pair)
        recent.append(item)
    return failures


def wording(n, lines):
    if n == 8:
        text = ''.join(''.join(t.split()) for _, _, t in lines)
        if '六隻茶杯' not in text or '六只茶杯' in text:
            return ['D43/INV-113 title requires 六隻茶杯']
    if n == 26:
        # The baseline contains an unwanted label, not a collision of two glyph boxes.
        # Locate the first Chinese line after the section heading in reading order.
        headings = [y for y, _, t in lines if 'Three shorter forms' in t or '三種短版曲式' in t]
        if not headings:
            return ['D43 missing shorter forms section']
        candidates = [(y, x, t) for y, x, t in lines if y > max(headings) + 3]
        for y, _, t in candidates:
            if re.search(r'[\u3400-\u9fff]', t):
                row = ''.join(s for yy, _, s in sorted(candidates, key=lambda a: a[1])
                              if abs(yy - y) <= 3).strip()
                if not row.startswith('在'):
                    return [f'D43 shorter forms Chinese starts {row[:16]!r}, expected 在']
                return []
        return ['D43 missing shorter forms Chinese line']
    return []


def proof_names(count):
    return ['page-08.jpg', 'page-26.jpg'] + [
        f'contact-{first:02d}-{min(first + TILES - 1, count):02d}.jpg'
        for first in range(1, count + 1, TILES)]


def check_manifest(path, count):
    data = json.loads((PROOF/'manifest.json').read_text(encoding='utf8'))
    if (data.get('sha256') != sha(path) or data.get('pages') != count
            or data.get('dpi') != DPI or data.get('book') != path.name):
        raise ValueError('stale proof manifest for book')
    images = data['images']
    if sorted(images) != sorted(proof_names(count)):
        raise ValueError('missing page proofs or incomplete contact sheets')
    for name, digest in images.items():
        file = PROOF / name
        if sha(file) != digest:
            raise ValueError(f'proof digest differs for {name}')
        with Image.open(file) as proof:
            if name.startswith('page-') and min(proof.info.get('dpi', [0])) < DPI:
                raise ValueError(f'proof below {DPI} dpi for {name}')
            proof.verify()
    print(f'OG-7 verified book and {len(images)} evidence hashes.')


def audit(path, write=False, verify=False):
    if write:
        PROOF.mkdir(exist_ok=True, parents=True)
    fitz.TOOLS.set_small_glyph_heights(True)
    failures, glyph_count, collisions = [], 0, 0
    with fitz.open(path) as pdf:
        count = len(pdf)
        if count < 27:
            raise ValueError('missing original score pages')
        if verify:
            check_manifest(path, count)
        for n, page in enumerate(pdf, 1):
            pix = page.get_pixmap(dpi=DPI, colorspace=fitz.csRGB, alpha=False)
            if pix.width < int(page.rect.width * DPI / 72) or pix.height < int(page.rect.height * DPI / 72):
                raise ValueError(f'page {n} failed to render at {DPI} dpi')
            if pix.is_unicolor:
                failures.append(f'p.{n} blank raster')
            cells, lines = glyphs(page)
            glyph_count += len(cells)
            notes = check_geometry(cells, page.rect.width, page.rect.height)
            collisions += sum('overlapping' in problem for problem in notes)
            if not lines:
                notes.append('empty text layer')
            for issue in notes + wording(n, lines):
                failures.append(f'p.{n} {issue}')
            if write:
                if (n - 1) % TILES == 0:
                    sheet = Image.new('RGB', (3 * (TW + GAP) + GAP, 2 * (TH + GAP) + GAP), '#344845')
                    first = n
                im = Image.frombytes("RGB", (pix.width, pix.height), pix.samples)
                if n in (8, 26):
                    im.save(PROOF / f'page-{n:02d}.jpg', quality=94, subsampling=0,
                            dpi=(DPI, DPI), optimize=True)
                im.thumbnail((TW, TH), Image.Resampling.LANCZOS)
                k = (n - 1) % TILES
                sheet.paste(im, (GAP + (k % 3) * (TW + GAP), GAP + (k // 3) * (TH + GAP)))
                if k == TILES - 1 or n == count:
                    sheet.save(PROOF / f'contact-{first:02d}-{n:02d}.jpg',
                               quality=88, optimize=True)
    print(f'OL-5 / INV-112 rendered {count} pages at {DPI} dpi. '
          f'{glyph_count} glyphs, {collisions} collisions, {len(failures)} findings.')
    if failures:
        raise ValueError('\n'.join(failures[:30]))
    if write:
        data = dict(book=path.name, sha256=sha(path), pages=count, dpi=DPI,
                    images={name: sha(PROOF/name) for name in proof_names(count)})
        (PROOF/'manifest.json').write_text(json.dumps(data, indent=2) + '\n', encoding='utf8')
        check_manifest(path, count)


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--book', type=Path, default=BOOK)
    group = cli.add_mutually_exclusive_group()
    group.add_argument('--proof', action='store_true', help='Refresh reviewed proof files')
    group.add_argument('--verify', action='store_true', help='Require existing matching proof hashes')
    args = cli.parse_args()
    try:
        audit(args.book, args.proof, args.verify)
    except (ValueError, KeyError, OSError, RuntimeError) as error:
        sys.exit(f'OL-5 failed. {error}')
