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
    }

    var moments = [Moment]()
    var postcards = [Venue]()
    var stickers = [String: Sticker]()
    private var earned: [Award]?
    public init() {}
    public var awards: [Award] { earned ?? [] }
    public var postcardVenues: [Venue] { postcards }
    public var firstRider: Species? { moments.first?.rider }
    public func stickerData(_ key: String) -> Data? { stickers[key]?.icon }

    private mutating func accept(
        key: String, title: String, route: String, symbol: String, stage: StageDefinition
    ) -> Bool {
        guard !awards.contains(where: { $0.key == key }) else { return false }
        if earned == nil { earned = [] }
        earned?.append(
            Award(
                key: key, title: title, route: route, symbol: symbol, venue: stage.venue,
                stop: stage.id))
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
