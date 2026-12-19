import SpriteKit

/// A room owns its texture references through the last frame. NSCache can
/// evict menu art without changing the set of assets available during play.
final class Prewarm {
    private var fingerprint: UInt64?
    private var generation = 0
    private var resident = [SKTexture]()
    // Scene presentation begins on attachment, not on a same-scene restart.
    private var texturesReady = false
    private var needsDisplay = false
    private var presentation: ClarityTiming.Span?
    var ready: Bool { texturesReady && !needsDisplay }

    func attachScene() {
        needsDisplay = true
    }

    func detachScene() {
        presentation?.end()
        presentation = nil
        needsDisplay = false
    }

    // SpriteKit draws after didFinishUpdate. Keep that first presentation
    // in stage entry so a cold view cannot consume time on the Rush clock.
    func finishSceneUpdate() {
        guard needsDisplay, texturesReady, presentation == nil else { return }
        presentation = ClarityTiming.begin("Entry first presentation")
    }

    func enterFrame() {
        guard let presentation else { return }
        presentation.end()
        self.presentation = nil
        needsDisplay = false
    }

    // Both upright and crouched poses use transforms of the same two faces.
    // The puppets, drag ghost, visit and recycled seats share these objects.
    private static let faces = Art.names.map { name in
        (Art.load(name + "0", "Assets/Cast"), Art.load(name + "1", "Assets/Cast"))
    }
    static func castTexture(_ rider: Species, smiling: Bool) -> SKTexture {
        let pair = faces[rider.rawValue]
        return smiling ? pair.0 : pair.1
    }

    static let ticket = Art.load("Ticket", "Assets/Props")
    static let lantern = Art.load("Lantern", "Assets/Props")

    // Keep the postcard's three charms resident across venue changes.
    private static let collar = KeepsakeArt.paint(.collarLantern)
    private static let ribbon = KeepsakeArt.paint(.sharedRibbon)
    private static let boat = KeepsakeArt.paint(.paperBoat)

    static func keepsake(_ item: Keepsake) -> SKTexture {
        switch item {
        case .collarLantern: return collar
        case .sharedRibbon: return ribbon
        case .paperBoat: return boat
        }
    }

    func prepare(_ room: State) {
        guard fingerprint != room.stage.fingerprint else { return }
        Art.playing = false
        let span = ClarityTiming.begin("Texture prewarm")
        defer { span.end() }
        fingerprint = room.stage.fingerprint
        generation += 1
        let request = generation
        var known = Set(texturesReady ? resident.map { ObjectIdentifier($0) } : [])
        texturesReady = false
        let glyphs = StageGlyphs.required(for: room)
        resident = stage(room.stage, cast: room.stage.cast, glyphs: glyphs)
        let pending = resident.filter { known.insert(ObjectIdentifier($0)).inserted }
        guard !pending.isEmpty else {
            texturesReady = true
            return
        }
        SKTexture.preload(pending) { [weak self] in
            DispatchQueue.main.async {
                // A rapid restart or route change supersedes old uploads.
                guard let self, self.generation == request else { return }
                self.texturesReady = true
            }
        }
    }

    private func stage(_ stage: StageDefinition, cast: [Species], glyphs: Set<RuleGlyph>) -> [SKTexture] {
        var pages = Cutaway.atlas(for: stage).pages
        for rider in cast {
            _ = RuleArt.portrait(rider)
            pages.append(Self.castTexture(rider, smiling: true))
            pages.append(Self.castTexture(rider, smiling: false))
        }
        pages += RiderSigns.prewarm(glyphs)
        pages += NeighbourRing.pages
        pages += ViewHighlights.pages
        pages += RiderFeel.pages
        pages += Keepsake.allCases.map(Self.keepsake)
        pages.append(KeepsakeArt.rail)
        pages += [Art.light, Art.star, Art.note, Art.heart, Art.feather]
        if stage.venue == .concert || stage.venue == .theater { pages.append(Self.lantern) }
        if StoryVisit(stage, enabled: BuildOptions.surprises) != nil { pages.append(Self.ticket) }
        // Include transitional cues as well as the initial landscape. A horn
        // or tunnel may first appear a long time after the entry banner.
        pages += [
            ScenicArt.shaft, ScenicArt.sightline, ScenicArt.foldedDoor, ScenicArt.shelter, ScenicArt.bird,
            ScenicArt.orchard, ScenicArt.roadside, ScenicArt.sail, ScenicArt.beacon, ScenicArt.cottages,
            ScenicArt.pillar, ScenicArt.viaduct, ScenicArt.tunnel,
        ]
        for cue in WorldCue.allCases {
            pages.append(ScenicArt.binding(cue, for: .nature))
        }
        return pages
    }
}
