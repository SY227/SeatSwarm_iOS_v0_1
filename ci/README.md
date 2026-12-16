# Verification

Run commands from the project root. The portable suite uses Swift 6.0.3, Python 3.9 or later, and Make. There are no external Swift packages. GitHub Actions checks the compiler archive against the pinned digest before extracting it. Tests use local data and deterministic seeds.

| Command | Scope |
| --- | --- |
| `make verify` | Formatting, core warnings, content scope, source boundaries, Release tests, two golden runs, 48 stage replays, both endings, static-room recovery and 100 two-minute sessions |
| `make format` | Apply the pinned Swift formatter to all handwritten project Swift sources. The generator owns `core/Ride.swift`. |
| `make ios-qa` | On macOS, build and launch Debug and Release, check replay markers and capture 27 screens per configuration and profile a concert. Review images under `.ios-build/qa-*/`. |
| `make replay SEED=227` | Reproduce a deterministic run from a seed. A particular player trace also needs its input log. |
| `make swarm SESSIONS=100 TICKS=18000 GUARD=both` | Compare matching bot seeds across both guard settings. `REPORT` overrides the report destination. |
| `make variants` | Compare the four input profiles using identical seeds. |
| `make nightly` | Deep tests, 115 targeted mutations and a strict 5,000-session classic swarm per guard setting, plus the 24,000-session campaign swarm |
| `make milestone` | Strict 10,000-session swarm per guard setting, including the full route |
| `bash lint/check-boundaries.sh --self-test` | Exercise deliberately broken examples and permitted controls without changing a source file. |

The boundary test uses a small offline checker. It catches imports, clocks, unseeded randomness, floating-point state, unstable hashes, common text and meter controls, named tuning literals and private functions whose names appear only at declaration in a core or swarm file. This last check is narrower than Periphery. The supplied SwiftLint configuration is optional for IDE use. E1 checks guide references against `docs/evals/cases.json`. A reviewer should read each answer for meaning when guidance changes.

G3 includes the live frame audit and screenshot capture. Check overlays and player feedback visually. A clean syntax parse on Linux leaves the simulator build, physical iPhone performance, accessibility, audio, haptics and human playtests open. The manual milestone workflow covers the automated portion only.

GitHub Actions runs the portable and simulator jobs on pushes and pull requests. The Mac job builds from an extracted ZIP after checking every member against SHA256SUMS. The scheduled run adds four independent nightly jobs. For milestone evidence, select the milestone input on a manual run. Configure required checks and branch protection in the hosting repository if desired.

## Checking the v0.6 margins

On a Mac with Xcode, run `make ios-qa` for both build configurations and the phone matrix. Run `SIMULATOR_DEVICE='iPad Pro 13-inch' SEAT_FRAMES_ONLY=1 make ios-qa` for the tablet matrix. The tablet-only test product requests a landscape launch. The release product still supports resizable iPad windows.

The phone job samples the full simulator and a 667 × 375 pt SE-sized child view with zero safe insets. The child uses the same SpriteKit and UIKit code on the host phone. It cannot measure frame rates, touch accuracy or memory use on SE hardware.

Each device JSON under `.ios-build/qa-*/` has 78 samples. The CSV contains four moments for six venues at three zooms plus six accessibility and undo samples. The checks include these cases.

- **Entry** shows the real banner with simulation input held. At 1× it expires on the production timer. The 1.55× and 1.8× cases invoke the same skip callback as a first touch. The entry still reuses the panel in a separate paused shot after the timer check so slow screenshot hosts cannot affect the measurement.
- **Drag** holds the first legal move in a solution and compares the displayed forecast with a fresh projection of the move.
- **Happy** applies the full solution through the ordinary simulation input path. The frame check requires the resulting room to be happy.
- **Clearance** uses the entire SpriteKit clipping aperture, expanded by 8 pt. This contains the seats, riders, signs, path and venue at every sampled zoom. Raw frames use UIKit points measured from the upper left.

For manual inspection, run `bash Run_Seat_Swarm.sh -stage 1 -showUIFrames`. The Debug overlay draws the padded gameplay bounds in cyan and the controls in pink. To repeat the checks on existing dumps, run `python3 ci/frames.py --self-test` with one or more paths to `iPhone.json`, `SE.json` or `iPad.json` as additional arguments.


## Repeat the Build 6 checks

- **G1–G2** (L1–L7 and fast properties) run `make verify` from a clean checkout. A signed Swift 6.0.3 release is pinned by its archive digest on Linux.
- **G3** checks phone and tablet surfaces. The VoiceOver harness invokes custom actions and checks the committed state. It cannot test a person's navigation with speech enabled.
- **G4** checks drops in eight rooms and runs at least 10,000 numeric landing comparisons as part of the portable test. Inspect `replays/seeds/preview-v04.json` for the reconstructed v0.4 failure inputs.
- **G5** uses `make nightly`. The longer test includes at least 100,000 exact forecasts and 3,650 generated dates, all 48 SW-1 rooms and 200 paired persona samples per stop. Mutation runs require 100% detection.
- **G6** uses `make performance` and `make stress` on macOS. Both export raw measurements under `.ios-build/`. The concert restarts when its 240-second route ends. The clock includes transition cost. The synthetic room uses a separate simulator-only scene with 200 riders and 48 signs.
- **G7** checks the tag's gallery, build fingerprint, verification document and SHA256SUMS. Use `make evidence` locally. For a new build, replace the 13 gallery JPEGs with the fresh Release images, then copy the matching manifest from the same simulator run. Never rewrite the manifest for old images.
- **G8** checks the native study receipts in `docs/evidence/v0.6`. Run `python3 ci/study_evidence.py --playtest` for the six simulator studies. The release check also requires the three device-driven S-E runs. Each instrumented branch was removed after its measurement. To reproduce F through K, the workflow checks out the pre-removal study revision for its comparisons job only.
- **G9** checks the feature defaults, integration points and individual opt-outs. The default Debug build has every feature on.

For an Apple hardware trace, follow [the concert recording steps](../docs/DeviceTrace.md). An exported physical run must pass the independent checks before release. A simulator recording cannot establish the cause of a device hitch.
