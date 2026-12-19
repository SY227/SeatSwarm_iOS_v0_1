import SpriteKit
import UIKit

/// The scenes are built from separate props, character cutouts and a painted plate.
/// The playfield and the deterministic stepper never run in these scenes.
final class Postcard: SKScene {
    var onEvent: ((FlowEvent) -> Void)?
    var playCue: ((String) -> Void)?
    var lanternsByVenue = [Int]()
    #if targetEnvironment(simulator)
        var tourBook: StoryBook?

        func tourPin(_ item: Keepsake) -> SKNode? {
            stage.children.filter { $0.name == "arcSeal" }.flatMap { $0.children }.first {
                $0.name == "keepsake." + item.rawValue
            }
        }
    #endif
    private let page: AppScreen
    private let stop: Venue?
    private let reduced: Bool
    private let still: Bool
    private var age: CGFloat = 0
    private var previous: TimeInterval?
    private var duration: CGFloat = 0
    static let crossingSeconds = 1.4
    private var sent = false
    private let stage = SKNode()
    private let mat = SKSpriteNode(color: Art.shadow, size: Art.size)
    private var moves: [(CGFloat) -> Void] = []
    private var cues: [(CGFloat, String)] = []

    init(size: CGSize, page: AppScreen, next: Venue?, reduced: Bool, still: Bool) {
        self.page = page
        self.stop = next
        self.reduced = reduced
        self.still = still
        super.init(size: size)
        scaleMode = .resizeFill
        backgroundColor = Art.shadow
    }
    required init?(coder aDecoder: NSCoder) { nil }

    override func didMove(to view: SKView) {
        guard stage.parent == nil else { return }
        mat.zPosition = -24
        mat.colorBlendFactor = 0.72
        addChild(mat)
        addChild(stage)
        layout()
        switch page {
        case .opening:
            perform(.bus)
            flecks(28)
        case .menu, .settings:
            plate("Menu")
            flecks(36)
        case .map:
            plate("Map")
            lanternRoute()
        case .transition:
            perform(stop ?? .concert)
            if let stop, BuildOptions.story {
                #if targetEnvironment(simulator)
                    crossing(to: stop, book: tourBook ?? StoryLedger.book)
                #else
                    crossing(to: stop, book: StoryLedger.book)
                #endif
            }
            flecks(24)
        case .ending(let ending):
            duration = 18
            plate(ending == .lanternNight ? "Night" : "Quiet")
            if BuildOptions.story { homecoming(ending, book: StoryLedger.book) }
            if ending == .lanternNight {
                lanterns(13)
                flecks(42)
                cues = [(0.4, "happy")]
            } else {
                flecks(14); cues = [(0.6, "breeze")]
            }
        case .stage: break
        }
        if duration > 0 {
            let shade = SKSpriteNode(
                color: UIColor(red: 0.09, green: 0.045, blue: 0.085, alpha: 1),
                size: CGSize(width: 4000, height: 3000))
            shade.position = Art.center
            shade.zPosition = 80
            stage.addChild(shade)
            let length = duration
            moves.append { t in
                shade.alpha = max(0, 1 - t / 0.48, 1 - (length - t) / 0.42)
            }
        }
        if still { age = page == .opening ? 2.9 : min(duration * 0.68, 3.55) }
        render()
    }
    override func didChangeSize(_ oldSize: CGSize) { layout() }
    // The map markers and painting share a camera. Preserve the whole family
    // on taller displays and extend the paper with a dimmed full-bleed backdrop.
    static func artFrame(_ viewport: CGSize) -> CGRect {
        let w = viewport.width
        let h = w * Art.size.height / Art.size.width
        return CGRect(x: 0, y: (viewport.height - h) / 2, width: w, height: h)
    }
    private func layout() {
        let fill = max(size.width / Art.size.width, size.height / Art.size.height)
        mat.position = CGPoint(x: size.width / 2, y: size.height / 2)
        mat.setScale(fill)
        let scale = Self.artFrame(size).width / Art.size.width
        mat.isHidden = fill <= scale
        stage.setScale(scale)
        stage.position = CGPoint(
            x: (size.width - Art.size.width * scale) / 2,
            y: (size.height - Art.size.height * scale) / 2)
    }

    private func plate(_ name: String, _ folder: String = "Assets/Story") {
        let art = Art.load(name, folder, "jpg")
        mat.texture = art
        let node = SKSpriteNode(texture: art, color: .white, size: Art.size)
        node.position = Art.center
        node.zPosition = -8
        stage.addChild(node)
    }
    private func piece(
        _ name: String, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ depth: CGFloat, cast: Bool = false
    ) -> SKSpriteNode {
        let art = Art.load(cast ? name + "0" : name, cast ? "Assets/Cast" : "Assets/Props")
        let sprite = SKSpriteNode(texture: art)
        sprite.size = CGSize(width: width, height: width * art.size().height / art.size().width)
        sprite.anchorPoint = CGPoint(x: 0.5, y: 0.08)
        sprite.position = CGPoint(x: x, y: y)
        sprite.zPosition = depth
        stage.addChild(sprite)
        let foot = stage.sprite(
            Art.light, UIColor(red: 0.20, green: 0.06, blue: 0.03, alpha: 1), width * 1.04, width * 0.16,
            depth - 0.1)
        foot.alpha = 0.60
        foot.position = sprite.position
        moves.append { _ in
            foot.position.x = sprite.position.x; foot.alpha = sprite.alpha * 0.64
        }
        return sprite
    }
    private static func ease(_ t: CGFloat, _ start: CGFloat, _ length: CGFloat) -> CGFloat {
        let a = max(0, min(1, (t - start) / length))
        return a * a * (3 - 2 * a)
    }
    private struct Vignette: Decodable {
        enum Beat: String, Decodable {
            case blockedView, oneOfEach, sharedBlanket, peekaboo, wrongWay, earmuffs
        }
        let venue: Venue
        let beat: Beat
        let milliseconds: Int
        let voice: String
        let answer: String
    }

    private static let vignettes: [Vignette] = {
        guard
            let url = Bundle.main.url(
                forResource: "vignettes", withExtension: "json", subdirectory: "content"),
            let data = try? Data(contentsOf: url),
            let list = try? JSONDecoder().decode([Vignette].self, from: data)
        else { return [] }
        return list
    }()

    // The opening and each first-play crossing are the only triggers. The map
    // opens rooms directly, so retrying a favourite stop never repeats its gag.
    private func perform(_ venue: Venue) {
        guard let story = Self.vignettes.first(where: { $0.venue == venue }) else {
            plate("Dawn")
            duration = 2
            return
        }
        duration = CGFloat(min(4000, max(2000, story.milliseconds))) / 1000
        cues = [(0.75, story.voice), (2.12, story.answer)]
        switch story.beat {
        case .blockedView: blockedView()
        case .oneOfEach: oneOfEach()
        case .sharedBlanket: sharedBlanket()
        case .peekaboo: peekaboo()
        case .wrongWay: wrongWay()
        case .earmuffs: earmuffs()
        }
    }

    private func blockedView() {
        plate("Dawn")
        let coach = piece("Bus", 785, 173, 999, 1)
        let chick = piece("duckling", 956, 96, 205, 3, cast: true)
        let dog = piece("dog", 1210, 72, 330, 4, cast: true)
        let lamp = piece("Lantern", 1403, 78, 147, 6)
        let glow = stage.sprite(Art.light, Art.gold, 404, 410, 5)
        glow.blendMode = .add
        glow.alpha = 0.49
        glow.position = lamp.position.adding(0, 97)
        guard !reduced else { return }
        moves.append { t in
            let approach = Self.ease(t, 0.2, 1.14)
            let shuffle = Self.ease(t, 1.8, 0.77)
            let peek = Self.ease(t, 1.33, 0.37) - Self.ease(t, 2.3, 0.39)
            coach.position.x = 589 + 196 * Self.ease(t, 0, 1.2)
            dog.position.x = 375 + 588 * approach + 255 * shuffle
            dog.position.y = 67 + abs(sin(t * 8)) * (t < 2.57 ? 17 : 3)
            dog.zRotation = -0.12 * Self.ease(t, 2.54, 0.37)
            chick.position.x = 956 - 165 * peek
            chick.zRotation = 0.33 * peek
            lamp.zRotation = 0.07 * sin(t * 4)
        }
    }

    private func oneOfEach() {
        plate("Stop0")
        let bird = piece("parrot", 755, 93, 325, 3, cast: true)
        let owl = piece("owl", 1119, 93, 320, 4, cast: true)
        let wincing = Art.load("owl1", "Assets/Cast")
        guard !reduced else { owl.texture = wincing; return }
        let relaxed = owl.texture
        for i in 0..<5 {
            let note = stage.sprite(Art.note, i.isMultiple(of: 2) ? Art.gold : Art.cream, 60, 70, 6)
            let delay = 0.48 + CGFloat(i) * 0.24
            moves.append { t in
                let call = Self.ease(t, delay, 1.38)
                note.position.x = 773 + 465 * call
                note.position.y = 308 + 213 * sin(call * .pi)
                note.alpha = sin(call * .pi)
                note.zRotation = call - 0.45
            }
        }
        moves.append { t in
            let wince = Self.ease(t, 1.15, 0.33)
            let talk = Self.ease(t, 0.4, 0.23) - Self.ease(t, 1.94, 0.3)
            bird.position.y = 93 + 21 * abs(sin(t * 8)) * talk
            bird.zRotation = -0.14 * talk
            owl.texture = wince > 0.5 ? wincing : relaxed
            owl.zRotation = -0.11 * wince
        }
    }

    private func sharedBlanket() {
        plate("Stop1")
        _ = piece("cat", 1095, 92, 300, 3, cast: true)
        let bunny = piece("bunny", 784, 88, 326, 3, cast: true)
        let rug = piece("Blanket", 1108, 140, 246, 5)
        _ = piece("Ticket", 638, 65, 175, 4)
        guard !reduced else { return }
        moves.append { t in
            let toss = Self.ease(t, 0.82, 1.15)
            rug.position.x = 814 + 294 * toss
            rug.position.y = 140 + 176 * sin(toss * .pi)
            rug.zRotation = 0.4 * sin(toss * 2 * .pi)
            bunny.zRotation = -0.22 * (Self.ease(t, 0.63, 0.49) - Self.ease(t, 1.57, 0.4))
        }
    }

    private func peekaboo() {
        plate("Stop2")
        let parent = piece("cat", 1056, 92, 300, 3, cast: true)
        let chick = piece("bunny", 747, 89, 312, 4, cast: true)
        let heart = stage.sprite(Art.heart, Art.coral, 78, 76, 5)
        heart.position = CGPoint(x: 809, y: 357)
        guard !reduced else { return }
        moves.append { t in
            let found = Self.ease(t, 1.6, 0.46)
            parent.alpha = found
            parent.position.y = 88 + sin(found * .pi) * 67
            chick.zRotation = sin(t * 5) * 0.17 * (1 - found)
            chick.position.x = 627 + 175 * Self.ease(t, 2.12, 0.74)
            heart.alpha = Self.ease(t, 2.16, 0.38)
            heart.position.y = 297 + 75 * Self.ease(t, 2.16, 0.82)
        }
    }

    private func wrongWay() {
        plate("Stop3")
        _ = piece("skunk", 810, 68, 333, 3, cast: true)
        _ = piece("Lantern", 998, 68, 155, 6)
        let path = CGMutablePath()
        path.move(to: CGPoint(x: -91, y: 23))
        path.addQuadCurve(to: .zero, control: CGPoint(x: -38, y: 47))
        path.addQuadCurve(to: CGPoint(x: 64, y: 44), control: CGPoint(x: 15, y: 51))
        let gull = SKShapeNode(path: path)
        gull.lineCap = .round
        gull.strokeColor = Art.ivory
        gull.lineWidth = 17
        gull.position = CGPoint(x: 502, y: 554)
        gull.zPosition = 5
        stage.addChild(gull)
        guard !reduced else { return }
        for i in 0..<3 {
            let wisp = stage.sprite(Art.light, Art.lilac, 94, 127, 4)
            let start = 0.44 + CGFloat(i) * 0.23
            moves.append { t in
                let rise = Self.ease(t, start, 1.67)
                wisp.alpha = sin(rise * .pi) * 0.8
                wisp.position = CGPoint(x: 682 + 35 * sin(rise * 10), y: 262 + rise * 324)
            }
        }
        moves.append { t in
            let turn = Self.ease(t, 1.46, 0.39)
            gull.position.x = 144 + 500 * Self.ease(t, 0.15, 1.43) - 750 * Self.ease(t, 1.8, 1.57)
            gull.position.y = 479 + 11 * sin(t * 8) + 130 * turn
            gull.xScale = 1 - 2 * turn
        }
    }

    private func earmuffs() {
        plate("concert", "Assets/Venues")
        lanterns(9)
        let bird = piece("parrot", 679, 95, 325, 4, cast: true)
        let owl = piece("owl", 1137, 97, 333, 3, cast: true)
        let awake = owl.texture
        let wince = Art.load("owl1", "Assets/Cast")
        let muffs = SKNode()
        muffs.position = CGPoint(x: 1137, y: 253)
        muffs.zPosition = 7
        stage.addChild(muffs)
        let band = CGMutablePath()
        band.move(to: CGPoint(x: -129, y: 0))
        band.addCurve(
            to: CGPoint(x: 129, y: 0), control1: CGPoint(x: -176, y: 223), control2: CGPoint(x: 176, y: 223))
        let arc = SKShapeNode(path: band)
        arc.lineWidth = 18
        arc.strokeColor = Art.gold
        muffs.addChild(arc)
        for sign: CGFloat in [-1, 1] {
            let pad = SKShapeNode(ellipseOf: CGSize(width: 65, height: 113))
            pad.fillColor = Art.coral
            pad.strokeColor = Art.cream
            pad.lineWidth = 7
            pad.position.x = sign * 129
            muffs.addChild(pad)
        }
        for i in 0..<4 {
            let glow = stage.sprite(Art.light, i.isMultiple(of: 2) ? Art.rose : Art.gold, 295, 345, 1)
            glow.blendMode = .add
            glow.position = CGPoint(x: 329 + CGFloat(i) * 393, y: 697)
            glow.alpha = 0.21
            if !reduced {
                moves.append { t in glow.alpha = 0.22 + sin(t * 2 + CGFloat(i)) * 0.15 }
            }
        }
        guard !reduced else { return }
        moves.append { t in
            let handoff = Self.ease(t, 0.7, 1.4)
            bird.zRotation = -0.16 * sin(handoff * .pi)
            muffs.position.x = 792 + 345 * handoff
            muffs.position.y = 253 + 242 * sin(handoff * .pi)
            muffs.setScale(0.48 + 0.52 * handoff)
            owl.texture = handoff < 0.98 ? wince : awake
        }
    }
    private func crossing(to next: Venue, book: StoryBook) {
        guard let index = Venue.allCases.firstIndex(of: next), index > 0 else { return }
        let previous = Venue.allCases[index - 1]
        let dog = piece("dog", 395, 107, 227, 12, cast: true)
        let collar = SKShapeNode(rectOf: CGSize(width: 129, height: 13), cornerRadius: 6)
        collar.fillColor = Art.coral
        collar.strokeColor = Art.gold
        collar.position = CGPoint(x: dog.position.x, y: 174)
        collar.zPosition = 14
        stage.addChild(collar)
        let charms = Venue.allCases.prefix(index).filter { book.stamps.contains(ArcBeat($0, .regular)) }
        for i in charms.indices {
            let lamp = piece("Lantern", 349 + CGFloat(i) * 22, 151, 22, 15)
            if i == charms.count - 1 && !reduced {
                moves.append { t in lamp.setScale(Self.ease(t, 0.60, 0.50)) }
            }
        }
        let gifts = book.keepsakes(in: previous)
        for (i, stamp) in book.goals(in: previous).enumerated() {
            let x = CGFloat(752 + i * 160)
            let earned = book.stamps.contains(stamp)
            let medal = SKShapeNode(circleOfRadius: 63)
            if earned { medal.name = "arcSeal" }
            medal.position = CGPoint(x: x, y: 664)
            medal.fillColor = Art.shadow
            medal.strokeColor = earned ? Art.gold : Art.cream
            medal.lineWidth = earned ? 8 : 3
            medal.zPosition = 38
            stage.addChild(medal)
            let symbol = SKSpriteNode(
                texture: Art.load(Art.names[stamp.riders[0].rawValue] + "0", "Assets/Cast"))
            symbol.size = CGSize(width: 100, height: 100)
            symbol.alpha = earned ? 1 : 0.32
            symbol.zPosition = 1
            medal.addChild(symbol)
            if let item = gifts.first(where: { $0.arc == stamp.arc }) {
                // The rider remains visible above the gift, including with Reduce Motion.
                symbol.position.y = 20
                symbol.setScale(0.78)
                let pin = souvenir(item, width: 85, on: medal)
                pin.position = CGPoint(x: 0, y: -38)
                pin.accessibilityLabel = item.postcard(in: previous)
                guard !reduced else { continue }
                let start = 0.45 + 0.12 * CGFloat(i)
                moves.append { t in
                    let arrival = Self.ease(t, start, 0.54)
                    medal.setScale(1 + 0.09 * sin(.pi * arrival))
                    pin.setScale(0.56 + 0.44 * arrival)
                    pin.alpha = arrival
                    pin.position.y = -38 - 16 * (1 - arrival)
                }
            }
        }
    }

    private func souvenir(_ item: Keepsake, width: CGFloat, on parent: SKNode) -> SKSpriteNode {
        let pin = SKSpriteNode(texture: Prewarm.keepsake(item))
        pin.size = CGSize(width: width, height: width)
        pin.zPosition = 3
        pin.name = "keepsake." + item.rawValue
        pin.isAccessibilityElement = true
        pin.accessibilityTraits = .image
        pin.accessibilityLabel = item.name
        parent.addChild(pin)
        return pin
    }

    /// Both paintings have their own scarf knots, collar and place beside Duckling.
    /// Pin the actual carried objects to those details, below the characters’ faces.
    private func homecoming(_ ending: EndingKind, book: StoryBook) {
        let final = book.keepsakes(in: .concert)
        for (index, item) in book.keepsakes.enumerated() {
            let spot: (x: CGFloat, y: CGFloat, width: CGFloat, angle: CGFloat)
            switch (ending, item) {
            case (.lanternNight, .collarLantern): spot = (936, 262, 78, 0.08)
            case (.lanternNight, .sharedRibbon): spot = (744, 264, 88, 0.12)
            case (.lanternNight, .paperBoat): spot = (1228, 127, 125, 0.04)
            case (.quietRideHome, .collarLantern): spot = (925, 218, 78, -0.16)
            case (.quietRideHome, .sharedRibbon): spot = (663, 196, 88, -0.19)
            case (.quietRideHome, .paperBoat): spot = (1130, 89, 125, 0.11)
            }
            let pin = souvenir(item, width: spot.width, on: stage)
            pin.position = CGPoint(x: spot.x, y: spot.y)
            pin.zRotation = spot.angle
            guard final.contains(item) else { continue }
            pin.accessibilityLabel = item.postcard(in: .concert)
            let glint = pin.sprite(Art.star, Art.cream, 29, 33, 1)
            glint.position = CGPoint(x: spot.width * 0.28, y: spot.width * 0.20)
            guard !reduced else { continue }
            let start = 0.8 + 0.64 * CGFloat(index)
            moves.append { t in
                let light = Self.ease(t, start, 0.75)
                glint.setScale(0.32 + 0.68 * sin(.pi * light))
                glint.alpha = 0.22 + 0.78 * sin(.pi * light)
                glint.zRotation = light * .pi
            }
        }
    }

    private func lanternRoute() {
        guard BuildOptions.story else { return }
        let anchors: [(CGFloat, CGFloat)] = [
            (0.142, 0.524), (0.366, 0.477), (0.514, 0.296), (0.602, 0.51), (0.779, 0.60), (0.857, 0.171),
        ]
        let points = anchors.map { CGPoint(x: Art.size.width * $0.0, y: Art.size.height * (1 - $0.1)) }
        let string = CGMutablePath()
        for (i, mark) in points.enumerated() {
            let count = lanternsByVenue.indices.contains(i) ? lanternsByVenue[i] : 0
            let next = i + 1 < points.count ? points[i + 1] : mark.adding(188, 0)
            string.move(to: mark)
            for n in 1...24 {
                let t = CGFloat(n) / 24
                let point = mark.mixed(next, t).adding(0, -47 * sin(t * .pi))
                string.addLine(to: point)
                if n <= count && n.isMultiple(of: 3) && (n < 21 || i == points.count - 1) {
                    _ = piece("Lantern", point.x, point.y - 35, 24, 2)
                }
            }
        }
        let route = SKShapeNode(path: string)
        route.strokeColor = Art.gold
        route.lineWidth = 4
        route.zPosition = 0
        stage.addChild(route)
    }

    #if targetEnvironment(simulator)
        /// Use a detached postcard. No live scene or saved collection changes.
        func qaStorySeals(_ book: StoryBook) -> Int {
            crossing(to: .theater, book: book)
            render()
            return stage.children.filter { $0.name == "arcSeal" }.count
        }
    #endif

    private func lanterns(_ count: Int) {
        for index in 0..<count {
            let width = CGFloat(33 + (index * 29) % 65)
            let lantern = SKSpriteNode(texture: Art.load("Lantern", "Assets/Props"))
            lantern.size = CGSize(width: width, height: width * 1.5)
            lantern.zPosition = CGFloat(index) * 0.02 + 1
            stage.addChild(lantern)
            let x = CGFloat(75 + index * 431 % 1685)
            let y = CGFloat(530 + index * 193 % 278)
            lantern.position = CGPoint(x: x, y: y)
            if !reduced {
                moves.append { t in
                    lantern.position = CGPoint(
                        x: x + 35 * sin(t * 0.64 + y), y: y - 16 + t * (24 + width * 0.22))
                    lantern.zRotation = 0.09 * sin(t * 1.4 + x)
                }
            }
        }
    }
    private func flecks(_ count: Int) {
        guard !reduced else { return }
        for i in 0..<count {
            let r = CGFloat(5 + i * 11 % 17)
            let speck = stage.sprite(i.isMultiple(of: 4) ? Art.star : Art.light, Art.gold, r, r, 22)
            speck.blendMode = .add
            let x = CGFloat(i * 467 % 1849), y = CGFloat(i * 173 % 851)
            moves.append { t in
                speck.position = CGPoint(
                    x: x + 18 * sin(y + t), y: (y + t * 17).truncatingRemainder(dividingBy: 851))
                speck.alpha = 0.42 + 0.34 * sin(x + t * 2.7)
            }
        }
    }
    private func render() { for move in moves { move(age) } }
    override func update(_ currentTime: TimeInterval) {
        guard !still, !sent else { return }
        let dt = max(0, currentTime - (previous ?? currentTime))
        previous = currentTime
        if case .transition = page {
            // Keep the original keyframes and cue offsets in editorial time.
            // A full crossing plus the next 1.12 s banner stays under 3 s.
            age += CGFloat(dt / Self.crossingSeconds) * duration
        } else {
            age += CGFloat(min(0.1, dt))
        }
        render()
        while let cue = cues.first, age >= cue.0 { playCue?(cue.1); cues.removeFirst() }
        if duration > 0 && age >= duration { advance(.elapsed) }
    }
    private func advance(_ event: FlowEvent) {
        guard !still, !sent, duration > 0 else { return }
        sent = true
        onEvent?(event)
    }
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { advance(.skip) }
}
