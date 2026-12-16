# Concert performance check

Use a physical iPhone 12 or newer on the Release configuration. Set the scheme’s launch arguments to `-qaTour -qaPerformance` for this run. That isolates the route from the player’s progress. Select the connected phone, then profile the SeatSwarm process with Time Profiler, Animation Hitches and Points of Interest in Instruments. Include thread scheduling and stacks. Run for at least 302 seconds from the first concert callback. Save the Instruments recording securely.

The QA route exports `Performance.json` to Documents with the monotonic uptime of each callback. Export the matching points of interest in Instruments. Use a common time origin, converting Instruments offsets to the same epoch using the first Frame update interval. Exclude setup frames outside the measured route. Only use observed timestamps.

| Input | Columns in order | Units |
| --- | --- | --- |
| frames.csv | seconds | Monotonic callback time in seconds, including warm-up |
| signposts.csv | start_seconds,end_seconds,name | Begin and end in the same time base, then the interval label |

The command below converts the callback times from the game and validates the two exports. Replace the quoted model with the actual phone.

```bash
python3 -c 'import json; print("seconds",*json.load(open("Performance.json")),sep="\n")' > frames.csv
make trace DEVICE="iPhone 12" FRAMES=frames.csv SIGNPOSTS=signposts.csv
```

The checker ignores two seconds of warm-up, then measures five complete minutes. It writes `hitches.csv` even when a threshold is exceeded. It checks every interval over 33 ms, p95 ≤16.7 ms, peak ≤50 ms and at most one interval over 33 ms in each minute. A signpost overlap establishes timing only. Inspect the stacks, blocked threads, GPU track and system-wide work before assigning a cause.

The v0.5 data contains only callback timestamps. It cannot identify the source of the 1,082 ms interval. Never substitute the synthetic validator fixtures or hosted simulator telemetry for a device run.

For the CI import, place the reviewed, anonymized CSV exports under `docs/evidence/v0.6/device/` as `frames.csv` and `signposts.csv`. Add `model.txt` with the phone model on one line. Do not commit device identifiers or a raw Instruments archive. The tag check requires all three files. Document the recording date, OS, source revision and attribution separately.
