# Zoom and layout screening for 0.5

## S-B · Where should an out-of-view rider appear?

A capacity probe used all 48 initial seat maps. It treated every occupied seat as unhappy to stress the margins. The geometry came from `ci/diorama.py`. At 1×, 1.55× and 1.8× the probe sampled 200 positions per room uniformly inside the camera limits, using Python Random with seed 6365 and sorted stage paths. A center on the trailing edge counts as clipped. Each device contributed 28,800 views.

| Device | Clipped seats | A · missed by side pips | B · missed by one note row | C · views forcing a camera reset |
| --- | ---: | ---: | ---: | ---: |
| SE | 89,037 | 0 | 17,361 | 19,079 |
| iPhone 12 | 92,831 | 0 | 8,735 | 19,158 |
| iPad 11 | 66,584 | 0 | 907 | 17,984 |

Keep A. The smallest pip occupied 25 points. Two rows fit in the top 54 points of each side column, 8 points clear of the play frame. A single note row with 6 points of inset on each side and 22-point icons lost seats at high zoom. Pulling back to a centered 1× view recovered the seats but moved the camera without input. With pips, a tap requests a 250 ms ease-out, or an immediate cut with Reduce Motion.

The Swift `OffscreenTests` regression suite uses actual unmet needs, also samples centers beyond normal pan limits, and checks rider identity, uniqueness and exclusion from play. The five-person reading check and physical tap feel remain open.

## S-D · What do we save by caching?

A separate CPU model compared the three strategies on 300 frames. It used 200 face rectangles on a 20-by-10 grid and 48 active signs, alternating between 28 and 52 points wide. Horizontal anchors shifted by one point every 30 frames. All candidate boxes fit at their preferred positions. Every strategy produced identical coordinates for all 14,400 sign instances.

| Strategy | Layout calls | Median µs | p95 µs | p99 µs |
| --- | ---: | ---: | ---: | ---: |
| A · compare anchors and reuse placement | 10 | 2.45 | 5.32 | 569.60 |
| B · send a snapshot to one worker and wait for the same frame | 300 | 504.46 | 615.92 | 967.62 |
| C · index pre-rendered grayscale tiles and place each frame | 300 | 461.63 | 484.28 | 509.86 |

Keep A provisionally. It avoided 290 layout passes. The worker still needed a result for each frame, and an atlas alone left geometry work unchanged. This Linux NumPy experiment measured rectangle comparisons, lookups and scheduling only. Its timings cannot establish the Swift layout or SpriteKit frame budgets. The shipping path prewarms textures on room entry and updates badge art independently of placement.

Run `swift test -c release --filter SignBudgetTests` for the production Swift solver, including randomized draws with up to twelve riders and a stationary 200-anchor test. The five-minute Release simulator profile and physical device checks are separate gates. The proposed render-path deletion remains conditional on verified frame performance.

### Run the isolated crowd

On a Mac with Xcode and an iOS Simulator runtime, run `bash ci/stress.sh`. This launches a separate SpriteKit scene using the concert cast, 200 body sprites and 48 production wish bubbles. It changes the selection and shifts the anchors every half second. Every two seconds it requests eight rider calls followed by a stamp. The voice count measures requests. The mixer controls actual playback.

After two seconds of warm-up the launcher records five minutes of frame intervals and layout costs. It saves `StressProfile.json` and `metrics.txt` under the printed log directory. The check requires a p95 at or below 16.7 ms, no interval above 50 ms and at most one interval above 33 ms in a rolling minute. Use `STRESS_SECONDS=10 bash ci/stress.sh` to smoke-test the instrumentation. A shortened run cannot pass the five-minute performance gate. The synthetic crowd is excluded from distribution builds on physical devices and never enters the stage catalog.
