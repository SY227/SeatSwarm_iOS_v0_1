# Seat Swarm

**Release candidate** · iOS 0.9.0 · Build 17

The [Build 17 verification notes](docs/evidence/build17/README.md) cover idle rendering, the five playtest changes and the 27-image Release gallery. All 22 OST v2 edits remain installed with preset A. [Review the measurements and rollback procedure](docs/Verification-OST-v2-install.md) and use the [blank listening sheet](docs/ost/integration/listening.csv) for the iPhone pass. Older audition and integration reports describe the pre-installation build.

![The countryside bus in the iPhone simulator](docs/Captures/Release-bus.jpg)

Help eight animal friends find seats on their way to the Lantern Festival. Every passenger seat is open to every rider. A bend in the road can put the sun on the wrong side of the bus. The bakery smells delicious to one rider and overwhelms another. Keep the ducks together, watch the scenery and let the passengers tell you what they need.

There are six venues and 48 stops. Each room ends when the last change has passed and the riders settle, or at its time limit. Everyone gets to the festival. Your best lanterns at each stop count toward the ending.

The first eight journey stops are free. Full Journey is one non-consumable purchase for the remaining 40 stops. The U.S. target price is $5.99. The app displays the StoreKit price for the current storefront. The album, Daily Seat and archive are free. The [Build 10 device pass](docs/evidence/build10/device-pass.csv), [sandbox purchase sheet](docs/evidence/build10/purchase-pass.csv) and [submission checklist](docs/AppStoreConnect-day-one-unlock.md) are for Simon.

A saved trip offers **Continue** and **Start from Beginning**. Confirming a reset clears stops, lanterns, stickers, postcards, Daily Seat history, Rush records and the paused ride. Your purchase, album visibility and other settings stay. The menu then offers Play. With Hints on, follow the paw from Duckling to the seat beside Mum. Gold window rims show which side faces the current view. Once everyone is happy, the arrival ticket shows whether another change is coming.

## Start on a Mac

Install full Xcode and open it once to finish setup, including an iOS Simulator runtime. This project supports iOS 16 and later. Download `SeatSwarm_build17.zip` to Downloads. Paste this block into Terminal at a normal shell prompt. Press Control-C first if zsh is waiting at `dquote>`.

```bash
dest="$(mktemp -d "$HOME/Desktop/SeatSwarm-Build17.XXXXXX")" &&
ditto -x -k "$HOME/Downloads/SeatSwarm_build17.zip" "$dest" &&
cd "$dest/SeatSwarm_build17" &&
shasum -a 256 --quiet -c SHA256SUMS &&
make run-store
```

The command above exercises the ticket at stop 9. For unrestricted Debug preview in the extracted folder, use `make run-sim`. The launcher looks for full Xcode even when the selected developer directory points at Command Line Tools. It picks a compatible iPhone, preferring a booted one, and builds, installs and opens the game. It does not change your system-wide developer directory. On Xcode 27 the launcher opens Device Hub for the selected phone after boot completes. On earlier Xcode versions it uses Simulator. To choose another installed simulator, use its name or UDID.

```bash
xcrun simctl list devices available
SIMULATOR_DEVICE="iPhone 17 Pro" bash Run_Seat_Swarm.sh
```

For a renamed Xcode installation outside the usual locations, set `DEVELOPER_DIR` to that app’s `Contents/Developer` folder in your shell. The launcher needs Python 3. No package manager, external services or paid developer membership are required to use the simulator.

If you hear music before a window appears, open Device Hub from Xcode’s Open Developer Tool menu and select the running iPhone. The following command also opens the first booted iPhone on Xcode 27. It leaves the game running.

```bash
phone="$(xcrun simctl list devices booted | sed -nE 's/.*iPhone.*\(([A-F0-9-]{36})\) \(Booted\).*/\1/p' | head -n 1)"
test -n "$phone" && open "devices://device/open?id=$phone"
```

## Build 17 verification

Run `make ost-install-check` with Python 3, NumPy, FFmpeg and ffprobe. The command checks the installed music, the rest of the sound inventory, rollback, release identity and gallery. Native profiles require Xcode. Use `make upgrade-check` for the complete suite.

### Build 10 features and hardware review

Use **Rush & Remix** on the menu to try a faster ride or a venue puzzle. Clear stop 8 to open both Bus modes for free. Full Journey includes all six venues. A three-rider sweep adds two seconds once per Rush wave. In the campaign and Daily Seat, look for Ripple and Par stamps. A new Daily theme rotates each week.

Look for Dog’s lantern tag, a shared ribbon and a small paper boat as you travel. Turn off Haptics in Settings or use Reduce Motion for gentler movement.

Run `make upgrade-check` from a clean checkout. Review the [Build 10 verification report](docs/Verification-build10.md) before using the hardware worksheets. Linux marks Apple-only tests as skipped. StoreKit tests require Xcode and iOS 26.2, the newest compatible installed pair from 26.6 onward, and a separate iOS 26.5 diagnostic.

Simulator profiles keep the wall-clock intervals and measure main-thread work, including render preparation. On a physical iPhone, record the actual frame intervals and attach the five-minute Instruments trace and hitch ratio. The hardware checks remain mandatory for release.

Keep results outside the source tree until review. The two earlier worksheets cover the final release scope. Leave checks for features unavailable in the tested build unsigned. Use a sandbox account and keep credentials out of the worksheets.

## First ride

1. On the first launch, watch the short opening or tap to skip. Scroll the note to see what everyone needs. Tap Duckling on the list or in the bus to show all of Duckling’s wishes. Drag Duckling onto Owl to sit with Mum. Four seconds of comfort complete the first room.
2. Tap a different rider to change the note. Tap the same rider or empty space to return to the list. Drag over a seat to preview the checkboxes and happy count. Release to commit. Watch for the paw trail. Tap the curved arrow after a swap or use the two-finger shortcut to undo. Tap the hint on the note for a clue, a trail and then a destination. Pinch to zoom. Tap a rider in the margin to bring them back into view. A quick tap on the original cushion can retract a pending swap.
3. Tap the yellow ticket at the top left to pause. Resume, restart the stop, open Settings or return to the map. VoiceOver Escape opens this same menu. The fast-forward ticket appears while the riders are comfortable and another change is coming. Hold it to travel at triple speed.
4. A stop always awards a lantern. Silver and gold depend on when everyone first becomes happy. Each standing exchange punches the ticket. Undo removes the corresponding punch. The result shows your moves, the recorded route’s par and the gold time. There is no move limit. See the [timing model](docs/lanterns.md) for the calibration behind each threshold. On the result card choose Next stop or return to the map. A replay can improve your record. Collect 100 of the 144 lanterns for Lantern Night. The other ending is Quiet Ride Home.
5. The pause ticket and backgrounding save a checkpoint. From the map, go back to the title screen and tap **Play** to continue. Selecting a different stop asks for confirmation before replacing the paused ride. Restart in Pause defaults to Keep playing. The latest checkpoint replaces the preceding one. Existing v0.2 saves retain one lantern per completed stop and keep the player's settings.

### Reading the room

The note lists riders who need help first, then riders away from a seat, then happy riders. An open circle marks an unmet wish or a rider away from a seat. A filled chair marks a happy rider. Drag across a seat to see its neighbours before dropping. The dashed outline for a quiet wish includes people up to two links away.

| Venue | Who counts as a neighbour |
| --- | --- |
| Bus | A bench mate. The row behind and the other side of the aisle do not count. |
| Café | A bench mate or a rider directly across the same table. |
| Theater or concert | Someone directly beside the seat in the same row. |
| Wedding | A linked seat beside, directly ahead, directly behind or facing across the same table. |
| Ferry | The next seat along the bench. |

The signs show required wishes. A tick means satisfied, a cross means unmet, and dots mean the rider is moving. A number after the arrow predicts the result of a swap. The mark **→ ~** means the count may change before your rider lands. The paper note includes bonus wishes, which never count against the happy total. A crossed-out portrait means the two riders want space. In Settings choose Always, When unhappy or On tap. In VoiceOver, focus the rider and use the Move to seat actions. The note responds to Dynamic Type.

The opening eight stops take 1, 2, 3, 5, 6, 7, 8 and 10 exchanges on the recorded route. Stop 2 allows a full minute and finishes early once everyone settles. If a swap makes the seating worse, a short sound and red wish make it clear what changed. Undo returns to the moment before the move. You can use the space when Dog or Skunk steps away. They return to an empty seat by the door. The conductor behind the glass is part of the cab.

The bundle ID is unchanged. Existing progress, settings, album entries and paused rooms are read from the same container. The old room definitions are bundled for replays and migration, including seats that have moved in the new layouts.

### Daily Seat and the album

Open the map and go back to the title screen. Choose **Daily Seat** to play today’s puzzle, return to any earlier date or browse permanent stickers. Dates follow UTC. The album records the moments, locations and ways to earn the stickers. To hide both features, turn off **Daily Seat & album** in Settings. Your progress stays on this device. The journey map also leads to three postcard goals for each venue.

For an IAP-free build, add `SEAT_ARCADE` to Active Compilation Conditions in the app target.

## Test purchases

Use `make run-store` to see the gate at stop 9 in Debug. This launches with `-store`. A command-line launch cannot attach the Xcode StoreKit test configuration. For simulated purchases, run the **LocalStore** scheme in Xcode. For automated transactions, use `make unlock-store`.

The default Debug scheme lets you play all six venues in order without paying. To try the purchase sheet, select the **LocalStore** scheme in Xcode. It uses an isolated $5.99 non-consumable product. Try cancelling, restoring and buying, including while offline. Release lets players finish stops 1–8 free. Stop 9 and the later venues require the verified full journey purchase. Restore is also in Settings. The App Store Connect product must match `ai.foxforgestudio.SeatSwarm.fullJourney`. Storefront prices come from StoreKit.

## Playtest options

Use `bash Run_Seat_Swarm.sh` followed by one or more arguments. Use the default Debug build for these shortcuts. Direct room launches bypass campaign progression.

| Argument | Effect |
| --- | --- |
| `-opening` | Show the introduction again even with saved progress. |
| `-camera roofOff76` | Use the shipping roof-off projection. |
| `-signs off` | Compare the same room with the bubbles hidden. |
| `-showUIFrames` | Draw the padded room and its UIKit frames in Debug. |
| `-stage 48` | Enter any stage by its number from 1 to 48. |
| `-directRide` | Enter the first room without campaign progression. |
| `-noStory` | Hide the story stamps and vignettes. |
| `-noDailySeat` or `-noAlbum` | Hide either part of the journal for a comparison. |
| `-noChains`, `-noSurprises`, `-noJuice`, `-noCompletion`, `-noLessons` | Turn off the respective cosmetic feedback, wish changes or sign demonstrations. |
| `-classic` | Play the original 310-second v0.1 bus. |
| `-demo` or `-replayLast` | Watch the original recorded solution or the most recent completed local ride. |
| `-visualOnly` | Disable the systemic scenery preference while keeping the painted view. |
| `-store` | Enable StoreKit in Debug. Use the LocalStore scheme for the local product. |
| `-tools` | In a Debug build, hold three fingers to open the tuning panel during play. |

## Physical iPhone and saved files

Open `SeatSwarm.xcodeproj`, select the SeatSwarm target, choose your team in **Signing & Capabilities**, select the paired iPhone and press Run. The shipped bundle ID is `ai.foxforgestudio.SeatSwarmPrototype`. A different signing ID uses a separate app container.

In **Files → On My iPhone → Seat Swarm**, copy `Journey.json` and `PausedRide.json` (when present) to retain unlocks, best stage results and settings. The app periodically writes `CurrentRide.json` and saves `LastRide.json` when a ride finishes. Each trace has a matching metrics file. Copy the files before further testing because they roll over. Truncated, corrupt or future journey saves fall back to a fresh start. Use the following commands to locate the simulator container and check a copied trace against its final hash.

```bash
xcrun simctl get_app_container booted ai.foxforgestudio.SeatSwarmPrototype data
swift run -c release SeatReplay --file "$HOME/Downloads/LastRide.json"
```

## Verification and packaging

From the project directory use Make, Python 3.9 or later and Swift 6.0.3 for the pinned portable checks. The iOS build uses Xcode’s compiler. The app and portable targets have no external Swift packages.

| Command | What it does |
| --- | --- |
| `make unlock-check` | On a Mac, run the Swift release tests, unlock lints, package, gallery, StoreKit tests, Release and Arcade builds, frame checks, source checks and mutations. A successful run refreshes the automated register. |
| `make unlock-store` | Run the hosted local purchase tests and ticket layouts in an iPhone simulator. |
| `make unlock-mutate` | Confirm that four intentionally broken policies fail their specific tests in temporary copies. |
| `make upgrade-check` | Run the release gate and compare generated waves, replay hashes, mastery, archive, visibility and access controls. |
| `make release-check` | Verify source, new properties, held-out scoring, identity and native gates. A missing required runtime blocks the run. |
| `make clarity-check` | Build 8 properties, independent lantern validation, audio, evidence checks and native simulator cases. Linux marks Mac-only measurements SKIPPED. A missed target returns a non-zero exit. |
| `make verify` | Check formatting, compilation, resources, imports, guide references, tests, reference hashes, all stages, both campaign paths and smoke sessions. |
| `make test` | Run release XCTest. |
| `make all-drops` | Try every seated rider at every other seat once per second across 48 stops, with both replay metadata bits. |
| `make personas` | Recreate the human and novice timing samples across 200 paired runs per stop. |
| `make stages` | Check the 48 stage definitions, timed solutions, sampled recovery paths and replay witnesses. |
| `make swarm STAGES=all BOTS=500` | Run 24,000 complete sessions. Write `swarm/reports/stages.md` and counterexamples under `replays/seeds/`. |
| `make campaign` | Replay both campaigns and compare their 80 flow events per route. |
| `make novice` | Check the curve and 200 novice runs across the opening eight stops. |
| `make deep` | Extend the property, replay, transaction and fuzz checks, including 100,000 or more exact previews and 3,650 daily puzzles. |
| `make performance` | Save a five-minute Release concert profile and enforce the frame budget. |
| `make stress` | Profile 200 synthetic riders and 48 signs on a separate simulator scene. |
| `make evidence` | Verify the source fingerprint and the files in the Release gallery. |
| `make mutate` | Introduce at least 100 targeted defects in isolated source copies and check detection. |
| `make nightly` | Run deep checks, mutation tests, the 10,000-session classic swarm and the stage swarm. |
| `make run-store` | Show the Debug purchase boundary. Use LocalStore for the test storefront. |
| `make run-sim` | Build and start the game in the iOS Simulator. |
| `make ios-qa` | Build Debug and Release, check the live scene and replay, capture 41 screens per build, and sample concert frame intervals and measure clearances on iPhone and an SE-sized viewport. For the tablet matrix run `SEAT_FRAMES_ONLY=1 SIMULATOR_DEVICE="iPad Pro 13-inch" make ios-qa`. See `.ios-build/qa-*/`. |
| `make store-captures` | Record an isolated tutorial exchange and a venue tour at native resolution. Select a device with `SIMULATOR_DEVICE`. Captures go in `.ios-build/showcase-*/`. |
| `make zip` | Write and recheck `dist/SeatSwarm_build17.zip` and `.zip.sha256`. Git checkouts include tracked paths. Extracted copies use the embedded file list. |

Direct portable equivalents follow. Adding `--strict` makes the swarm return a failure status for an unmet acceptance threshold.

```bash
swift build -c release
swift test -c release
swift run -c release SeatReplay --check-stages all
swift run -c release SeatCampaign --check
swift run -c release SeatSwarm --stages all --sessions 500 --strict --report swarm/reports/stages.md
```

### Direct Xcode commands

Pick an installed iPhone from `xcrun simctl list devices available`. Set `PHONE` to a matching name or UDID. The example uses iPhone 16. The Python selector resolves that name to a single device, even with multiple runtimes installed.

```bash
PHONE="iPhone 16"
mkdir -p .ios-build
xcrun simctl list devices available --json > .ios-build/phones.json
UDID=$(SIMULATOR_DEVICE="$PHONE" python3 ci/simulator.py .ios-build/phones.json "$(xcrun --sdk iphonesimulator --show-sdk-version)") &&
xcrun simctl bootstatus "$UDID" -b &&
xcodebuild -project SeatSwarm.xcodeproj -scheme SeatSwarm -configuration Debug -sdk iphonesimulator -destination "platform=iOS Simulator,id=$UDID" -derivedDataPath "$PWD/.ios-build/DerivedData" CODE_SIGNING_ALLOWED=NO build &&
xcrun simctl install "$UDID" "$PWD/.ios-build/DerivedData/Build/Products/Debug-iphonesimulator/SeatSwarm.app" &&
if [[ -d "$(xcode-select -p)/../Applications/DeviceHub.app" ]]; then open "devices://device/open?id=$UDID"; else open -a Simulator --args -CurrentDeviceUDID "$UDID"; fi &&
xcrun simctl launch --terminate-running-process "$UDID" ai.foxforgestudio.SeatSwarmPrototype
```

## Project guide

| Folder | Contents |
| --- | --- |
| `app/` | Native Swift, SpriteKit, UIKit, AVFoundation, artwork, sound and simulator tour. |
| `content/stages/` | One editable JSON document per stage, organized by venue. |
| `core/`, `stageio/`, `flow/` | Deterministic seating rules, validated loading and campaign progression. |
| `production/` | Blender scene and scripts, GLB and FBX props, optional Unity and Unreal import helpers. |
| `tools/`, `tests/`, `ci/` | Generation, test harnesses, content checks and packaging. |
| `replays/`, `swarm/reports/` | Golden recordings, diagnostic seeds and measured bot results. |
| `docs/` | [Verification](docs/Verification-build10.md), [Simulator gallery](docs/Captures/), [design decisions](docs/decisions.md), [invariants](docs/invariants.md) and [phone playtest](docs/Playtest.md). |

Regenerate the project after adding Swift sources with `python3 tools/make_project.py`. After intentional stage edits, inspect the solver results before using `swift run -c release SeatReplay --record-stages all` and `swift run -c release SeatCampaign --record`. For classic tuning, edit `tuning/default.json` and run `python3 tools/bake.py`. See the [changelog](CHANGELOG.md) for compatibility and [production notes](production/README.md) for editable assets.
