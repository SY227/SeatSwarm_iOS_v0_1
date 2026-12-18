# Linux and Mac, no package resolution beyond the toolchain.
SEED ?= 227
STAGES ?=
BOTS ?= 500
SESSIONS ?= 100
TICKS ?= 7200
GUARD ?= on
REPORT ?= swarm/reports/latest.md

.PHONY: verify format format-check build lint evals test golden smoke swarm variants replay deep mutate full-swarm nightly milestone ios-qa run run-sim stages

# Use a recipe so that even "make -j verify" stops on the first failed gate.
verify:
	$(MAKE) format-check
	$(MAKE) build
	$(MAKE) lint evals
	$(MAKE) test
	$(MAKE) golden
	$(MAKE) stages
	$(MAKE) static-room
	$(MAKE) campaign
	$(MAKE) smoke

format:
	python3 ci/format.py --write

format-check:
	python3 ci/format.py

build:
	python3 tools/bake.py --check
	python3 tools/make_project.py --check
	python3 ci/baseline.py
	python3 ci/check-package.py
	python3 ci/readability.py
	python3 ci/readout.py
	python3 ci/build6.py
	python3 ci/scope.py
	python3 tools/mutate.py --preflight
	python3 ci/frames.py --self-test
	python3 ci/islands.py --self-test
	python3 ci/device_trace.py --self-test
	python3 tests/regressions/test_calm.py
	python3 ci/diorama.py
	python3 tools/check_curve.py
	python3 tools/audio/drive_check.py
	python3 -B tests/regressions/CueDispatch.py
	python3 -B tests/regressions/PeekBinding.py
	python3 -B tests/regressions/ConcertBudget.py
	python3 -B tests/regressions/StoreIsolation.py
	python3 -B tests/regressions/RestartPresentation.py
	python3 -B tests/regressions/NotePaper.py
	python3 -B tests/regressions/RiderDetails.py
	python3 -B tests/regressions/TicketRedraw.py
	python3 -B tests/regressions/AlbumSections.py
	python3 -B tests/regressions/FirstDisplay.py
	python3 -B tests/regressions/SceneHandoff.py
	python3 -B tests/regressions/ConcertRows.py
	python3 -B tests/regressions/EndControls.py
	python3 -B tests/regressions/PaperReturn.py
	python3 -B tests/regressions/TicketEntry.py
	python3 -B tests/regressions/LayerSwitch.py
	swift build -c release --target SeatCore -Xswiftc -warnings-as-errors
	swift build -c release
	swiftc app/Audio/CallRotation.swift tools/audio/CallTests.swift -o .build/seat-calls
	.build/seat-calls
	find app core stageio flow -name '*.swift' -print0 | xargs -0 swiftc -frontend -parse

lint:
	bash lint/check-boundaries.sh

evals:
	python3 ci/evals.py

test:
	swift test -c release

golden:
	swift run -c release SeatReplay --check
	swift run -c release SeatReplay --check

smoke:
ifdef SMOKE_DIR
	# Keep generated replay seeds and machine-specific timings out of the source inventory.
	swift build -c release --product SeatSwarm
	mkdir -p "$(SMOKE_DIR)"
	bin="$$(swift build -c release --show-bin-path)" && cd "$(SMOKE_DIR)" && "$$bin/SeatSwarm" --seed "$(SEED)" --sessions 100 --ticks 7200 --guard on --report smoke.md
else
	$(MAKE) swarm STAGES= SESSIONS=100 TICKS=7200 GUARD=on REPORT=swarm/reports/smoke.md
endif

stages:
	swift run -c release SeatReplay --check-stages all
	swift test -c release --filter 'StageSolutionTests|StageProgressTests|StageValidationTests|GraphTests'

swarm:
ifneq ($(strip $(STAGES)),)
	swift run -c release SeatSwarm --seed "$(SEED)" --stages "$(STAGES)" --sessions "$(BOTS)" --strict --report swarm/reports/stages.md
else
	swift run -c release SeatSwarm --seed "$(SEED)" --sessions "$(SESSIONS)" --ticks "$(TICKS)" --guard "$(GUARD)" --report "$(REPORT)"
endif

variants:
	swift run -c release SeatSwarm --seed "$(SEED)" --sessions "$(SESSIONS)" --ticks 18600 --guard both --variants --probe --strict --report swarm/reports/variants.md

replay:
	swift run -c release SeatReplay --seed "$(SEED)"

deep:
	DEEP=1 swift test -c release

mutate:
	python3 tools/mutate.py

full-swarm:
	swift run -c release SeatSwarm --seed "$(SEED)" --sessions 5000 --ticks 18000 --guard both --probe --strict --report swarm/reports/nightly.md

nightly:
	$(MAKE) deep
	$(MAKE) mutate
	$(MAKE) full-swarm
	$(MAKE) swarm STAGES=all BOTS=$(BOTS)

milestone:
	swift run -c release SeatSwarm --seed "$(SEED)" --sessions 10000 --ticks 18600 --guard both --probe --strict --report swarm/reports/milestone.md

ios-qa:
	bash ci/mac-qa.sh

run run-sim:
	bash Run_Seat_Swarm.sh

.PHONY: campaign-swarm
campaign-swarm:
	$(MAKE) swarm STAGES=all BOTS=$(BOTS)
ifeq ($(BOTS),500)
	python3 tools/check_curve.py --swarm swarm/reports/stages.md
endif

.PHONY: campaign
campaign:
	swift run -c release SeatCampaign --check

.PHONY: zip
zip:
	python3 tools/package.py

.PHONY: store-captures
store-captures:
	bash ci/store-capture.sh

.PHONY: evidence performance stress
evidence:
	python3 ci/evidence.py

performance:
	bash ci/performance.sh

stress:
	bash ci/stress.sh

.PHONY: novice
novice:
	swift test -c release --filter 'RampTests|NoviceTests'

# The opening counts in a room with no subsequent event. This used to
# report 0/0 timely returns even with 50/50 complete solver certificates.
.PHONY: static-room
static-room:
	swift run -c release SeatSwarm --seed 227 --stages 2 --sessions 500 --strict --report .build/static-room.md


.PHONY: drops all-drops personas trace
drops:
	swift test -c release --filter EverySeatTests

all-drops:
	SW1_ALL=1 swift test -c release --filter EverySeatTests

personas:
	PERSONA_SEEDS=200 swift test -c release --filter LanternPersonaTests

trace:
	python3 ci/device_trace.py --device "$(DEVICE)" --frames "$(FRAMES)" --signposts "$(SIGNPOSTS)" --out hitches.csv

# Replay the historical audition in isolation. Run the Drive meter on the installed mix.
OST_PDF ?= docs/ost/SeatSwarm_Suno_Prompt_Book.pdf
OST_SOUND = --frown docs/ost/audition/hmm.wav --output docs/ost/acceptance.csv --check
OST_PY = python3 -B tools/ost
.PHONY: ost-check ost-baseline ost-current ost-proof ost-book ost-fresh ost-package
ost-check:
	@python3 -B ci/unlock_scope.py run tools/ost/lint.py --book "$(OST_PDF)"
	@python3 -B tools/audio/drive_check.py --loudness
	@python3 -B ci/unlock_scope.py run tools/ost/measure.py $(OST_SOUND)
	@python3 -B ci/unlock_scope.py run tools/ost/melody.py --check
	@python3 -B ci/unlock_scope.py run tools/ost/frown.py
	@$(OST_PY)/takes.py
	@$(OST_PY)/routing.py
	@$(OST_PY)/layout.py --book "$(OST_PDF)"
	@python3 -B tests/regressions/test_ost.py
	@$(OST_PY)/plaintext.py --check
	@python3 -B ci/frames.py docs/evidence/v0.6/iPhone.json docs/evidence/v0.6/SE.json docs/evidence/v0.6/iPad.json
	@echo "Historical score verified. OST v2 installed. LT-7 through LT-11 and D36 OPEN."

ost-current:
	@$(OST_PY)/measure.py --baseline --check

ost-fresh:
	@python3 -B ci/unlock_scope.py run tools/ost/measure.py $(OST_SOUND) --check
	@$(OST_PY)/layout.py --verify
	@$(OST_PY)/reader.py --linked --check

ost-baseline:
	@$(OST_PY)/baseline.py "$(OST_PDF)"

ost-book:
	@$(OST_PY)/typeset.py
	@$(OST_PY)/plaintext.py
	@$(OST_PY)/reader.py
	@$(OST_PY)/reader.py --linked

ost-proof:
	@$(OST_PY)/layout.py --proof

ost-package:
	@$(OST_PY)/package_ost.py

# Build-time Seat Swarm integration. The listener and lossless masters remain outside the app.
OST_INTEGRATION_OUT ?= docs/ost/integration/acceptance.csv
OST_POLICY ?= tools/ost/strategy.py
.PHONY: ost-integrate-check ost-integrate-lint ost-integrate-mutate ost-revert-check ost-integration-package ost-drive ost-listen
ost-integrate-lint:
	@python3 -B ci/unlock_scope.py run tools/ost/integrate.py lint

ost-integrate-check:
	@python3 -B ci/unlock_scope.py run tools/ost/integrate.py check --policy "$(OST_POLICY)" --out "$(OST_INTEGRATION_OUT)"
	@python3 -B ci/scope.py
	@python3 -B ci/frames.py docs/evidence/v0.6/iPhone.json docs/evidence/v0.6/SE.json docs/evidence/v0.6/iPad.json

ost-integrate-mutate:
	@python3 -B ci/unlock_scope.py run tools/ost/integrate.py mutate

ost-revert-check:
	@python3 -B ci/unlock_scope.py run tools/ost/integrate.py revert
	@python3 -B ci/ost_approval.py rollback

ost-drive:
	@python3 -B ci/unlock_scope.py run tools/ost/integrate.py build

ost-listen:
	@$(OST_PY)/audition.py --standalone

ost-integration-package:
	@$(OST_PY)/package_integration.py

.PHONY: unlock-check unlock-lint unlock-mutate unlock-store unlock-builds run-store
unlock-lint:
	python3 -B ci/unlock_lint.py

unlock-store:
	bash ci/unlock-mac.sh tests

unlock-builds:
	bash ci/unlock-mac.sh builds

unlock-mutate:
	python3 -B ci/unlock_mutate.py

unlock-check:
	python3 -B ci/unlock_acceptance.py

run-store:
	bash Run_Seat_Swarm.sh -store

.PHONY: clarity-check
clarity-check:
	python3 -B ci/clarity_check.py

.PHONY: release-check
release-check:
	python3 -B ci/release_check.py

.PHONY: upgrade-check
upgrade-check:
	python3 -B ci/upgrade_check.py

.PHONY: ost-install-check
ost-install-check:
	@python3 -B ci/ost_install.py
