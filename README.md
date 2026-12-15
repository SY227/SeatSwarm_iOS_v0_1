# Preference Seat Swarm

**iOS prototype 0.1 · A five-minute ride through the countryside**

![Opening scene rendered from the game geometry](docs/Opening.jpg)

The opening illustration above is an offline rendering of the scene. The playable project uses Swift, UIKit and SpriteKit. It starts directly on the bus, works offline and keeps its playtest files on the device.

## Run on a Mac

Install full Xcode, open it once to complete setup and install an iOS Simulator runtime for iOS 16 or later. Use Xcode 16 or later for the combined app and Swift 6 developer tools. From this extracted folder, run the following in Terminal.

```bash
bash Run_Seat_Swarm.sh
```

The launcher uses an already booted iPhone if possible, otherwise chooses a recent installed iPhone, then builds, installs and launches the app. It leaves the app's saved rides intact. No Homebrew, CocoaPods, API key, developer team or package download is needed for Simulator. Logs go to `.ios-build/`. To choose a device, use a name from `xcrun simctl list devices available` or a UDID.

```bash
SIMULATOR_DEVICE="iPhone 18 Pro" bash Run_Seat_Swarm.sh
```

To test on a physical phone, open `SeatSwarm.xcodeproj`, select the SeatSwarm target, set your team in Signing & Capabilities, then pick the connected iPhone and run. Use a unique bundle ID if Xcode asks. The app supports landscape in either direction.

## First ride

- Listen for the parrot and look for the two ducks. Try dragging the duckling from the lower left onto the upset purple owl. The ducks snuggle together and the owl finds a quiet spot.
- Tap a rider and then a destination if you prefer. Illuminated cushions accept moves. The strongest glow suggests a useful swap. Held drags preview expressions.
- A quick tap back on the original cushion cancels. To change destination, start on the moving pair and release on a different seat within the grace period. A two-finger tap undoes the previous exchange. On Simulator, hold Option to show two touches and click.
- Watch for a moving sunbeam, a row growing noisy or a passenger heading toward the door. A gold leaf marks a temporarily reserved cushion. An empty space can be just what the bunny wants.
- The ride lasts 5 minutes 10 seconds of active simulation. At the final door chime the cabin fills with warm light. Tap after the light settles for another arrangement. No score, countdown or loss screen appears.

## Playtest tools

| Command from the project folder | Result |
| --- | --- |
| `bash Run_Seat_Swarm.sh -demo` | Play a recorded solver ride. Tap to take over from a fresh start. |
| `bash Run_Seat_Swarm.sh -tools` | In Debug, hold with three fingers for the paused tuning panel. |
| `bash Run_Seat_Swarm.sh -replayLast` | Play the last completed local ride, or start normally if none exists. |
| `bash ci/mac-qa.sh` | Build Debug and Release, launch both, verify reference replay hashes and check for text nodes. Keep both screenshots and logs in the QA folder. |
| `make verify` | Run the portable checks with Swift 6.0.3 and Python 3.9 or later. |
| `make deep` | Run longer property checks, transaction scenarios and replay corruption tests. |
| `make milestone` | Run the full 20,000-session comparison. Each configuration uses the same seeds. |

Local saves are available from Files under On My iPhone → Preference Seat Swarm. The app writes `CurrentRide.json` periodically and on backgrounding. At the end it writes `LastRide.json`. Each has a matching metrics file. These are rolling files and a later session can replace them. To reproduce a copied trace, use `swift run -c release SeatReplay --file /path/to/LastRide.json` and compare its last hash with the metrics file. To find the Simulator data folder, run `xcrun simctl get_app_container booted ai.foxforgestudio.SeatSwarmPrototype data`.

## Evidence and tuning

Read the [verification report](docs/Verification.md), [decisions](docs/decisions.md), [invariant register](docs/invariants.md), [test protocol](docs/Playtest.md) and [automation notes](ci/README.md). The game uses the manifest's provisional defaults. Leave the guard on for the first playtest.

Edit `core/Venues/bus.json` and `tuning/default.json`, then run `python3 tools/bake.py` to regenerate the pure Swift constants. Run `python3 tools/make_project.py` if adding or removing app or core Swift files. Changes to the simulation can alter replay hashes. Review the behavior before intentionally updating those fixtures with `swift run -c release SeatReplay --record`.
