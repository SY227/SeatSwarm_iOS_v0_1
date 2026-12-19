# Seat Swarm 0.9.0 (17)

The [pinned Build 16 inventory](build16.sha256) comes from [543fb87](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/543fb87b7264f5a3423b478f6f23f0a023a96908). The baseline test bundle listed 217 XCTest cases. [The frame audit](slow-frames-before.md) examines every measured interval from the previous three builds. [The release report](slow-frames-after.md) describes where the six native results are recorded.

The old profile captures the stall at tick 3012. Replaying it through the grader must still fail at 36.438542 ms. The controller now treats note, tool, clock, stamp and ticket edits separately. Scroll recovery and changes to the cast, seats, selection, forecast, counts and tools remain observable. Story and album observers still run. The simulator is the timing authority.

[The gallery](../../Captures/README.md) records the menu choices, confirmation, first ride, three scenery segments, an incorrect side, early happiness, arrival and result. [Decisions](../../decisions.md) and [invariants](../../invariants.md) describe the behavioral checks. The gameplay soundtrack matrix starts after a crossing. Menu routing is checked separately with the production selection code. The 26.5 storefront diagnostic never counts as a required purchase pass.

Use `make upgrade-check` to run the portable verification once. It invokes soundtrack installation and release verification, including `make verify`. Native acceptance requires all three workflows on the gallery commit, 21 distinct route traces and all six long runs. Never discard an entry interval or substitute another revision.

## D36 remains open

On iPhone, check the music on the menu and the first bus ride. Play Stops 1–4 with a new save and check that the guide is clear. Verify a sandbox purchase and confirm that ownership survives a confirmed restart. Record five minutes in Instruments with the hitch ratio. Complete LT-7 through LT-11 on the [listening sheet](../../ost/integration/listening.csv).
