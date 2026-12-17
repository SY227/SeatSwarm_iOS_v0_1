# Seat Swarm · Listening room / 試聽室

**The game uses the 22 original recordings.** The new songs play in the listening room. Begin with [cue 03](Listen.html), then try 17 and 20. Build 6 plays the installed file, Keeper plays the supplied matched AAC, and Edit plays the new master’s AAC. The six stings have no separate keeper.

試聽室提供原版、Suno 入選版及剪輯版。請先聽 03、17 和 20。遊戲仍使用原版音樂。試聽時可切換不同版本，在接點前開始播放，或同時聽伴奏、主奏和安心聲部。按 Export CSV 可儲存試聽紀錄。試聽室不會修改遊戲。

## Listen on a Mac

With the complete archive extracted, double-click [Listen.html](Listen.html) for individual comparisons. Local file playback can start layers at slightly different times. Use the separately downloaded single-file player for a shared audio clock. A local server also enables synchronized comparison from the extracted directory.

```bash
python3 -m http.server 8765 --bind 127.0.0.1
```

Run from the project root and open [the listening room](http://127.0.0.1:8765/docs/ost/integration/Listen.html). Alternatively, `make ost-listen` builds a single HTML file containing all 60 recordings in dist. No network service is required to use the single file.

- **03 and 17.** Select Edit. Listen across the added phrase, then click Loop seam. Try each venue mix through two full passes. Check whether the drum, lead and comfort line keep time.
- **06, 12 and 18.** Jump to the entry. Compare the quote with 07, 13 or 19. The required order is the one on the recorded side of p.26. [Source prompts](../../../assets/ost-v2/input/suno-cues.md).
- **01 and 04.** Listen to the bus sting over the opening. For each sting, start at 2.8 s and listen to the last 1.2 s used when riders settle.
- **20.** Compare joy against each bed and lead. A measured D-major estimate says nothing about rhythmic agreement.

## Record the decision

Start with [listening.csv](listening.csv) or use Export CSV in the player. Keep one exported sheet per reviewer. The file has 120 listening entries, 22 decision entries for Simon and one system test. Keep the cue numbers zero-padded. Use the exact hash from the file under review. The independent app checks and device decisions are completed separately from the browser. No browser action ships a cue.

| Test | Review |
| --- | --- |
| LT-7 | Simon hears the 16 keepers, their edits and six stings in D against the original sting and joy where applicable. Record any clash. |
| LT-8 | Compare 06/07, 12/13 and 18/19 with the played pitches in the report. |
| LT-9 | Check the 16 keepers and edits for the expected instruments, unwanted voices or erhu. |
| LT-10 | Two complete laps per venue on headphones and the iPhone speaker at 50%. Check the seams on 01, 03, 15 and 17, tempo on 05, 17 and 20, and each cue’s listening note. |
| LT-11 | Test the installed mix on an iPhone with the silent switch, interruption, background, return and both sound settings. Use the installed Drive manifest hash. |
| D36 | Simon records a separate on-device decision for each exact edit. Blank means pending. |

## Recheck the build

Use Git, Make, FFmpeg with FFprobe, Poppler and Python 3.11 or later. The [integration workflow](../../../.github/workflows/ost-integration.yml) pins the tested analysis dependencies. Keep the virtual environment outside the project.

```bash
python3 -m venv "$HOME/.venvs/seat-review"
source "$HOME/.venvs/seat-review/bin/activate"
python3 -m pip install numpy==2.3.5 scipy==1.17.0 PyMuPDF==1.26.6 Pillow==11.3.0
make ost-integrate-check
make ost-integrate-mutate
make ost-revert-check
make ost-fresh
make ost-check OST_SOUND='--frown docs/ost/audition/hmm.wav --output dist/acceptance-check.csv'
python3 -B tools/audio/drive_check.py --loudness
make ost-drive
make ost-integration-package
```

The original [book](../SeatSwarm_Suno_Prompt_Book.pdf) and its empty three-take form belong to the earlier scoring round. The [64 supplied take records](../../../assets/ost-v2/input/takes.csv) and [16 picks](../../../assets/ost-v2/input/PICKS.md) document this round. The original round’s quieter frown is unrelated to the installed sound. The current app still has the original loud frown.

The three ZIPs are represented losslessly by [their extracted members](../../../assets/ost-v2/input/) and [the ZIP envelope](input-lock.json). The check reconstructs the original compressed byte streams, verifies all three supplied SHA-256 hashes, then extracts the streams to a temporary folder and compares every file. A different DEFLATE implementation may produce a different stream. Use the tested Linux environment if that occurs. Run `python3 -B tools/ost/conform.py` only in a disposable checkout to reproduce the edits. A new encoder build can change the file hashes and requires fresh evidence.

To test a per-cue rollback, run `python3 -B tools/ost/review_plan.py --set 03=v1 --output-name bus-revert`. The tool also restores 04. With an exported sheet, `--sheet path/to/review.csv` validates decisions. Exporting an unapproved v2 choice fails. All output stays under dist. The tool leaves the app and signed-off project files untouched. Before any future promotion, rerun the entire installed book, audio and device checks on a review build and refresh both manifests. No installation is implied by an export.
