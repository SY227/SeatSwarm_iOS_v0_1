# Preference Seat Swarm

Start with `core/Types.swift`, `tests/properties/` and `tuning/default.json`.

- Run `make verify` with the Swift toolchain in `.swift-version`. Attach gate output or a failing seed to every change.
- Every bug fix needs a failing-first property or replay under `tests/regressions/`.
- Keep the simulation deterministic. Use standard-library-only Swift, seeded randomness and integer ticks in `core/`.
- Change feel values in `tuning/default.json`, then run `python3 tools/bake.py`. Cite the glossary term and tuning key.
- Keep gameplay text-free. Put diagnostics outside `app/Render/Gameplay/`.
- Regenerate `SeatSwarm.xcodeproj` with `python3 tools/make_project.py` after changing the app or core file list.
- Run `make ios-qa` on macOS and review both screenshots. Check tactile feel on a physical phone.
- Record measured tradeoffs in `docs/decisions.md` before retiring a variant.
