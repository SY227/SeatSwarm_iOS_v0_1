# Preference Seat Swarm

Start with `core/Types.swift`, `tests/properties/` and `tuning/default.json`.

- Run `make verify` with the Swift toolchain in `.swift-version`. Attach gate output or a failing seed to every change.
- Every bug fix needs a failing-first property or replay under `tests/regressions/`.
- Keep the simulation deterministic. Use standard-library-only Swift, seeded randomness and integer ticks in `core/`.
- Change feel values in `tuning/default.json`, then run `python3 tools/bake.py`. Cite the glossary term and tuning key.
- Keep gameplay text-free within the padded play area. Permit rule art, a checklist and the happy count in reserved margins. Put diagnostics outside `app/Render/Gameplay/`.
- Regenerate `SeatSwarm.xcodeproj` with `python3 tools/make_project.py` when app, core, stageio or flow sources change.
- Run `make ios-qa` on macOS and review all 27 screenshots in each build. Check tactile feel on a physical phone.
- Record measured tradeoffs in `docs/decisions.md` before retiring a variant.
- Edit content/stages/ for campaign rooms. Run make stages and make campaign before accepting changes to replay witnesses.
- Run make swarm STAGES=all BOTS=500 to compare all five personas with each guard setting.
