# Playtest flags

The default is the guarded V1 ride. The matching input windows live in `tuning/default.json`.

- `-demo` plays the bundled seed 227 input log. A single tap returns to live play.
- `-replayLast` plays the last completed local ride if one exists. No account or upload is involved.
- `-qaReplay` checks the live scene for labels and compares two headless replays with the bundled reference hashes. The result goes to Documents/QA.txt.
- `-tools` in a Debug build enables a three-finger hold. Only this paused lab offers the guard switch, short windows, local trace and replay commands.
- `--guard on|off|both` on SeatSwarm compares the proposed guard with free exchange. The four tuning combinations remain in the headless comparison until player testing selects a final setting.

## Build 4

- `-stage 20 -camera roofOff76` opens the theater in Debug with the selected projection. The two comparison projections remain in the measurement tool only.
- `-signs off` hides the bubbles for a readout comparison without changing the stored preference.
- `-showUIFrames` outlines the padded viewport and the live controls. Available only in Debug.
- `-qaTour -qaFrames` runs the isolated Debug layout audit. The host uses `-qaSE` for a 667 by 375 point child viewport.
- `-classic` uses the legacy seating graph and timing. The 48 campaign rooms use the authored floor plans.
