import SpriteKit
import UIKit

/// The scenes are built from separate props, character cutouts and a painted plate.
/// The playfield and the deterministic stepper never run in these scenes.
final class Postcard: SKScene {
    var onEvent: ((FlowEvent) -> Void)?
    var playCue: ((String) -> Void)?
    private let page: AppScreen
    private let stop: Venue?
    private let reduced: Bool
    private let still: Bool
    private var age: CGFloat = 0
    private var previous: TimeInterval?
    private var duration: CGFloat = 0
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
            duration = 24
            plate("Dawn")
            sunrise()
            flecks(28)
        case .menu, .settings:
            plate("Menu")
            flecks(36)
        case .map:
            plate("Map")
        case .transition:
            duration = 7
            crossing()
            flecks(24)
        case .ending(let ending):
            duration = 18
            plate(ending == .lanternNight ? "Night" : "Quiet")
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
        if still { age = page == .opening ? 18.8 : 3.55 }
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
    private func sunrise() {
        let bus = piece("Bus", -670, 173, 1070, 1)
        let parent = piece("parentDuck", 425, 122, 260, 3, cast: true)
        let chick = piece("duckling", 585, 86, 186, 4, cast: true)
        let rug = piece("Blanket", 740, 74, 222, 5)
        let pup = piece("dog", 405, 84, 308, 6, cast: true)
        let lamp = piece("Lantern", 1103, 79, 142, 7)
        let glow = stage.sprite(Art.light, Art.gold, 398, 409, 6.8)
        glow.position = CGPoint(x: 1103, y: 203)
        glow.blendMode = .add
        cues = [
            (2.8, "dog"), (5.6, "happy"), (9.5, "lift"), (14.4, "breeze"), (19.8, "door"), (22.5, "duckling"),
        ]
        let quiet = reduced
        moves.append { t in
            let sniff = Self.ease(t, 1.0, 3.8)
            let tug = Self.ease(t, 8.2, 5.8)
            let coach = Self.ease(t, 13.8, 5.9)
            let bring = Self.ease(t, 16.0, 4.4)
            if quiet {
                bus.position.x = 910; bus.alpha = coach
                pup.position.x = 893
                rug.position.x = 710
                parent.position.x = 372
                chick.position.x = 528
            } else {
                bus.position.x = -670 + 1650 * coach
                pup.position.x = 436 + 495 * sniff + 352 * tug
                let bounce = abs(sin(t * 5.8)) * (t < 14 ? 17 : 4)
                pup.position.y = 82 + bounce
                pup.zRotation = -0.15 * (Self.ease(t, 4.8, 0.7) - Self.ease(t, 6.6, 0.9))
                rug.position.x = 737 + 336 * tug
                lamp.position.x = 1103 + 363 * tug
                lamp.zRotation = sin(t * 4.7) * 0.10 * (1 - coach)
                parent.position.x = 324 + 389 * bring
                chick.position.x = 498 + 343 * bring
                parent.position.y = 124 + abs(sin(t * 4)) * 8
                chick.position.y = 91 + abs(sin(t * 6)) * 10
            }
            parent.alpha = Self.ease(t, 5, 1.5)
            chick.alpha = Self.ease(t, 5.6, 1.3)
            glow.position.x = lamp.position.x
            glow.alpha = 0.30 + 0.28 * Self.ease(t, 4.1, 1)
        }
    }
    private func crossing() {
        switch stop {
        case .cafe:
            plate("Stop0")
            let bus = piece("Bus", 419, 118, 978, 1)
            let rug = piece("Blanket", 902, 76, 192, 3)
            let dog = piece("dog", 1103, 93, 304, 4, cast: true)
            let chick = piece("duckling", 1299, 101, 205, 5, cast: true)
            cues = [(0.7, "door"), (3.0, "dog")]
            if !reduced {
                moves.append { t in
                    bus.position.x = 419 + 2080 * Self.ease(t, 3.4, 3.6)
                    let h = Self.ease(t, 0.6, 3.1)
                    dog.position.x = 760 + 359 * h; dog.position.y = 93 + abs(sin(t * 5)) * 14
                    chick.position.x = 940 + 361 * h; chick.position.y = 99 + abs(sin(t * 6)) * 10
                    rug.position.x = dog.position.x - 216
                }
            }
        case .theater:
            plate("Stop1")
            let stub = piece("Ticket", 665, 58, 358, 3)
            stub.zRotation = -0.15
            _ = piece("cat", 1155, 66, 284, 4, cast: true)
            cues = [(1.2, "cat"), (4.1, "lift")]
            if !reduced { moves.append { t in stub.zRotation = -0.15 + 0.07 * sin(t * 2.5) } }
        case .wedding:
            plate("Stop2")
            _ = piece("Ticket", 480, 51, 220, 3)
            _ = piece("bunny", 690, 77, 336, 4, cast: true)
            _ = piece("owl", 1240, 81, 276, 3, cast: true)
            cues = [(1.1, "breeze"), (3.5, "owl")]
        case .ferry:
            plate("Stop3")
            _ = piece("Blanket", 585, 72, 226, 3)
            _ = piece("parentDuck", 831, 93, 320, 4, cast: true)
            _ = piece("duckling", 1045, 71, 215, 5, cast: true)
            _ = piece("Lantern", 1214, 86, 156, 6)
            cues = [(0.4, "breeze"), (2.7, "duckling")]
        default:
            plate("ferry", "Assets/Venues")
            _ = piece("dog", 850, 123, 326, 4, cast: true)
            _ = piece("duckling", 1086, 118, 208, 5, cast: true)
            lanterns(10)
            cues = [(1.1, "happy")]
        }
    }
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
        let dt = min(0.1, max(0, currentTime - (previous ?? currentTime)))
        previous = currentTime
        age += CGFloat(dt)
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
