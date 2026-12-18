import Foundation
#if SWIFT_PACKAGE
    import SeatCore
#endif

/// Keep the v0.5 property-list schema readable. Optional fields carry the
/// route and the new awards. A new award only appends to this collection.
public struct StickerAlbum: Codable {
    struct Moment: Codable {
        let rider: Species
        let venue: Venue
        let stop: String
        let seat: Int
    }
    struct Sticker: Codable {
        let name: String
        let icon: Data
        var route: String?
    }
    public struct Award: Codable, Equatable {
        public let key, title, route, symbol: String
        public let venue: Venue
        public let stop: Int
        public let mastery: MasteryStamp?
    }

    var moments = [Moment]()
    var postcards = [Venue]()
    var stickers = [String: Sticker]()
    private var earned: [Award]?
    private var rushBests: [String: Int]?
    private var weeklyDates: Set<Int>?
    public init() {}
    public var awards: [Award] { earned ?? [] }
    /// Keep the original five sections and their order. These entries are a
    /// read-only projection, so updating a best never creates a second sticker.
    public enum JourneySticker: Equatable {
        case award(Award)
        case weekly(Int)
        case rush(Venue, Int)
    }

    public var journeyStickers: [JourneySticker] {
        var entries = awards.map(JourneySticker.award)
        for venue in Venue.allCases {
            let wave = bestWave(in: venue)
            if wave > 0 { entries.append(.rush(venue, wave)) }
        }
        entries += completedDates.sorted(by: >).map(JourneySticker.weekly)
        return entries
    }

    public var postcardVenues: [Venue] { postcards }
    public var firstRider: Species? { moments.first?.rider }
    public func stickerData(_ key: String) -> Data? { stickers[key]?.icon }

    public var wishes: Set<String> { Set(stickers.keys) }
    public var happyRiders: Set<Species> { Set(moments.map(\.rider)) }

    public func bestWave(in venue: Venue) -> Int {
        rushBests?[venue.rawValue] ?? 0
    }

    public mutating func recordRush(_ wave: Int, in venue: Venue) -> Bool {
        guard wave > bestWave(in: venue) else { return false }
        if rushBests == nil { rushBests = [:] }
        rushBests?[venue.rawValue] = wave
        return true
    }

    /// Daily stage IDs wrap every 3,000 dates. Retain the absolute UTC day.
    public var completedDates: Set<Int> { weeklyDates ?? [] }

    public mutating func acceptWeekly(_ puzzle: ValidatedStage, in room: State) -> Bool {
        guard puzzle.theme != nil, room.stage.fingerprint == puzzle.stage.fingerprint,
            room.happy, room.tick >= room.stage.lastWaveTick
        else { return false }
        if weeklyDates == nil { weeklyDates = [] }
        return weeklyDates?.insert(puzzle.date).inserted == true
    }

    /// The caller awards stamps from the completed ride, including the
    /// history's undo count and earned ripple. Replays reuse the same key.
    public mutating func acceptMastery(_ stamp: MasteryStamp, in room: State) -> Bool {
        let stage = room.stage
        guard stage.id > 0, room.tick >= stage.lastWaveTick else { return false }
        let symbol: String
        switch stamp {
        case .par:
            guard room.happy, room.metrics.undos == 0, room.metrics.committed <= stage.lanterns.moves else {
                return false
            }
            symbol = "target"
        case .ripple:
            symbol = "water.waves"
        case .remix:
            guard room.happy, stage.remix != nil else { return false }
            symbol = "shuffle"
        }
        let key = "mastery-\(stamp.rawValue)-\(stage.fingerprint)"
        return accept(
            key: key, title: stamp.rawValue.capitalized + " stamp", route: stage.title, symbol: symbol,
            stage: stage, mastery: stamp)
    }

    /// Ask the app for artwork only on the first qualifying arrangement.
    /// Tests use this same state transition without importing a renderer.
    public mutating func collect(
        _ room: State, picture: (Preference, Venue) -> (String, Data)?
    ) -> Bool {
        let venue = room.stage.venue
        var changed = false
        if !postcards.contains(venue) {
            postcards.append(venue)
            changed = true
        }
        for rider in room.stage.cast {
            guard let seat = room.seating.seat(of: rider) else { continue }
            if room.concern(rider) == nil && !moments.contains(where: { $0.rider == rider }) {
                moments.append(Moment(rider: rider, venue: venue, stop: room.stage.title, seat: seat.raw + 1))
                changed = true
            }
            for rule in room.rules(rider) where room.satisfied(rule.preference, for: rider) {
                let key = String(String(describing: rule.preference).prefix { $0 != "(" })
                guard stickers[key] == nil else { continue }
                guard let (name, image) = picture(rule.preference, venue) else { continue }
                stickers[key] = Sticker(
                    name: name, icon: image,
                    route: "\(room.stage.title) · Seat \(seat.raw + 1)")
                changed = true
            }
        }
        return changed
    }

    private mutating func accept(
        key: String, title: String, route: String, symbol: String, stage: StageDefinition,
        mastery: MasteryStamp? = nil
    ) -> Bool {
        guard !awards.contains(where: { $0.key == key }) else { return false }
        if earned == nil { earned = [] }
        earned?.append(
            Award(
                key: key, title: title, route: route, symbol: symbol, venue: stage.venue,
                stop: stage.id, mastery: mastery))
        return true
    }

    public func collectedStops(_ venue: Venue) -> Set<Int> {
        Set(awards.filter { $0.venue == venue && $0.key.hasPrefix("gold-") }.map(\.stop))
    }

    public mutating func acceptGold(_ stage: StageDefinition) -> Bool {
        guard (1...48).contains(stage.id) else { return false }
        return accept(
            key: "gold-\(stage.id)", title: "Golden lantern",
            route: "Earn gold on \(stage.title)", symbol: "star.fill", stage: stage)
    }

    public mutating func acceptChain(_ count: Int, in room: State) -> Bool {
        guard count >= 3, room.metrics.committed > 0 else { return false }
        return accept(
            key: "chain-\(room.stage.fingerprint)-\(room.tick)-\(room.metrics.committed)",
            title: "Chain of \(count)", route: "Settle \(count) together on \(room.stage.title)",
            symbol: "sparkles", stage: room.stage)
    }

    public mutating func acceptFamily(_ family: DailyFamily, in room: State) -> Bool {
        guard room.stage.id >= 1000, room.happy, room.tick >= room.stage.lastWaveTick else { return false }
        return accept(
            key: "date-\(family.rawValue)", title: family.name,
            route: "Complete a \(family.name) Daily Seat", symbol: "calendar.badge.checkmark",
            stage: room.stage)
    }
}
