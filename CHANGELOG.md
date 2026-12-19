# Change history

## 0.9.0 · Build 17 · December 18, 2026

Continue a saved trip or start over while keeping purchases and settings. Follow Duckling’s first move, see which windows face the view, and watch the arrival indicator after solving a stop. The bus music now carries through the menu, map and settings. The game skips unchanged note and ticket updates during play.

## 0.9.0 · Build 16 · December 18, 2026

The rider note prepares the full-width Hint button before Undo disappears. At the end of a ride it switches to that layout and preserves the order VoiceOver reads. Existing purchase settings and soundtrack files are unchanged.

## 0.9.0 · Build 15 · December 18, 2026

The ticket now switches only the lanterns that change. The rider list moves the rows affected by a change of scenery. Full Journey checks whether a verified direct purchase remains unfinished after StoreKit returns and reconciles it under the same owner. This never starts another purchase.

## 0.9.0 · Build 14 · December 18, 2026

Rush now avoids drawing a rider detail panel that closes before the next frame. Simulator soundtrack checks reuse the Concert build and log slow frames with their named spans. The Release gallery adds Rush, Remix and a postcard. Preset A, audio assets and Full Journey settings remain unchanged.

## 0.9.0 · Build 12 · December 18, 2026

This candidate targets Rush Commuter cue timing, Ask to Buy settlement and the first Wedding frame. It retains all 22 OST v2 tracks, preset A and the original rollback bank. Device play, sandbox purchases, Instruments and listening review remain open.

## 0.9.0 · Build 11 · December 18, 2026

Installed 22 conformed OST v2 tracks. The game keeps its existing transitions, ducking, rider calls and sound effects. [Verification and the iPhone listening pass](docs/Verification-OST-v2-install.md) cover this candidate.

## 0.9.0 · Build 10 · December 17, 2026

Full Journey uses one path to settle verified purchases during checkout, on launch and on refresh. Simulator profiles now measure main-thread work and report scheduling gaps separately. The physical iPhone retains its original frame limits.

Rush Commuter and Venue Remix add six sets of optional rides. Earn Ripple and Par stamps on ordinary stops, and try the weekly Daily Seat themes. Archived puzzles and local saves carry forward.

Three keepsakes travel with returning passengers. The ticket and rider animations now coordinate with optional haptics. The music responds to chains and the last seat using the existing recordings.

## 0.9.0 · Build 9 · December 17, 2026

The ticket explains par. VoiceOver names nearby seats only when they matter. Stop 9 describes the street opening. Stage entry prepares artwork and audio before play. The release checks cover StoreKit setup, frame timing and landing cues.

## 0.8.0 · Build 8

Browse every rider’s needs in the margin. Select a rider to see which seats count, then drag to preview another seat. The ticket punches once per standing move. Lanterns still measure time to first happiness.

## 0.7.0 · Build 7 · December 16, 2026

- A single journey ticket appears before stop 9. The first eight stops, Daily Seat, the archive and the album stay free.
- The ticket shows the local App Store price when available. Restore or return to the map without losing your paused ride.
- StoreKit now checks existing purchases before loading a price. A verified refund locks new entries to the later stops and preserves progress.

## 0.6.0 · Build 6 · December 16, 2026

- Seat Swarm keeps your journey, local album and app identity. The Mac launcher opens your selected device in Device Hub on Xcode 27.
- Every cushion accepts a rider. A frown and a soft sound explain a move that hurts the room. Undo restores your previous seating.
- The conductor has a separate cab. Formerly reserved spaces are props, and riders who step off leave their seats free.
- Stop 2 has a one-minute cap. Lantern goals use timing from simulated players. Restart asks first, and crossing postcards have a way back to the map.
- Try a new daily seating puzzle, revisit any missed day and earn permanent stickers. Hide the journal in Settings.
- Look for sign demonstrations, chain reactions and lanterns on the map. Seating the right friends together adds stamps to each venue’s postcard.

## 0.5.0 · Build 5 · December 16, 2026

- Start with one swap on A Place Together and two on The Orchard Road. The first note keeps the drag instruction visible until you make a move. After four idle seconds, a ghost rider shows the drag once when hints and motion are on.
- Ask for a hint on the note, undo a swap with the ticket or a two-finger tap, and restart a stop from Pause.
- When a change could upset a prediction, the ticket shows “→ ~”. Tap an unhappy rider’s marker at the edge of the room to bring that rider back into view.
- Use the VoiceOver “Move to seat…” action to swap riders. The note adapts to larger text, and the iPad layout gives the signs more room.
- Listen for a four-bar theme at each venue and its opening notes at the crossing. Rider calls and stamps soften the music. Repeated stamps wait their turn, and the room celebrates once when everyone settles.
- The ferry’s wooden gangway now follows the curved hull.
- Try Daily Seat and the sticker album with the optional `-dailySeat` launch argument. Missed puzzles remain available in the free archive.

## 0.4.0 · Build 4 · December 16, 2026

- Look down into six roof-off venues with new floor plans for all 48 stops. Pinch to inspect the seats while the paper controls stay in the margins.
- Read each rider’s wishes on the overhead sign and the checklist on the note. Tap a rider to inspect their wishes or drag over a seat to preview a swap.
- Follow the ticket’s happy count as riders arrive and leave. Set the signs to show always, only for unhappy riders or on tap.
- Keep earned lanterns and preferences when changing builds. A saved room restarts if its seating plan has changed.

## 0.3.0 · Build 3 · December 15, 2026

- Pull back to see the moving scenery, zoom during a drag and pinch to inspect the seats at all six venues.
- Start directly with the duckling and owl. Hold a passenger for a preference bubble. The hint ladder can show a cause, paw trail or ghost target.
- Pause, return to the map or restore a mid-ride checkpoint. Enable Relax to slow the world clock. Hold the fast-forward ticket to reach the next change while the room is settled.
- Replay the 48 revised stops to earn up to 144 lanterns. Replays preserve the best result. The map tracks the 100 needed for Lantern Night.
- Hear a new opening, layered scores, six crossing stings, two endings and 128 rider calls. Test the full-journey purchase with the LocalStore scheme.
- Recover around unreadable stage files. Keep version-one bus replays and older campaign saves usable. The new stage recordings correspond to the updated 48 layouts and schedules.

## 0.2.0 · Build 2 · December 15, 2026

- Take the family from the morning bus to a lantern concert in 48 stages. Five new venues add table partners, aisle breaks, tall guests, drafts, speakers and pillars.
- Watch the windows and lights before a change in the view. Drag or tap a passenger to help them settle. The original ride remains available with `-classic`.
- Choose a stage on the journey map, continue a saved trip and adjust effects, music, haptics and motion. Two gentle endings depend on the best happy time earned in each stage.
- Bring the bus, blanket, ticket and lantern into Blender, or use the exchange files and optional editor helpers under [production](production/).
- Use the expanded graph, save and flow tests, 48 stage recordings, both campaign replays and the 13-screen simulator tour. The release includes a checksum index and reproducible packaging commands.
- Keep seats clear of the landscape sensor opening at the concert. Prevent a VoiceOver activation from replaying a completed room during the closing animation.

## 0.1 · Starting point

The original five-minute bus, eight animals, guarded swaps, timing controls, local traces and deterministic solver remain the compatibility baseline. See the [original verification record](docs/Verification.md).
