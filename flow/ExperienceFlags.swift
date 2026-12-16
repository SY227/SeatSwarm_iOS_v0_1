public struct ExperienceFlags {
    public let dailySeat, album, chains, surprises, story, juice, completion, lessons: Bool

    public init(arguments: [String]) {
        dailySeat = !arguments.contains("-noDailySeat")
        album = !arguments.contains("-noAlbum")
        chains = !arguments.contains("-noChains")
        surprises = !arguments.contains("-noSurprises")
        story = !arguments.contains("-noStory")
        juice = !arguments.contains("-noJuice")
        completion = !arguments.contains("-noCompletion")
        lessons = !arguments.contains("-noLessons")
    }
}

/// Restart and replacement of a stored ride require a fresh explicit decision.
public struct DiscardConfirmation {
    public private(set) var pending = false
    public init() {}
    public mutating func ask() { pending = true }
    public mutating func keep() { pending = false }
    public mutating func confirm() -> Bool {
        guard pending else { return false }
        pending = false
        return true
    }
}
