# Verification

Run commands from the project root. The portable suite uses Swift 6.0.3, Python 3.9 or later, and Make. There are no external Swift packages. GitHub Actions pulls its runner image and checkout action first. Tests use local data and deterministic seeds.

| Command | Scope |
| --- | --- |
| `make verify` | G0 formatting check, G1 core build with warnings as errors, all portable targets and iOS Swift syntax, G2 source boundaries, E1 contributor checks, G3 release tests, G4 two independent runs against the golden files, all 48 stages, both campaign paths and G5 100 two-minute bot sessions |
| `make format` | Apply the pinned Swift formatter to all handwritten project Swift sources. The generator owns `core/Ride.swift`. |
| `make ios-qa` | On macOS, build and launch Debug and Release, check replay markers and capture 27 screens per configuration and profile a concert. Review images under `.ios-build/qa-*/`. |
| `make replay SEED=227` | Reproduce a deterministic run from a seed. A particular player trace also needs its input log. |
| `make swarm SESSIONS=100 TICKS=18000 GUARD=both` | Compare matching bot seeds across both guard settings. `REPORT` overrides the report destination. |
| `make variants` | Compare the four input profiles using identical seeds. |
| `make nightly` | N1 deep tests, N2 mutation checks and N3 strict 5,000-session classic swarm per guard setting, plus the 24,000-session campaign swarm |
| `make milestone` | Strict 10,000-session swarm per guard setting, including the full route |
| `bash lint/check-boundaries.sh --self-test` | Exercise deliberately broken examples and permitted controls without changing a source file. |

G2 uses a small offline checker. It catches imports, clocks, unseeded randomness, floating-point state, unstable hashes, common text and meter controls, named tuning literals and private functions whose names appear only at declaration in a core or swarm file. This last check is narrower than Periphery. The supplied SwiftLint configuration is optional for IDE use. E1 checks guide references against `docs/evals/cases.json`. A reviewer should read each answer for meaning when guidance changes.

G5 includes source checks and screenshot capture. Check overlays and player feedback visually. A clean syntax parse on Linux leaves the simulator build, physical iPhone performance, accessibility, audio, haptics and human playtests open. The manual milestone workflow covers the automated portion only.

GitHub Actions runs the portable and simulator jobs on pushes and pull requests. The Mac job builds from an extracted ZIP after checking every member against SHA256SUMS. The scheduled run adds four independent nightly jobs. For milestone evidence, select the milestone input on a manual run. Configure required checks and branch protection in the hosting repository if desired.
