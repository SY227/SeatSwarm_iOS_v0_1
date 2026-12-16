# Editing the rooms

Start with a [bus](../content/stages/bus/02.json), [café](../content/stages/cafe/09.json) or [concert](../content/stages/concert/48.json) stop. Keep the filename, venue and numeric ID aligned. The ID is the save key.

## From coordinates to contacts

The stage loader decodes `graph.layout` as a [FloorPlan](../core/FloorPlan.swift). Each polygon is an axis-aligned rectangle with an origin, width and height. Coordinates increase rightward and downward from the upper-left corner. The 1849 × 1200 floor has a 236-unit seat pitch. Seat coordinates describe the center of the touch target.

| Field | Meaning |
| --- | --- |
| `walls` and `windows` | Seats within half a pitch of glazing are window seats. The far rail is port (`left`) and the near rail is starboard (`right`) for travel toward the right. |
| `aisle` and `doors` | Keep the full target square clear of these areas. Every aisle is at least 60% of a pitch wide. |
| `tables` | An aligned pair facing across the same table can interact across it. Square bounds describe the round banquet tables, where opposing corner seats also pair. |
| `focus` and `travel` | Moving vehicles face right. Stationary rooms look toward the top wall. The nearest aligned seat in that direction can block the view. |
| `zones` | A seat inside a named area inherits that area's effect. Examples include a draft, kitchen scent, a speaker or a pillar. |

Each seat stores its derived graph fields alongside its location. Decoding reconstructs them from the floor and rejects discrepancies. Within 1.25 pitches, two seats must be neighbors. Keep non-neighbors at least 1.5 pitches apart. Across-table pairs are additional contacts. Noise from Parrot travels two contacts. Orders of seats, neighbors and tags affect replay identity.

## Rules and timing

The rows of `rules`, `today` and `roles` follow the [species order](../core/Types.swift). The loader combines each rider's base and daily requests before the solver or the signs read them. An exclamation mark makes a request mandatory. For example, `avoid(skunk)!` requires separation from Skunk, including across a table. Roles only affect the note.

The tutorial demonstrates one exchange, then settles after four seconds. The measured curve starts at the first timed stop. A strict 1.5× ceiling starting at an integer par of one could never grow beyond one. Each subsequent timed stop changes by at most two moves, and the larger of two adjacent pars is at most 1.5 times the smaller. The [curve check](../tools/check_curve.py) compares the measured minimum-swap rate with the timed witnesses.

## Recheck an intentional edit

Record solutions only after deciding to change campaign behavior. Review the affected input logs and hash changes before accepting the new witnesses.

```sh
swift run -c release SeatReplay --record-stages all
swift run -c release SeatCampaign --record
make stages
make campaign
make verify
make campaign-swarm BOTS=500
```

The [floor properties](../tests/properties/FloorPlanTests.swift) check all rooms. The [regression seeds](../tests/regressions/PlateauSeeds.swift) exercise the affected tables, cabin and audience seats through repeated legal exchanges. Inspect any counterexample in `replays/seeds` before changing either the arrangement or its constraints.
