# Seat Swarm · A Seat in the Song / 歌裡留個位

Open [the illustrated score](SeatSwarm_Suno_Prompt_Book.pdf) and use the links on p.3. To hear the reference tracks, unpack the whole archive and open [the reader](SeatSwarm_Suno_Reader.html) in a browser. The reader in this folder uses local game files. The standalone download embeds the same files. On a lead, jump to the first visit to hear the quoted phrase. Try 03, 06 and 18 in order. Use either language’s copy button in Instrumental mode. [Plain text](SeatSwarm_Suno_Prompts.txt) keeps one complete prompt per line.

解壓縮後，打開本目錄的網頁即可試聽原版配樂。建議先聽 03、06、18，再按複製鍵，將英文或繁體中文其中一版貼到 Suno 的純器樂模式。第 26 頁列出新版和現有錄音的差異。皺眉音效 A 版只供試聽，尚未放入遊戲。

## Edit and rebuild

Use Python 3.11 or later with Git, Make, FFmpeg 7 including ffprobe, Poppler including pdftotext and pdftohtml, PyMuPDF 1.26.6 and Pillow. Only a new typeset edition needs Playwright, Chromium, Liberation Serif, DM Sans, DM Mono, Barlow Condensed and Noto Sans CJK TC. Substitute your Chromium path with the OST_CHROMIUM environment variable if needed. Run the commands at the project root.

```bash
python3 -m venv "$HOME/.venvs/seat-swarm-ost"
source "$HOME/.venvs/seat-swarm-ost/bin/activate"
python3 -m pip install PyMuPDF==1.26.6 Pillow==11.3.0 playwright
python3 -m playwright install chromium
make ost-fresh
make ost-check
```

| Change | Edit here | Regenerate |
| --- | --- | --- |
| Bilingual prompts, scenes, listening notes and parts | [cues.json](cues.json) | Keep the BPM, BARS and Q placeholders. Run `make ost-book`. |
| Melody, chords and performed quote order | [Generator](../../tools/audio/drive.py) and [extraction](../../tools/ost/melody.py) | Run `python3 -B tools/ost/melody.py` and review [melody.csv](melody.csv) before rebuilding. |
| Roles, story and form | [Book](../../tools/ost/book.py) and [source catalog](../evidence/ost-v2/music-before.json) | Keep the catalog fixed as the Build 6 baseline. Edit copy in the book source. |
| Event table | [Routing source](../../tools/ost/routes.json) | Run `python3 -B tools/ost/routing.py --write` to regenerate [routing.csv](routing.csv). |
| Mix, acceptance and testing pages | [Appendix](../../tools/ost/appendix.py) and [measurements](measurements.md) | Keep file-level observations separate from proposed playback changes. |
| Page design | [Typesetting](../../tools/ost/typeset.py) and [print CSS](../../tools/ost/style.css) | Run `make ost-book` for the PDF, plain text, both readers, part list and numeric register. |

After editorial changes, run `make ost-book`, inspect pp.8 and 26 and the index, then run `make ost-proof` and `make ost-check`. A new export changes the PDF digest. Review the proofs before updating the evidence references with `python3 -B tools/ost/check_release.py --hashes`. The [verification report](../Verification-OST-v2.md) carries those references. After staging the reviewed files run `python3 tools/package.py --index` and `make ost-package`. The archive and its outer hash appear in dist. The project itself retains the original Build 6 runner and toolchain.

## What the checks mean

- `make ost-current` measures the unchanged game against [the original sheet](../evidence/ost-v2/acceptance-before.csv). It returns failure for the original loud frown.
- `make ost-check` tests the PDF, installed Drive files and the proposed review set. It writes [acceptance.csv](acceptance.csv) with the one isolated [audition WAV](audition/hmm.wav). The app still reads its original file.
- `make ost-fresh` checks the committed sheet, proofs and reader without rewriting them. CI regenerates a second CSV in dist.
- `make ost-baseline OST_PDF=/path/to/original.pdf` replays the original-book diagnostics. Verify the original digest in [baseline.log](../evidence/ost-v2/baseline.log).
- [Listening and take selection](listening.md) covers unresolved human checks. No take or installation is authorized by a passing layout or meter test.
