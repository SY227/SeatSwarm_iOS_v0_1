# Seat Swarm OST v2 — Suno cue sheet (played order)

Source: *Seat Swarm OST v2 — A Seat in the Song* (35 pages). Melody order: **played order**, as Simon decided on Dec 16, 2026. Café, wedding and concert quotes follow the p.26 "BUILD 6 / 現有錄音" column, which matches the `drive.py` `motif()` reversal and the shipped audio. Changes are listed in `played-order-changes.md`.

**Field mapping (Suno Custom mode):** Styles = the English prompt · Lyrics = `[Instrumental]` with Instrumental on · Title = the Suno title · Exclude Styles = `vocals, erhu` (p.27).

**Generate 16 cues, 3 takes each (A, B, C) = 48 takes.** The six stings (04, 07, 10, 13, 16, 19) are cut from their new leads (p.27) and are not generated. Order: p.27 priority 03, 06, 18 first, then the rest in cue order.

| Order | Cue | Suno title | Role | File | Length | BPM / key | LV | Chars |
|---:|---|---|---|---|---:|---|---|---:|
| 1 | 03 | SeatSwarm OST v2 — 03 | Lead | `color-bus.m4a` | 96 s | 90 / D major 3/4 | LV 2 | 469 |
| 2 | 06 | SeatSwarm OST v2 — 06 | Lead | `color-cafe.m4a` | 96 s | 90 / D major 3/4 | LV 2 | 436 |
| 3 | 18 | SeatSwarm OST v2 — 18 | Lead | `color-concert.m4a` | 96 s | 90 / D major 3/4 | LV 5 | 469 |
| 4 | 01 | SeatSwarm OST v2 — 01 | Title | `opening.m4a` | 30 s | 96 / D major 3/4 | LV 3 | 411 |
| 5 | 02 | SeatSwarm OST v2 — 02 | Bed | `base-bus.m4a` | 96 s | 90 / D major 3/4 | LV 4 | 511 |
| 6 | 05 | SeatSwarm OST v2 — 05 | Bed | `base-cafe.m4a` | 96 s | 90 / D major 3/4 | LV 4 | 496 |
| 7 | 08 | SeatSwarm OST v2 — 08 | Bed | `base-theater.m4a` | 96 s | 90 / D major 3/4 | LV 3 | 490 |
| 8 | 09 | SeatSwarm OST v2 — 09 | Lead | `color-theater.m4a` | 96 s | 90 / D major 3/4 | LV 2 | 459 |
| 9 | 11 | SeatSwarm OST v2 — 11 | Bed | `base-wedding.m4a` | 96 s | 90 / D major 3/4 | LV 2 | 442 |
| 10 | 12 | SeatSwarm OST v2 — 12 | Lead | `color-wedding.m4a` | 96 s | 90 / D major 3/4 | LV 2 | 433 |
| 11 | 14 | SeatSwarm OST v2 — 14 | Bed | `base-ferry.m4a` | 96 s | 90 / D major 3/4 | LV 2 | 494 |
| 12 | 15 | SeatSwarm OST v2 — 15 | Lead | `color-ferry.m4a` | 96 s | 90 / D major 3/4 | LV 2 | 442 |
| 13 | 17 | SeatSwarm OST v2 — 17 | Bed | `base-concert.m4a` | 96 s | 90 / D major 3/4 | LV 4 | 454 |
| 14 | 20 | SeatSwarm OST v2 — 20 | Joy | `joy.m4a` | 96 s | 90 / D major 3/4 | LV 3 | 535 |
| 15 | 21 | SeatSwarm OST v2 — 21 | Ending | `lanternNight.m4a` | 60 s | 96 / D major 3/4 | LV 5 | 510 |
| 16 | 22 | SeatSwarm OST v2 — 22 | Ending | `quietRideHome.m4a` | 45 s | 96 / D major 3/4 | LV 1 | 468 |

## Not generated: stings cut from leads

| Sting | Cut from | File | Length |
|---|---|---|---:|
| 04 Dog Shifts Over | 03 | `sting-bus.m4a` | 4 s |
| 07 Owl Has Heard Enough | 06 | `sting-cafe.m4a` | 4 s |
| 10 One Blanket, Four Paws | 09 | `sting-theater.m4a` | 4 s |
| 13 A Step Closer | 12 | `sting-wedding.m4a` | 4 s |
| 16 The Gull Turns Back | 15 | `sting-ferry.m4a` | 4 s |
| 19 A Pair of Earmuffs | 18 | `sting-concert.m4a` | 4 s |

## 03 · The Cushion Beside Mum / 媽媽旁邊的坐墊 (book p.6) — generation #1

- Suno title: `SeatSwarm OST v2 — 03`
- File: `app/Assets/Sound/Drive/color-bus.m4a` · target 96 s · 48 bars · 90 BPM · D major · 3/4 · Lead · LV 2
- Instrumental: yes · Lyrics field: `[Instrumental]` · Exclude Styles: `vocals, erhu`
- Prompt length: 469 characters

Styles (English):

> Instrumental first-swap lead, D major, 90 BPM, 3/4, 48 bars — tap A4 C#5 E5 on felt piano at 1, the “and” of 2 and 3. Place B4 A4 on beats 1 and 3 of bar 2, with beat 2 silent. Play F#4 alone in bar 3. In bar 4 lift both hands and let a quiet glass bell answer E5 C#5. Repeat the question at bar 9 with the last two attacks lighter. At bar 17 silence the bell and play B4 D5 with the piano lid half shut. Recall the opening at bar 41. Rest all of bar 48 and loop to A4.

Listen for: Count the empty beat between B4 and A4. The bell should sound small enough to come from the next seat.

## 06 · A Crumb Between Us / 分你一口 (book p.9) — generation #2

- Suno title: `SeatSwarm OST v2 — 06`
- File: `app/Assets/Sound/Drive/color-cafe.m4a` · target 96 s · 48 bars · 90 BPM · D major · 3/4 · Lead · LV 2
- Instrumental: yes · Lyrics field: `[Instrumental]` · Exclude Styles: `vocals, erhu`
- Prompt length: 436 characters
- Melody order: played order (edited; see played-order-changes.md)

Styles (English):

> Instrumental café table lead, D major, 90 BPM, 3/4, 48 bars — play A4 C#5 E5 on close electric piano, delaying the third note. In bar 5 drop D5 B4 G4 on beats 1, 2 and the last eighth. Answer F#4 A4 on 1 and the “and” of 2 in bar 6. Leave beat 3 silent. At bar 7 cut the keys and pass three short offbeats to palm-muted nylon guitar. Restore the keys at bar 9. Keep guitar offbeats short. Clear bar 48 and loop to the electric piano A4.

Listen for: The café turns the three climbing notes upside down. The tiny late G4 is the crumb crossing the table.

## 18 · Two Seats Away / 隔兩個座位 (book p.21) — generation #3

- Suno title: `SeatSwarm OST v2 — 18`
- File: `app/Assets/Sound/Drive/color-concert.m4a` · target 96 s · 48 bars · 90 BPM · D major · 3/4 · Lead · LV 5
- Instrumental: yes · Lyrics field: `[Instrumental]` · Exclude Styles: `vocals, erhu`
- Prompt length: 469 characters
- Melody order: played order (edited; see played-order-changes.md)

Styles (English):

> Instrumental lantern concert lead, D major, 90 BPM, 3/4, 48 bars — strike A4 C#5 E5 on glass bells on 1, the “and” of 1 and 3. Anchor D2 with plucked bass and tap the hand drum on 1 of each bar. In bar 13 descend G5 B4 G4 in the same rhythm. Ring F#5 once in bar 14. Cut bass and drum for two beats, damp the bell before beat 3 and leave that beat silent. In bar 15 give the answer to electric piano alone. Restore the pulse at bar 17. Rest bar 48 and loop to glass A4.

Listen for: Count two beats without a new note after F#5. That is the distance between Duckling and Mum.

## 01 · A Seat in the Song / 歌裡留個位 (book p.4) — generation #4

- Suno title: `SeatSwarm OST v2 — 01`
- File: `app/Assets/Sound/Drive/opening.m4a` · target 30 s · 16 bars · 96 BPM · D major · 3/4 · Title · LV 3
- Instrumental: yes · Lyrics field: `[Instrumental]` · Exclude Styles: `vocals, erhu`
- Prompt length: 411 characters

Styles (English):

> Instrumental title loop, D major, 96 BPM, 3/4, 16 bars — pick out A5 C#6 E6 on a close music box on beat 1, the “and” of 2 and beat 3. Answer B5 A5 on beats 1 and 3 of bar 2. Let F#5 fall alone in bar 3. Leave bar 4 empty. At bar 5 mute the box and give the reply to flute over single harp plucks. Bring the box back at bar 9 as flute drops out. Land on D5 in bar 15. Keep bar 16 silent and loop to the bare A5.

Listen for: The third note comes half a beat after the second. After the empty bar, a breath replaces the metal teeth.

## 02 · Wheels on the Orchard Road / 果園路上的車輪 (book p.5) — generation #5

- Suno title: `SeatSwarm OST v2 — 02`
- File: `app/Assets/Sound/Drive/base-bus.m4a` · target 96 s · 48 bars · 90 BPM · D major · 3/4 · Bed · LV 4
- Instrumental: yes · Lyrics field: `[Instrumental]` · Exclude Styles: `vocals, erhu`
- Prompt length: 511 characters

Styles (English):

> Instrumental bus puzzle accompaniment, D major, 90 BPM, 3/4, 48 bars — pluck D2 on upright bass and A3 on muted nylon guitar, then tuck C#4 E4 into the back half of the bar. Walk the bass D2 C#2 B1 A1 across four downbeats. Brush only beats 2 and 3. Leave beat 3 of every eighth bar completely empty. At bar 17 cut brushes and upright bass. Let the guitar thumb take the bass line alone one octave higher. Restore the guitar chords at bar 25, bass and brushes at 33. Shorten A1 in bar 48 and loop cleanly to D2.

Listen for: The guitar thumb keeps the wheels turning when the brushes and bass fall away.

## 05 · Six Cups, Eight Paws / 六隻茶杯，八隻爪子 (book p.8) — generation #6

- Suno title: `SeatSwarm OST v2 — 05`
- File: `app/Assets/Sound/Drive/base-cafe.m4a` · target 96 s · 48 bars · 90 BPM · D major · 3/4 · Bed · LV 4
- Instrumental: yes · Lyrics field: `[Instrumental]` · Exclude Styles: `vocals, erhu`
- Prompt length: 496 characters

Styles (English):

> Instrumental café seating accompaniment, D major, 90 BPM, 3/4, 48 bars — start upright bass on D2, then pinch F#3 A3 E4 on muted electric piano halfway through beat 1. Answer on beat 3 with a shorter chord. At bar 5 put G1 then F#1 under dry brush taps on beats 2 and 3 of each bar. In bar 8 leave beat 3 silent. At bar 17 pull the keys and brushes out for two bars. Let bass walk G1 A1 alone, then give beat 3 back to the keys. End bar 48 with a clipped A1, one empty beat and a loop back to D2.

Listen for: The bass arrives before the keys. You should be able to tap the missing third beat in bar 8.

## 08 · A Gap Between the Ears / 耳朵之間的空隙 (book p.11) — generation #7

- Suno title: `SeatSwarm OST v2 — 08`
- File: `app/Assets/Sound/Drive/base-theater.m4a` · target 96 s · 48 bars · 90 BPM · D major · 3/4 · Bed · LV 3
- Instrumental: yes · Lyrics field: `[Instrumental]` · Exclude Styles: `vocals, erhu`
- Prompt length: 490 characters

Styles (English):

> Instrumental theater puzzle accompaniment, D major, 90 BPM, 3/4, 48 bars — bow D2 on muted cello and set a second cello’s F#3 A3 double stop beneath viola E4. Release the whole chord before beat 3 and leave that beat empty. Use one bow per bar. At bar 17 let the second cello rest. Hold only G2 and D4. At bar 19 cut the viola and bow F#2 B2 on cello in separate bars. Bring viola back without vibrato in bar 25. At bar 48 shorten the A2 E3 fifth to one beat, rest two and loop to bowed D2.

Listen for: The room opens up when the inner notes vanish. The cello stays just as quiet.

## 09 · Stay for the Scary Part / 陪我看到最後 (book p.12) — generation #8

- Suno title: `SeatSwarm OST v2 — 09`
- File: `app/Assets/Sound/Drive/color-theater.m4a` · target 96 s · 48 bars · 90 BPM · D major · 3/4 · Lead · LV 2
- Instrumental: yes · Lyrics field: `[Instrumental]` · Exclude Styles: `vocals, erhu`
- Prompt length: 459 characters

Styles (English):

> Instrumental theater lead, D major, 90 BPM, 3/4, 48 bars — tongue A4 C#5 E5 softly on muted French horn, one quarter each. Cello marks each downbeat with a short bow. In bar 17 lean B4 into D5 on beats 1 and 3 with a full beat of silence between. Answer C#5 A4 the same way in bar 18. Hold A4 in bar 19. Cut the horn in bar 20 and pass F#4 D4 to a single bowed cello. Give the horn its first unmuted D5 at bar 47. Leave bar 48 empty and loop back to muted A4.

Listen for: The horn waits a full beat for each reply. A bow finishes what the breath started.

## 11 · Petals Down the Aisle / 一路撒花 (book p.14) — generation #9

- Suno title: `SeatSwarm OST v2 — 11`
- File: `app/Assets/Sound/Drive/base-wedding.m4a` · target 96 s · 48 bars · 90 BPM · D major · 3/4 · Bed · LV 2
- Instrumental: yes · Lyrics field: `[Instrumental]` · Exclude Styles: `vocals, erhu`
- Prompt length: 442 characters

Styles (English):

> Instrumental garden wedding accompaniment, D major, 90 BPM, 3/4, 48 bars — pluck D2 on upright bass while harp rolls F#3 A3 C#4 E4 C#4 A3 in six even eighths. Lift the last two notes out of every eighth bar and leave beat 3 silent. At bar 25 drop the bass to B1. Let harp climb D3 F#3 A3 C#4, then cut it for one full bar at 27. Bass takes the three steps alone on G1 D2 G2. Return the harp in bar 28. Damp bar 48 after beat 2 and loop to D2.

Listen for: Six harp notes make a small arch. In bar 27 the three bass notes should sound like Duckling borrowing a grown-up stride.

## 12 · Two Paws Under the Arch / 拱門下，牽著你 (book p.15) — generation #10

- Suno title: `SeatSwarm OST v2 — 12`
- File: `app/Assets/Sound/Drive/color-wedding.m4a` · target 96 s · 48 bars · 90 BPM · D major · 3/4 · Lead · LV 2
- Instrumental: yes · Lyrics field: `[Instrumental]` · Exclude Styles: `vocals, erhu`
- Prompt length: 433 characters
- Melody order: played order (edited; see played-order-changes.md)

Styles (English):

> Instrumental wedding duet lead, D major, 90 BPM, 3/4, 48 bars — bow A4 C#5 E5 on violin and let harp answer B4 A4. Let harp keep time between violin phrases through bar 24. In bar 25 bow B4 D5 F#5 in one bow, one note per beat. In bar 26 drop the violin and let harp answer A4 C#5 on beats 1 and 3. Leave beat 2 empty. At bar 27 strike the first shared G4, then let violin hold F#4 alone in bar 28. Rest bar 48 and loop to violin A4.

Listen for: The two voices never strike together until the G4 in bar 27. Listen for that first shared attack.

## 14 · The Deck Tilts Twice / 甲板輕晃兩下 (book p.17) — generation #11

- Suno title: `SeatSwarm OST v2 — 14`
- File: `app/Assets/Sound/Drive/base-ferry.m4a` · target 96 s · 48 bars · 90 BPM · D major · 3/4 · Bed · LV 2
- Instrumental: yes · Lyrics field: `[Instrumental]` · Exclude Styles: `vocals, erhu`
- Prompt length: 494 characters

Styles (English):

> Instrumental ferry puzzle accompaniment, D major, 90 BPM, 3/4, 48 bars — sound D2 on a soft low French horn. Rock two electric piano dyads, F#3 C#4 and A3 E4, on the offbeats after 1 and 2. Leave beat 3 dry. Keep that rocking figure as the horn changes notes each bar. At bar 33 cut the keys for two bars. Let the horn move from G2 to A2 with a full beat of air after each. Bring the keys back alone in bar 35. Return the horn at bar 37. Let A2 fade entirely by beat 3 of bar 48 and loop to D2.

Listen for: The keys rock twice against three steady beats. At the first sight of the pier, only the low horn remains.

## 15 · Duckling Goes First / 小鴨先上船 (book p.18) — generation #12

- Suno title: `SeatSwarm OST v2 — 15`
- File: `app/Assets/Sound/Drive/color-ferry.m4a` · target 96 s · 48 bars · 90 BPM · D major · 3/4 · Lead · LV 2
- Instrumental: yes · Lyrics field: `[Instrumental]` · Exclude Styles: `vocals, erhu`
- Prompt length: 442 characters

Styles (English):

> Instrumental ferry lead, D major, 90 BPM, 3/4, 48 bars — breathe A4 C#5 E5 on a close wooden flute with a short gap after A4. Answer on glass every fourth bar through bar 32. In bar 33 lift B4 D5 G5 on 1, the “and” of 2 and 3 in one breath. Drop to E5 D5 on beats 1 and 3 of bar 34. Leave beat 2 empty. In bar 35 silence the flute and pass C#5 A4 to glass. Return flute alone on F#4 in bar 36. Empty bar 48 and loop to the first breath on A4.

Listen for: G5 is the first clear view over the rail. Count two separate pier lights in the glass reply.

## 17 · The Drummer Tries the Big One / 鼓手試大鼓 (book p.20) — generation #13

- Suno title: `SeatSwarm OST v2 — 17`
- File: `app/Assets/Sound/Drive/base-concert.m4a` · target 96 s · 48 bars · 90 BPM · D major · 3/4 · Bed · LV 4
- Instrumental: yes · Lyrics field: `[Instrumental]` · Exclude Styles: `vocals, erhu`
- Prompt length: 454 characters

Styles (English):

> Instrumental concert seating accompaniment, D major, 90 BPM, 3/4, 48 bars — plant D2 on plucked bass and play a hand drum low, rim, palm on 1, the “and” of 2 and 3. Pick A3 F#3 C#4 on muted guitar between the hits. At bar 13 strike bass G1 with one deep drum hit. Cut all three parts for beats 2 and 3. In bar 14 let guitar carry the drum rhythm alone. Rebuild with bass at bar 15 and fingertips at 16. Mute beat 3 of bar 48 and loop to the first low D2.

Listen for: One deep hit should clear two full beats. The fingers on the guitar keep the drummer’s accent after the drum disappears.

## 20 · Room for One More / 再坐一位 (book p.23) — generation #14

- Suno title: `SeatSwarm OST v2 — 20`
- File: `app/Assets/Sound/Drive/joy.m4a` · target 96 s · 48 bars · 90 BPM · D major · 3/4 · Joy · LV 3
- Instrumental: yes · Lyrics field: `[Instrumental]` · Exclude Styles: `vocals, erhu`
- Prompt length: 535 characters

Styles (English):

> Instrumental comfort counterline, D major, 90 BPM, 3/4, 48 bars — enter on bass flute F#3 halfway through beat 1, leaving the downbeat bare. Withhold glass and viola until bar 2. Answer with soft glass A4 E5 B4 on the offbeats and one bowed viola B4 on beat 2. Leave the bottom octave clear. Every eighth bar, remove glass and viola, let flute finish on beat 2 and leave beat 3 silent. At bar 17 give D4 to flute alone, then hand the offbeats back to glass. Hold a steady level. End with a bare flute E3, rest one beat and loop to F#3.

Listen for: Bring the layer up halfway. The gaps in the tune should start to glitter, yet the original melody should still be easy to hum.

## 21 · Every Window Shines / 每扇窗都有光 (book p.24) — generation #15

- Suno title: `SeatSwarm OST v2 — 21`
- File: `app/Assets/Sound/Drive/lanternNight.m4a` · target 60 s · 32 bars · 96 BPM · D major · 3/4 · Ending · LV 5
- Instrumental: yes · Lyrics field: `[Instrumental]` · Exclude Styles: `vocals, erhu`
- Prompt length: 510 characters

Styles (English):

> Instrumental festival ending loop, D major, 96 BPM, 3/4, 32 bars — play A4 C#5 E5 on flute on 1, the “and” of 2 and 3. Let glass bells answer B5 A5 over hand drum fingertips. At bar 9 give the call to violin and remove flute. In bar 17 stop drum and bells for eight bars. Play B4 D5 on violin with one beat of silence between the notes. At bar 25 bring flute and violin together an octave apart. Let the drum return on beat 1 of each bar through bar 30. Ring D6 in bar 31, rest bar 32 and loop to the flute A4.

Listen for: The first time flute and violin agree should feel like seeing all the windows light at once. The drum is gone by the last bell.

## 22 · Save Me a Seat Tomorrow / 明天也幫我留個位 (book p.25) — generation #16

- Suno title: `SeatSwarm OST v2 — 22`
- File: `app/Assets/Sound/Drive/quietRideHome.m4a` · target 45 s · 24 bars · 96 BPM · D major · 3/4 · Ending · LV 1
- Instrumental: yes · Lyrics field: `[Instrumental]` · Exclude Styles: `vocals, erhu`
- Prompt length: 468 characters

Styles (English):

> Instrumental homeward ending loop, D major, 96 BPM, 3/4, 24 bars — play A4 C#5 E5 on close felt piano on 1, the “and” of 2 and 3. Let the left hand answer B3 A3, leaving beat 2 empty. Use one piano, half pedal, no other players. In bar 9 lift the right hand completely. Carry B3 D4 and C#4 A3 with the left hand across two bars. At bar 17 bring the right hand back on A4 over a single low D3. Settle on D4 in bar 23. Clear the pedal, rest all of bar 24 and loop to A4.

Listen for: The left hand gets to sing the question. Hold the silence after D4 long enough to hear the pedal come up.

## Sting reference (not generated; cut from the matching lead)

### 04 · Dog Shifts Over (cut from 03, book p.7)

Arrangement guide: Instrumental bus arrival sting, D major, 90 BPM, 3/4, 2 bars — tap A4 C#5 E5 on felt piano at beat 1, the “and” of 2 and beat 3. Double the first attack with one short bass D2 and a soft glass A4. Leave the first half of beat 2 empty. In bar 2 touch C#2 and glass A4 on the downbeat under B4, then cut bass and glass. Rest beat 2. Let piano alone place A4 on beat 3. Stop at four seconds without a repeat. Leave the next downbeat to the bus loop.

Listen for: The last A4 belongs to the piano alone. It should still make sense if you start listening at 2.8 seconds.

### 07 · Owl Has Heard Enough (cut from 06, book p.10)

Arrangement guide: Instrumental café arrival sting, D major, 90 BPM, 3/4, 2 bars — flick D5 B4 G4 on electric piano on 1, 2 and the last eighth. Pluck G1 under the first note and damp a glass F#4 immediately. Rest the first half of beat 3. In bar 2 play A4 F#4 on 1 and the “and” of 2. Give only the downbeat to bass F#1 and glass A4, then cut them. Keep beat 3 silent. Stop at four seconds, play once and leave the next downbeat to the café loop.

Listen for: Three taps, then two. Owl gets the last beat to itself.

### 10 · One Blanket, Four Paws (cut from 09, book p.13)

Arrangement guide: Instrumental theater arrival sting, D major, 90 BPM, 3/4, 2 bars — play B4 D5 on muted French horn on beats 1 and 3. Touch low G1 on plucked bass and glass F#4 on beat 1, then damp both. Keep beat 2 silent in each bar. On the second downbeat let the horn C#5 land over bass A1 and glass G4. Remove bass and glass at once. Set down a short horn A4 on beat 3. End at four seconds with no repeat. Leave the next B4 to the theater loop.

Listen for: The two empty middle beats make a throw and a catch. The final A4 must survive the cut to the last 1.2 seconds.

### 13 · A Step Closer (cut from 12, book p.16)

Arrangement guide: Instrumental wedding arrival sting, D major, 90 BPM, 3/4, 2 bars — bow B4 D5 F#5 in one violin stroke, one note per beat. Pluck bass B1 with glass F#4 on the first attack. At the bar line remove violin. Let harp place A4 C#5 on beats 1 and 3. Bass A1 and glass F#4 touch only the second downbeat. Damp them and leave beat 2 silent. Let the last harp note decay to four seconds. Play once, then give the next beat to the wedding loop.

Listen for: Three bowed notes climb. Two plucked notes reply. The heart has room to rise between the plucks.

### 16 · The Gull Turns Back (cut from 15, book p.19)

Arrangement guide: Instrumental ferry arrival sting, D major, 90 BPM, 3/4, 2 bars — send B4 D5 G5 up a wooden flute on 1, the “and” of 2 and 3. At the first B4 pluck bass G1 and tap glass F#4 once. Cut those two voices before beat 2. Turn the flute down to E5 on the second downbeat, over bass A1 and glass A4. Damp the bass and bell. Leave beat 2 completely empty and land on a short flute D5 at beat 3. End at four seconds, play once and yield to the ferry loop.

Listen for: The flute climbs three steps and comes down two. The turn should be funny even without the picture.

### 19 · A Pair of Earmuffs (cut from 18, book p.22)

Arrangement guide: Instrumental concert arrival sting, D major, 90 BPM, 3/4, 2 bars — tap G5 B4 G4 on glass bells on 1, the “and” of 1 and 3. Support the first tap with plucked G1. Leave beat 2 empty. Ring F#5 once on the second downbeat with bass F#1. Stop the bass immediately and let the glass resonance hang through beat 2. Damp it before beat 3 and leave that beat silent. Cut at four seconds without a repeat. The concert loop takes the next downbeat.

Listen for: Three taps become one. In the 1.2-second tail you should hear the edge of the ring disappear.

