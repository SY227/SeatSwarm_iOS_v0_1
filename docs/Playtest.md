# Build 6 · Human and device checks

**Blank worksheet.** Use a fresh save on a separate test installation. Record device, OS, build, date and the recording name for each session. Keep raw comments with the measurements. A successful simulator test does not close these checks.

## H1 · Five first-time players

Recruit at least two people who rarely play games. Mix ages. Include an experienced seating-puzzle player if possible. Let each person play stops 1–4, then explore. Ask them to think aloud, without coaching. Start the rule timer at the first interactive frame. Start the swap timer at their first touch. Observe undo discovery before mentioning any controls.

| Player | First rule in their words | Rule time | Correct swap time | Cleared 2 unaided | Found undo unaided | Misread icons and exact comments |
| --- | --- | --- | --- | --- | --- | --- |
| A | | | | | | |
| B | | | | | | |
| C | | | | | | |
| D | | | | | | |
| E | | | | | | |

At least four must name a rule within 30 seconds, four must make a correct swap within 15 seconds, and four must clear stop 2 on their own. At least three must discover undo. If two or more misread the small signs, test the 26 pt alternative and repeat framing checks. After free play, ask what the tilde predicted and how they found a missing rider.

## H2 · Physical devices

- [ ] On an iPhone SE 2 or 3, check all six venues at arm’s length. Photograph signs, check for clipping and verify the 56 pt rider hit targets.
- [ ] On iPhone 12 or later, save a five-minute concert trace after two seconds of warm-up. Record p95, maximum and counts over 33 ms for each minute. Require ≤16.7 ms, ≤50 ms and ≤1 per minute respectively. Continue for 20 minutes. Log battery change and thermal warnings.
- [ ] On a landscape iPad 10 or mini, capture each venue. Check the 60–72% framing band, text comfort, edge markers and letterboxing.

## H3 · Assistive controls

- [ ] With VoiceOver enabled, finish stops 1 and 2 using custom actions. Check rider, sign, note, marker and ticket labels. Record missing names and focus order.
- [ ] Repeat with Reduce Motion and AX3 text. Verify the full note can be read and the controls stay clear of the seats. Check badge shapes in grayscale.

## H4 · Interruptions and sound

- [ ] Test the silent switch and music balance at 50%. Listen for each stamp and one swell when everyone settles.
- [ ] During a drag, interrupt with a call or Siri and then lock and unlock. Check pause, return, input and audio. Verify no confirmed move is lost or repeated.
- [ ] Repeat in Low Power Mode, connecting and disconnecting AirPods and switching haptics off and on.

The full session needs zero reports of “it would not let me seat them.” For each person record the time to make everyone happy on stops 2, 3 and 4. Compare these with the 5–8 second decision model and the 20% wrong-target assumption. Recalibrate from the observations if needed. Check full, two-thirds and one-third landscape iPad layouts, including markers at both zoom levels. On the first two stops, VoiceOver should never describe a reserved cushion. Try both restart actions, then return from a crossing with Back.

## H5 · Voluntary return and story

Observe 20 minutes of free play without suggesting the next step. Record a verbatim impression before asking for a rating.

| Player | Stop 2 / 3 / 4 all happy, s | Swap feel / 5 | Voluntary Next taps | Recalled Bunny and Cat | Mentioned chain or completion | Pressure, blocked seat or guilt |
| --- | --- | --- | --- | --- | --- | --- |
| A | | | | | | |
| B | | | | | | |
| C | | | | | | |
| D | | | | | | |
| E | | | | | | |

At least four players should rate swaps 4/5 or better. At least three should choose Next twice, three should recall the couple’s story and three should mention a chain or completion without prompting. No one should report pressure or guilt.

Keep the trace, screenshots and quotes with any defect. Add a regression case and repeat the affected check before external TestFlight.

## Additional checks carried forward from Build 4


Use separate sessions with five first-time players and keep timing notes verbatim. Start with a clean Debug installation in landscape and skip the opening. Leave the controls unexplained. Time from the first interactive frame. Show a single room for ten seconds before asking each adjacency question.

| Player | Who sits next to Duckling? | Which seats have windows? | Who is unhappy and why? | First rule named, seconds | First correct swap, seconds | Raw comments |
| --- | --- | --- | --- | --- | --- | --- |
| A | | | | | | |
| B | | | | | | |
| C | | | | | | |
| D | | | | | | |
| E | | | | | | |

The targets are 14 correct answers out of 15 or better, and four of five players naming a rule within 30 seconds and swapping correctly within 15 seconds. Record mistakes, including taps on a sign or near a seat edge. Keep this sheet blank until a session occurs.

On an iPhone 12 or comparable phone, play the concert for five minutes. Measure the share of frame intervals over 25 ms. The goal is at most 1%. Test Reduce Motion, the XL text size and VoiceOver. Confirm that a selected note remains open through a world change, a rejected exchange and undo. Check sound, interrupt handling and haptics on the device.

# First iPhone playtest

Allow one uninterrupted ride for each of five to eight players. Leave the controls unexplained during their first attempt. Include people who regularly play mobile puzzles and people who play occasionally.

1. Hand over a muted phone in landscape. Note the first intentional drag and the first helpful swap. Record where the player expected a rejected move to land.
2. Ask what the owl is reacting to, which passengers belong together, and why the cat changes its mind. Record each answer before explaining. Aim for at least three correct answers out of four sampled situations per player.
3. After a stop, ask how the player recognized the reserved cushion. Check the cat's reaction to both windows while a passenger is away.
4. Turn sound on. Have the player drag, cancel, redirect, move two separate pairs quickly and undo. Note which feedback felt delayed or surprising. On a physical device, check the silent switch and the vibration at pickup and landing.
5. Ask whether the ride felt calm, boring or stressful and which moment caused that feeling. Then ask whether the player would start another ride. Compare V1 with a second timing profile in alternating order.
6. Check backgrounding, an audio interruption, landscape rotation, larger accessibility settings, VoiceOver and Reduce Motion. Record whether selections remain usable and whether the simulation pauses while inactive.

| Measure | What to write down |
| --- | --- |
| Reading the room | Correct explanations divided by sampled moments |
| Pacing | How long the room stays solved and how often the player looks for something to do |
| Friction | Cancelled, retargeted and guard-rejected swaps per queued move, plus rejected preview attempts observed by hand |
| Recovery | Time to the first happy cabin after each change, keeping unresolved intervals separate |
| Repeat play | Which changes the player noticed and why they wanted another ride |

Use the [glossary](glossary.md) when reporting issues. Save the local input log and its metrics file before starting the next playtest. Check sustained frame rate with Instruments on a physical phone. The local slow-frame counter flags frame gaps above 25 ms and cannot certify sustained 60 fps.

## Festival follow-up

Give one player the café window and the next player a raked theater row. Watch where each person looks during the 2.4-second warning. Ask them to predict which window will be useful next. Check the concert with the phone rotated both ways so that the sensor opening moves from one end of the room to the other.

Use the pause ticket during a stage. Return to the map, then the menu. Tap Play to resume. Compare the seats before and after, and confirm sound and motion settings persist. Replay a completed stop and check that it returns to the map. With VoiceOver on, activate a seat as the doors close. The journey should still advance. Record any confusion about a lit lantern versus an open seat on the map.

For players returning after a few days, record the time to their first useful swap without a reminder. The automated rates cannot establish if the pace feels lively or if players want to come back.


## Build 3 field checks

For the first five new players, record unassisted time to a correct exchange, time to explain the goal, and whether an animal made them smile. Targets are four correct exchanges within 15 seconds, four clear explanations within 30 seconds and three positive reactions. Test silhouettes separately with all eight riders and record correct guesses out of 40. Keep the real outcomes, even if they fall short.

On an iPhone 12, profile at least five uninterrupted minutes. Save frame intervals and thermal state. Verify sound after silent mode, Bluetooth routing and a call. Try right and left landscape, then use a portrait-shaped iPad window. Exercise the purchase sheet after stop eight with the local product, then with the configured sandbox product. Restore after reinstalling and confirm that declining the purchase leaves all progress intact.
