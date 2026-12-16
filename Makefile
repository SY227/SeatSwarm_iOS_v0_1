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
	$(MAKE) swarm STAGES= SESSIONS=100 TICKS=7200 GUARD=on REPORT=swarm/reports/smoke.md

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
