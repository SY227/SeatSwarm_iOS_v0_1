import Foundation
import SeatCore
import SeatFlow
import StageIO

private let root = URL(fileURLWithPath: "replays/golden", isDirectory: true)
private let golden = root.appendingPathComponent("campaign.json")

private struct Run: Codable, Equatable {
    let route: Route
    let events: [String]
    let stages: [StageRun]
    let happyTicks: Int
    let totalTicks: Int
    let transitions: Int
    let ending: String
}

private struct Tape: Codable, Equatable {
    let version: Int
    let routes: [Run]
}

private func screenName(_ screen: AppScreen) -> String {
    switch screen {
    case .opening: return "opening"
    case .menu: return "menu"
    case .map: return "map"
    case .settings: return "settings"
    case .stage(let id): return "stage \(id)"
    case .transition(let id): return "transition \(id)"
    case .ending(let kind): return "ending \(kind.rawValue)"
    }
}

/// The scripted controls drive the same state machine as the app. The two runs
/// differ only in their touch logs and which vignettes the player chooses to skip.
private struct Driver {
    let catalog: [StageDefinition]
    let route: Route
    var journey: Journey
    var events: [String] = []
    var transitions = 0

    init(_ stages: [StageDefinition], route: Route) {
        catalog = stages
        self.route = route
        journey = Journey(stages: stages)
    }

    mutating func send(
        _ event: FlowEvent, _ label: String, expecting screen: AppScreen, accepted: Bool = true
    ) throws {
        let current = screenName(journey.screen)
        guard journey.send(event) == accepted, journey.screen == screen else {
            throw CampaignError(
                "\(route.rawValue) at \(current) received \(label), expected \(screenName(screen)), reached \(screenName(journey.screen))"
            )
        }
        events.append("\(label) -> \(screenName(screen))")
    }

    mutating func vignette(endingAt next: AppScreen) throws {
        var skipped = journey
        var watched = journey
        guard skipped.send(.skip), watched.send(.elapsed),
            skipped.screen == next, watched.screen == next, skipped.completed == watched.completed,
            skipped.current == watched.current, skipped.preferences == watched.preferences,
            try skipped.encoded() == watched.encoded()
        else {
            throw CampaignError("Skip and elapsed disagree at \(screenName(journey.screen))")
        }
        let skip = (route == .idle) != (transitions % 2 == 1)
        try send(skip ? .skip : .elapsed, skip ? "skip" : "elapsed", expecting: next)
    }

    func roundTrip() throws -> Journey {
        let bytes = try journey.encoded()
        let restored = Journey.load(bytes, stages: catalog)
        guard try restored.encoded() == bytes, restored.screen == .opening,
            restored.completed == journey.completed,
            restored.current == journey.current, restored.hasSave == journey.hasSave,
            restored.preferences == journey.preferences,
            catalog.allSatisfy({ restored.unlocked($0.id) == journey.unlocked($0.id) })
        else {
            throw CampaignError("Save round trip changed progress at \(screenName(journey.screen))")
        }
        return restored
    }

    mutating func drive() throws -> Run {
        guard journey.screen == .opening, !journey.hasSave, let first = catalog.first, let last = catalog.last
        else {
            throw CampaignError("Expected a fresh journey")
        }
        try vignette(endingAt: .menu)
        try send(.resume, "reject fresh resume", expecting: .menu, accepted: false)
        try send(.settings, "settings", expecting: .settings)
        var preset = journey.preferences
        preset.sound.toggle()
        preset.music.toggle()
        preset.haptics.toggle()
        preset.reduced.toggle()
        try send(.change(preset), "toggle sound, music, haptics and reduced motion", expecting: .settings)
        guard journey.preferences == preset else { throw CampaignError("Settings change did not persist") }
        try send(.back, "back", expecting: .menu)
        try send(.journey, "journey", expecting: .map)
        try send(.play(last.id), "reject locked stage \(last.id)", expecting: .map, accepted: false)
        try send(.play(first.id), "play \(first.id)", expecting: .stage(first.id))
        try send(.back, "back", expecting: .map)
        try send(.back, "back", expecting: .menu)
        try send(.resume, "resume", expecting: .stage(first.id))

        var runs = [StageRun]()
        var happy = 0, total = 0
        let expected: EndingKind = route == .solver ? .lanternNight : .quietRideHome
        for (index, stage) in catalog.enumerated() {
            guard journey.screen == .stage(stage.id), journey.completed == index, journey.unlocked(stage.id),
                index + 1 == catalog.count || !journey.unlocked(catalog[index + 1].id)
            else {
                throw CampaignError("Progress mismatch before stage \(stage.id)")
            }
            let outcome = try runStage(stage, route: route, root: root)
            runs.append(outcome)
            happy += outcome.happyTicks
            total += outcome.ticks
            let completion = FlowEvent.complete(happyTicks: outcome.happyTicks)
            let label = "complete \(stage.id) with \(outcome.happyTicks) happy ticks"
            if index + 1 == catalog.count {
                try send(completion, label, expecting: .ending(expected))
            } else {
                let next = catalog[index + 1]
                if next.venue != stage.venue {
                    try send(completion, label, expecting: .transition(next.id))
                    transitions += 1
                    try vignette(endingAt: .stage(next.id))
                    // Resume from serialized progress at each venue boundary.
                    journey = try roundTrip()
                    events.append("reload after \(stage.id) -> opening")
                    try vignette(endingAt: .menu)
                    try send(.resume, "resume", expecting: .stage(next.id))
                } else {
                    try send(completion, label, expecting: .stage(next.id))
                }
            }
            guard journey.completed == index + 1, journey.preferences == preset else {
                throw CampaignError("Missing completion or lost settings for stage \(stage.id)")
            }
            _ = try roundTrip()
        }
        guard transitions + 1 == Set(catalog.map(\.venue)).count, journey.completed == catalog.count else {
            throw CampaignError("Incomplete itinerary")
        }
        try vignette(endingAt: .menu)
        return Run(
            route: route, events: events, stages: runs, happyTicks: happy, totalTicks: total,
            transitions: transitions, ending: expected.rawValue)
    }
}

private func check(_ actual: Tape) throws {
    let bytes = try Data(contentsOf: golden)
    guard Replay.validBytes(Array(bytes)) else { throw CampaignError("Invalid campaign fixture bytes") }
    let reference = try JSONDecoder().decode(Tape.self, from: bytes)
    guard actual == reference else {
        for (old, new) in zip(reference.routes, actual.routes) {
            for (a, b) in zip(old.stages, new.stages) where a != b {
                throw CampaignError("Campaign mismatch in \(new.route.rawValue) stage \(b.id)")
            }
            for (a, b) in zip(old.events, new.events) where a != b {
                throw CampaignError("Campaign event changed from \(a) to \(b)")
            }
        }
        throw CampaignError("Campaign structure, totals or ending changed")
    }
}

do {
    let args = Array(CommandLine.arguments.dropFirst())
    guard args == ["--record"] || args == ["--check"] else {
        throw CampaignError("Usage: SeatCampaign --check | --record")
    }
    let catalog = try StageCatalog.load()
    guard catalog.count == 48, Set(catalog.map(\.venue)) == Set(Venue.allCases) else {
        throw CampaignError("Expected all 48 stages and six venues")
    }
    var runs = [Run]()
    for route in Route.allCases {
        var script = Driver(catalog, route: route)
        runs.append(try script.drive())
    }
    let tape = Tape(version: 1, routes: runs)
    if args == ["--record"] {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(tape).write(to: golden, options: .atomic)
    }
    try check(tape)
    for run in runs {
        let percent = String(format: "%.2f", 100 * Double(run.happyTicks) / Double(run.totalTicks))
        print(
            "\(run.route.rawValue) • \(run.stages.count) stages • \(run.transitions) transitions • \(run.events.count) flow events • \(run.happyTicks)/\(run.totalTicks) happy ticks (\(percent)%) • \(run.ending)"
        )
    }
    print("Campaign golden matched both routes.")
} catch {
    FileHandle.standardError.write(Data("Campaign rejected. \(error)\n".utf8))
    exit(1)
}
