# Build 4 camera and sign screening

**Automated geometry model.** The shipped choice is `roofOff76` with above-head signs. The new floor plans use the same seat coordinates for rendering, touch input and adjacency. A fixed SpriteKit viewport keeps the vehicle out of the paper margins during a pinch. The background can extend behind those margins.

## Bus camera comparison

All three trials used the eight bus stops, the same 12 cushion positions at each stop and a 667 × 375 pt landscape viewport. The model used the 1849 × 1200 floor, varied the height of vertical art relative to the 0.30 reference, and held the center and foot anchors fixed. It scaled the minimum 44.42 pt silhouette measured by [the RGBA sampler](../ci/readability.py) by the same factor. Each face was checked against every other rider envelope and seat back. The occlusion threshold was 15% of face area. The path test included both aisle polygons and the door.

| Projection | Height factor | Minimum visible rider | Positions blocking a path | Faces over threshold | Signs needing an adjustment | Signs passing after adjustment |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| roofOff70 | 0.35 | 51.82 pt | 24/96 | 0/96 | 4,071/12,800 | 12,800/12,800 |
| **roofOff76** | **0.30** | **44.42 pt** | **0/96** | **0/96** | **0/12,800** | **12,800/12,800** |
| plan90 | 0.15 | 22.21 pt | 0/96 | 0/96 | 0/12,800 | 12,800/12,800 |

Only the 0.30 projection kept the paths clear and riders above 40 pt. The graph and floor stayed fixed in every trial, so the same [geometry derivation](../core/FloorPlan.swift) applies across the comparison. All 96 hit targets fit the frame in each trial. The SE footprint measured 440.22 × 285.70 pt inside a 441 × 308 pt aperture. Both 100 pt side lanes fit the full paper controls at the default size. The 54 pt top lane and both side lanes clear the aperture by 8 pt.

## Sign placement

We used the [INV-46 fixture](../tests/properties/INV-46.swift) sampling method, starting the generator at 12742 and assigning each cast member to an unreserved seat without replacement. The model sampled 200 seatings per stage with all eight riders present at every stop. Bubble width followed the combined must-rule count. Each 22 pt bubble had to stay inside the aperture and cover at most 10% of the smaller box in every pair of signs or sign and face. The side-first model tried both sides at cheek height. Both alternatives had the same horizontal nudge budget and stacking offsets.

| First choice | Seatings | Signs | Passed at first position | Needed a nudge or stack | Passed after adjustment |
| --- | ---: | ---: | ---: | ---: | ---: |
| **Above the head** | 9,600 | 76,800 | 76,800 | 0 | 76,800 |
| Beside the face | 9,600 | 76,800 | 75,489 | 1,311 | 76,800 |

The [shipped layout](../flow/SignLayout.swift) starts above the rider. It still moves a bubble if a zoomed or moving head approaches a clipped edge. The comparison used stationary projected poses. It cannot answer how quickly a player recognizes a rule or interprets a neighboring seat.

## Recorded commands

The temporary Python models ran outside the project. They compared projected geometry only, with no additional iOS renderers or user studies. The comparison models remain outside the project. Only the winning projection and above-head placement strategy ship in the game.

```bash
for c in roofOff70 roofOff76 plan90; do python3 ../camera-sweep.py -camera "$c"; done
python3 ../sign-sweep.py -placement A
python3 ../sign-sweep.py -placement B
python3 ../sign-sweep.py -placement A -camera roofOff70
python3 ../sign-sweep.py -placement A -camera plan90
```

The following checks remain in the project for the selected camera.

```bash
python3 ci/readability.py
python3 ci/diorama.py
swift test --filter FloorProjectionTests
swift test --filter RiderSignLayoutTests
```

The Python projection model covered 480,000 sampled locations on the painted seats. All hit the intended seat. It checked 560 seat and rider positions, with 56.19 pt as the smallest hit target. It evaluated 1,152 transforms across six device profiles, 48 stops and four zoom values. Clearances in the native simulator and the five-person comprehension test are separate checks.
