# Exterior motion and VIEW telegraphs

## Bus scene comparison

The selected parallax keeps the roadside moving about three times faster than the orchard. A larger incoming landmark stays above the 24 pt sampling threshold throughout the warning. This threshold is a geometry check. Readability with players and motion comfort still require a device trial.

Both runs used Swift 6.0.3 on Linux, seed 227, an idle rider input stream and the same bus stages 1–8. A temporary SpriteKit and UIKit test double retained node geometry and skipped rasterization. The fixture drove the real Swift stage loader types, simulation, Cabin layout, exterior geometry and spoken seat refresh. Each run sampled the layout once per second, at each disruption and at every telegraph tick. Each sample was drawn with normal and reduced motion. Every seat center had to hit its own cushion, and every seated rider had to be present and within the horizontal bounds. These are geometry captures only. They cannot detect occlusion by another sprite, color contrast or frame pacing.

| Measure | Faster drive, smaller cue | Selected drive, larger cue |
| --- | ---: | ---: |
| Horizon frequency in radians per second | 0.093 | 0.042 |
| Orchard travel in art units per second | 96 | 52 |
| Roadside travel in art units per second | 318 | 154 |
| Maximum roadside step in display points | 2.43 | 1.18 |
| Telegraph initial scale | 0.21 | 0.58 |
| Smallest telegraph in display points | 15.2 × 11.5 | 42.0 × 31.6 |
| Ticks with a cue at least 24 pt tall | 5,100 of 7,200 | 7,200 of 7,200 |
| Reduced Motion cue height | 41.6 pt | 47.7 pt |

Both profiles used the same [timing defaults](../../tuning/default.json) and [stage data](../../content/stages/bus). At 60 Hz, 144 ticks of advance notice on each of 50 changes gave 7,200 telegraph samples. Incoming scene counts were 12 water, 12 street, 11 landmark, 11 nature and 4 tunnel. The visual comparison captured the same events in both runs. The first approaching river on stage 1 started at tick 1,356 and the first tunnel on stage 7 at tick 2,256.

The 844 × 390 pt test viewport uses the same scale as Cabin. Each peak is a maximum horizontal displacement over adjacent simulation ticks. Wrapping an object to the start of its path is excluded. Normal motion grows the incoming 158 × 119 art-unit silhouette linearly over the warning period. Reduced Motion keeps the travel clock fixed at the seed offset and holds the incoming silhouette at 70% of its growth interval. The simulation still changes the visible scenery, window side and lighting.

## Captured output

Both temporary fixture builds and runs exited 0. The first output is the faster profile.

```text
8 stages, 16744 layout samples. Max adjacent displacement (pt) horizon 0.07, mid 0.73, near 2.43, reduced 0.00
5100/7200 telegraph ticks >=24 pt high, smallest preview 15.2 × 11.5 pt. Reduced preview height 41.6 pt

8 stages, 16744 layout samples. Max adjacent displacement (pt) horizon 0.03, mid 0.40, near 1.18, reduced 0.00
7200/7200 telegraph ticks >=24 pt high, smallest preview 42.0 × 31.6 pt. Reduced preview height 47.7 pt
```

## Reproduce the selected geometry measurements

Run this from the repository root with Swift 6.0.3. It compiles the actual [Passage](../../app/Render/Gameplay/WindowWorld.swift) equations and core without Apple frameworks. The layout count below represents the sampling plan. Use the simulator suite to inspect rendered scenes.

```bash
set -eu
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
{
    echo 'import Foundation'
    sed -n '/^struct Passage {/,/^}/p' app/Render/Gameplay/WindowWorld.swift
    cat <<'SWIFT'
let dir = URL(fileURLWithPath: "content/stages/bus")
let urls = try FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)
let scale = min(max(844.0 / 1849, 390.0 / 851), 1.055 * min(844.0 / 1849, 390.0 / 851))
var peak: [CGFloat] = [0, 0, 0], cues = 0, above = 0, layouts = 0
for file in urls where file.pathExtension == "json" {
    let stage = try JSONDecoder().decode(StageDefinition.self, from: Data(contentsOf: file))
    var state = State(stage: stage, seed: 227)
    var previous: [CGFloat]?
    while true {
        let tick = state.tick
        let next = state.upcoming?.at
        let shot = Passage(tick: tick, offset: state.scenicOffset, warningAt: next, reduced: false)
        let x = [shot.horizon, 740 * shot.passing(0, near: false), 600 * shot.passing(0, near: true)]
        if let previous {
            peak[0] = max(peak[0], abs(x[0] - previous[0]) * scale)
            for i in 1...2 { peak[i] = max(peak[i], (x[i] - previous[i]) * scale) }
        }
        previous = x
        if next != nil {
            cues += 1
            if 119 * scale * shot.previewSize >= 24 { above += 1 }
        }
        if tick.isMultiple(of: 60) || next != nil || state.disruption || state.ended { layouts += 2 }
        if state.ended { break }
        state.advance()
    }
}
print("Sampling plan", layouts, "Peak delta", peak, "Telegraph", above, "/", cues)
SWIFT
} > "$work/main.swift"
swiftc -O core/*.swift "$work/main.swift" -o "$work/check"
"$work/check"
```

The command returned exit code 0.

```text
Sampling plan 16744 Peak delta [0.02951351283269074, 0.39717978848523394, 1.1762632197440839] Telegraph 7200 / 7200
```

## Campaign layout follow-up

The same Linux fixture ran a second layout check at the P2 checkpoint. It loaded all 48 campaign stages and sampled each venue in five landscape viewports, in points. Sizes were 568 × 320, 667 × 375, 844 × 390, 932 × 430 and 1180 × 820. The fixture combined seed 227, no input, normal and reduced motion, and the following ticks for each scripted stop or scenery change within the ride.

- The first tick of the warning and the last tick before the change
- The change itself and 36 ticks later
- The first and last ticks of the stage

Each sampled layout refreshed the spoken seat controls. Each seat had to map back to itself at the center and at four corners offset by 21 points on each axis. Every occupied center had to select the correct passenger. The minimum reported height is the size of the sprite node including transparent padding. This fixture cannot assess physical touch comfort or VoiceOver audio.

The optimized Swift fixture returned exit code 0 on the P2 stage snapshot.

```text
Stages 48 layouts 14040 seat samples 156920 rider samples 107040
Target minimum dimension 72.78106157768678 minimum separation 70.00315846403461 minimum passenger node height 52.245107240670634
Nearest rider mismatches 0 []
```
