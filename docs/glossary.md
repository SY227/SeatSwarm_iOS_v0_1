# Terms for playtest notes

| Term | Setting | What to observe |
| --- | --- | --- |
| Lift | liftPoints | Whether small finger movements start an unintended drag |
| Input buffering | bufferTicks | How long an early drop waits for a busy seat |
| Coyote time | confirmTicks, cancelTicks | How late a second touch on a moving pair can change or withdraw the request |
| Seat grace | seatGraceTicks | How a recently taken seat is retried |
| Momentum preservation | inheritVelocity, animTicks | Whether a release keeps the finger's direction through the hop |
| Telegraph | telegraphTicks | Whether the window, vibration or door warns the player before the change |
| Diegetic feedback | content, upset | Whether the player can identify a cause with audio muted |
| Happy state | happyPercent | The share that must be content, with no unmet need |
| Audio ducking | duckDb, maxCues | Whether a distress call stands out over the wheels and music |
| Sightlines | blockRule, front, pillar | Does a tall guest or a post explain the blocked view? |
| Parallax | hz, scenicOffset | Compare rail, orchard and horizon on identical input ticks and seed. |
| Silhouette readability | minCharHeightPt | Check ears, beaks and poses against the busiest sky. |
| Visual weenie | telegraphTicks | The distant landmark draws the eye before the change. |

Graph values come from the stage JSON. The seed determines scenicOffset. Other keys refer to `tuning/default.json`. Record the term, the setting, what happened, what the player expected and the local replay file. Use a short clip for an issue about a gesture path. Replays store commands and timing, excluding raw finger positions and animation velocity.

## Optional rides and tactile feedback

| Term | Setting | What to observe |
| --- | --- | --- |
| Rush tempo | rushOpeningSeconds, rushFloorSeconds | The gauge starts at 18 seconds and levels out at six. |
| Calming Ripple | rippleGraceTicks | One sweep grants two extra seconds once per wave. |
| Anticipation | liftFrames, liftPressMilli | A lift responds immediately. It settles after three frames. |
| Weight transfer | swapRise, displacedDip | The two riders follow different arcs and land together. |
| Follow-through | landFrames, landPressMilli | A rider settles without obscuring the next target. |
| Diegetic feedback | hapticLift, hapticHover, hapticLand, hapticRipple, hapticFrown, hapticStamp | Compare contacts and landings with sound muted. Disable haptics and check silence. |
