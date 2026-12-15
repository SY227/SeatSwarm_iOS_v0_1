# Terms for playtest notes

| Term | Setting | What to observe |
| --- | --- | --- |
| Lift | liftPoints | Whether small finger movements start an unintended drag |
| Input buffer | bufferTicks | How long an early drop waits for a busy seat |
| Coyote time | confirmTicks, cancelTicks | How late a second touch on a moving pair can change or withdraw the request |
| Seat grace | seatGraceTicks | How a recently taken seat is retried |
| Carry | inheritVelocity, animTicks | Whether a release keeps the finger's direction through the hop |
| Telegraph | telegraphTicks | Whether the window, vibration or door warns the player before the change |
| Readability | content, upset | Whether the player can identify a cause with audio muted |
| Happy state | happyPercent | The share that must be content, with no unmet need |
| Ducking | duckDb, maxCues | Whether a distress call stands out over the wheels and music |

All keys refer to `tuning/default.json`. Record the term, the setting, what happened, what the player expected and the local replay file. Use a short clip for an issue about a gesture path. Replays store commands and timing, excluding raw finger positions and animation velocity.
