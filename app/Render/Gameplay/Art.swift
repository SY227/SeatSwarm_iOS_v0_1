import SpriteKit
import UIKit
import os.signpost

extension CGPoint {
    func adding(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: self.x + x, y: self.y + y) }
    func mixed(_ point: CGPoint, _ progress: CGFloat) -> CGPoint {
        adding((point.x - x) * progress, (point.y - y) * progress)
    }
    func distance(to point: CGPoint) -> CGFloat { hypot(point.x - x, point.y - y) }
}

enum Art {
    static let trace = OSLog(subsystem: "SeatSwarm", category: .pointsOfInterest)
    static let size = CGSize(width: 1849, height: 851)
    static let center = CGPoint(x: size.width / 2, y: size.height / 2)
    static let planSize = CGSize(width: 1849, height: 1200)
    static let planCenter = CGPoint(x: planSize.width / 2, y: planSize.height / 2)
    static let door = CGPoint(x: planCenter.x, y: 18)
    static let names = ["cat", "owl", "parrot", "skunk", "bunny", "duckling", "parentDuck", "dog"]
    // Entry, draw and the SpriteKit completion callback are serialized on main.
    static var playing = false
    static private(set) var missesDuringPlay = 0
    static private(set) var rendersDuringPlay = 0

    static func missed() {
        guard playing && Thread.isMainThread else { return }
        missesDuringPlay += 1
        ClarityTiming.count("missesDuringPlay")
    }

    static func rendering() {
        guard playing && Thread.isMainThread else { return }
        rendersDuringPlay += 1
        ClarityTiming.count("rendersDuringPlay")
    }

    private static let cache: NSCache<NSString, SKTexture> = {
        let items = NSCache<NSString, SKTexture>()
        items.totalCostLimit = 80 * 1024 * 1024
        return items
    }()
    static func painting(_ name: String, _ folder: String, _ suffix: String = "png") -> UIImage {
        let span = ClarityTiming.begin("Image decode")
        defer { span.end() }
        guard let url = Bundle.main.url(forResource: name, withExtension: suffix, subdirectory: folder),
            let bytes = try? Data(contentsOf: url, options: .mappedIfSafe), let image = UIImage(data: bytes)
        else { preconditionFailure("Missing bundled art \(name)") }
        return image
    }
    static func load(_ name: String, _ folder: String = "Assets", _ suffix: String = "png") -> SKTexture {
        let key = (folder + "/" + name + "." + suffix) as NSString
        if let texture = cache.object(forKey: key) { return texture }
        missed()
        let span = ClarityTiming.begin("Texture load")
        defer { span.end() }
        let image = painting(name, folder, suffix)
        let texture = SKTexture(image: image)
        texture.filteringMode = .linear
        cache.setObject(texture, forKey: key, cost: Int(image.size.width * image.size.height) * 4)
        return texture
    }
    static func make(_ size: CGSize, painting: (CGContext) -> Void) -> SKTexture {
        rendering()
        let span = ClarityTiming.begin("Effect render")
        defer { span.end() }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let art = UIGraphicsImageRenderer(size: size, format: format).image { box in painting(box.cgContext) }
        return SKTexture(image: art)
    }
    static let light = make(CGSize(width: 256, height: 256)) { c in
        let colors =
            [
                UIColor.white.cgColor, UIColor.white.withAlphaComponent(0.56).cgColor,
                UIColor.white.withAlphaComponent(0.0).cgColor,
            ] as CFArray
        if let g = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 0.4, 1])
        {
            c.drawRadialGradient(
                g, startCenter: CGPoint(x: 128, y: 128), startRadius: 0,
                endCenter: CGPoint(x: 128, y: 128), endRadius: 128, options: [])
        }
    }
    static let star = make(CGSize(width: 64, height: 64)) { c in
        c.move(to: CGPoint(x: 32, y: 1))
        for (x, y) in [(54, 32), (32, 63), (10, 32), (32, 1)] {
            c.addQuadCurve(to: CGPoint(x: x, y: y), control: CGPoint(x: 32, y: 32))
        }
        c.setFillColor(UIColor.white.cgColor)
        c.fillPath()
    }
    static let note = make(CGSize(width: 72, height: 84)) { c in
        c.setFillColor(UIColor.white.cgColor)
        c.fillEllipse(in: CGRect(x: 6, y: 53, width: 31, height: 24))
        c.fill(CGRect(x: 28, y: 7, width: 9, height: 59))
        c.move(to: CGPoint(x: 33, y: 7))
        c.addCurve(
            to: CGPoint(x: 57, y: 43), control1: CGPoint(x: 55, y: 13), control2: CGPoint(x: 74, y: 24))
        c.addQuadCurve(to: CGPoint(x: 33, y: 21), control: CGPoint(x: 58, y: 26))
        c.fillPath()
    }
    static let heart = make(CGSize(width: 72, height: 70)) { c in
        c.move(to: CGPoint(x: 36, y: 64))
        c.addCurve(
            to: CGPoint(x: 36, y: 15), control1: CGPoint(x: -29, y: 23), control2: CGPoint(x: 16, y: -9))
        c.addCurve(
            to: CGPoint(x: 36, y: 64), control1: CGPoint(x: 56, y: -9), control2: CGPoint(x: 101, y: 23))
        c.setFillColor(UIColor.white.cgColor)
        c.fillPath()
    }
    static let feather = make(CGSize(width: 144, height: 100)) { c in
        c.setFillColor(UIColor.white.cgColor)
        c.move(to: CGPoint(x: 5, y: 90))
        c.addCurve(
            to: CGPoint(x: 139, y: 10), control1: CGPoint(x: 17, y: 26), control2: CGPoint(x: 75, y: 0))
        c.addCurve(
            to: CGPoint(x: 5, y: 90), control1: CGPoint(x: 100, y: 77), control2: CGPoint(x: 65, y: 93))
        c.fillPath()
    }
    static let gold = UIColor(red: 1, green: 0.81, blue: 0.34, alpha: 1)
    static let cream = UIColor(red: 1, green: 0.95, blue: 0.70, alpha: 1)
    static let ivory = UIColor(red: 1, green: 0.965, blue: 0.84, alpha: 1)
    static let spray = UIColor(red: 0.59, green: 0.92, blue: 1, alpha: 1)
    static let rose = UIColor(red: 1, green: 0.63, blue: 0.58, alpha: 1)
    static let coral = UIColor(red: 1, green: 0.42, blue: 0.32, alpha: 1)
    static let lilac = UIColor(red: 0.88, green: 0.64, blue: 1, alpha: 1)
    static let teal = UIColor(red: 0.08, green: 0.32, blue: 0.34, alpha: 1)
    static let shadow = UIColor(red: 0.2, green: 0.09, blue: 0.16, alpha: 1)
}
extension SKNode {
    @discardableResult
    func sprite(_ texture: SKTexture, _ color: UIColor, _ width: CGFloat, _ height: CGFloat, _ layer: CGFloat)
        -> SKSpriteNode
    {
        let node = SKSpriteNode(texture: texture, color: color, size: CGSize(width: width, height: height))
        node.colorBlendFactor = 1
        node.zPosition = layer
        addChild(node)
        return node
    }
}
