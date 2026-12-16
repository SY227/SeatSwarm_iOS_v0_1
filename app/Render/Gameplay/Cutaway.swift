import SpriteKit
import UIKit

/// The source coordinate space is shared by all six dioramas. Bake the
/// cutaway into separate atlas pages at stage entry, never on a frame tick.
final class VenueAtlas {
    private let textures: [String: SKTexture]

    init(_ images: [String: UIImage]) {
        textures = images.mapValues { image in
            let page = SKTexture(image: image)
            page.filteringMode = .linear
            return page
        }
        SKTexture.preload(Array(textures.values)) {}
    }

    func textureNamed(_ name: String) -> SKTexture {
        guard let page = textures[name] else { preconditionFailure("Missing venue layer " + name) }
        return page
    }
}

struct Cutaway {
    let venue: Venue
    let c: CGContext
    let ink = 0x512F30
    let cream = 0xFFF1BF
    let brass = 0xEAA14B

    private static var recent: (Venue, VenueAtlas)?

    static func atlas(for venue: Venue) -> VenueAtlas {
        if let recent, recent.0 == venue { return recent.1 }
        func render(_ size: CGSize, _ paint: (Cutaway) -> Void) -> UIImage {
            let format = UIGraphicsImageRendererFormat()
            format.scale = 2532 / Art.size.width
            return UIGraphicsImageRenderer(size: size, format: format).image { renderer in
                paint(Cutaway(venue: venue, c: renderer.cgContext))
            }
        }
        let tile = CGSize(width: 270, height: 230)
        let dictionary: [String: UIImage] = [
            "shellBack": render(Art.size) { $0.back() },
            "shellFront": render(Art.size) { $0.front() },
            "seat": render(tile) { $0.upholster(front: true) },
            "bench": render(tile) { $0.upholster(front: false) },
            "mouse": render(CGSize(width: 170, height: 210)) { $0.walker() },
            "pavement": render(CGSize(width: 960, height: 640)) { $0.street() },
        ]
        let atlas = VenueAtlas(dictionary)
        recent = (venue, atlas)
        return atlas
    }

    private var trim: Int {
        switch venue {
        case .bus: return 0x217A74
        case .cafe: return 0xAC5236
        case .theater: return 0x882942
        case .ferry: return 0x264F70
        case .wedding: return 0x77904B
        case .concert: return 0x492947
        }
    }

    private func color(_ n: Int, _ alpha: CGFloat = 1) -> CGColor {
        UIColor(
            red: CGFloat(n >> 16 & 255) / 255, green: CGFloat(n >> 8 & 255) / 255,
            blue: CGFloat(n & 255) / 255, alpha: alpha
        ).cgColor
    }

    private func rect(
        _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat, _ n: Int, _ a: CGFloat = 1
    ) {
        c.setFillColor(color(n, a))
        c.addPath(UIBezierPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r).cgPath)
        c.fillPath()
    }

    private func oval(
        _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ n: Int, _ a: CGFloat = 1
    ) {
        c.setFillColor(color(n, a))
        c.fillEllipse(in: CGRect(x: x, y: y, width: w, height: h))
    }

    private func wheel(_ x: CGFloat) {
        for (radius, shade) in [
            (106, ink), (96, brass), (87, 0x32262D), (58, 0x63444A), (48, cream), (38, 0xC07941),
        ] {
            let r = CGFloat(radius)
            oval(x - r, 742 - r, 2 * r, 2 * r, shade)
        }
        for n in 0..<6 {
            let angle = CGFloat(n) * .pi / 3
            oval(x + 26 * cos(angle) - 5, 737 + 26 * sin(angle), 10, 10, ink)
        }
        oval(x - 16, 726, 32, 32, cream)
        oval(x - 14, 727, 20, 16, 0xFFFFFF)
    }

    private func back() {
        // Back glazing is transparent. Carved posts and a slim roof rim bracket
        // the faces and separate the two benches without obscuring either row.
        if venue != .wedding {
            rect(13, 69, 1822, 687, 92, 0x3C232A, 0.44)
            rect(24, 85, 1800, 310, 77, 0xFFEFBD, 0.32)
            for x: CGFloat in [21, 1770] {
                rect(x - 6, 108, 68, 641, 26, ink)
                rect(x, 109, 54, 622, 22, brass)
                rect(x + 5, 122, 32, 599, 16, cream)
                rect(x + 11, 134, 12, 568, 6, 0xFFFFFF, 0.6)
            }
            rect(21, 58, 1807, 60, 30, ink)
            rect(28, 54, 1790, 52, 26, brass)
            rect(38, 51, 1772, 40, 20, cream)
            rect(63, 58, 1720, 9, 4, 0xFFFFFF, 0.78)
        }
        let deck = venue == .wedding ? 0x657A3B : 0x5E3134
        rect(20, 364, 1809, 388, 48, deck, 0.90)
        for row: CGFloat in [398, 696] {
            rect(18, row, 1813, 72, 18, ink)
            rect(22, row + 6, 1805, 31, 13, trim)
            rect(25, row + 7, 1799, 7, 3, brass)
            rect(25, row + 48, 1799, 9, 4, 0xA35A3A)
        }
        switch venue {
        case .bus:
            for i in 1...4 {
                let x = CGFloat(i) * 346 + 45
                rect(x, 109, 18, 279, 2, 0x734438)
                rect(x + 1, 109, 9, 279, 2, cream)
                rect(x + 19, 120, 13, 253, 6, cream, 0.2)
            }
            rect(3, 645, 1843, 128, 41, ink)
            rect(9, 646, 1831, 111, 37, trim)
            rect(13, 664, 1823, 13, 6, brass)
            rect(14, 682, 1821, 7, 3, cream)
            rect(5, 276, 57, 338, 19, trim)
            for x: CGFloat in [10, 1788] {
                rect(x, 550, 49, 82, 19, ink)
                rect(x + 6, 555, 37, 37, 15, x < 50 ? cream : 0xEF6841)
                rect(x + 6, 596, 37, 25, 12, brass)
                rect(x, 704, 51, 39, 12, cream)
            }
            wheel(375)
            wheel(1474)
            rect(736, 712, 377, 24, 10, ink)
            rect(740, 714, 369, 8, 4, brass)
        case .cafe:
            for i in 0..<25 {
                let x = CGFloat(i) * 72 + 24
                let shade = i.isMultiple(of: 2) ? cream : 0xCC5941
                rect(x, 19, 72, 98, 8, shade)
                oval(x, 88, 72, 53, shade)
                rect(x, 88, 72, 12, 2, ink, 0.20)
                rect(x, 30, 72, 9, 4, 0xFFFFFF, 0.31)
            }
            for x: CGFloat in [45, 1738] {
                rect(x, 140, 54, 102, 25, ink)
                rect(x + 6, 151, 42, 78, 16, brass)
                rect(x + 12, 160, 29, 60, 13, cream)
            }
        case .theater, .concert:
            rect(115, 10, 1619, 116, 50, ink)
            rect(122, 16, 1605, 103, 45, 0xB66D40)
            rect(130, 23, 1589, 87, 42, trim)
            for i in 0..<27 {
                let x = CGFloat(i) * 58 + 160
                oval(x, 50, 32, 32, brass)
                oval(x + 4, 52, 24, 24, cream)
                oval(x + 7, 54, 13, 13, 0xFFFFFF)
            }
            for x: CGFloat in [0, 1765] {
                rect(x, 250, 84, 400, 24, ink)
                for i in 0..<4 {
                    let y = CGFloat(i) * 95 + 267
                    oval(x + 7, y, 69, 69, brass)
                    oval(x + 10, y + 3, 63, 63, 0x332337)
                    oval(x + 26, y + 19, 31, 31, 0x915340)
                }
            }
        case .wedding:
            for i in 0...48 {
                let angle = .pi * CGFloat(i) / 48
                let x = Art.center.x + cos(angle) * 885
                let y = 458 - sin(angle) * 416
                oval(x - 53, y - 38, 106, 93, 0x68773D)
                oval(x - 54, y - 42, 92, 64, 0xA4AB53)
                oval(x - 29, y - 29, 58, 58, i.isMultiple(of: 3) ? 0xFDB093 : cream)
                oval(x - 8, y - 8, 16, 16, brass)
            }
        case .ferry:
            c.move(to: CGPoint(x: 8, y: 671))
            for p in [(1840, 660), (1721, 822), (137, 822)] { c.addLine(to: CGPoint(x: p.0, y: p.1)) }
            c.setFillColor(color(trim))
            c.fillPath()
            rect(21, 673, 1796, 28, 12, cream)
            rect(66, 727, 1710, 18, 7, 0xD8644E)
            for i in 0..<9 {
                let x = CGFloat(i) * 177 + 196
                oval(x, 756, 47, 47, brass)
                oval(x + 5, 761, 37, 37, 0x262037)
                oval(x + 10, 766, 20, 14, 0xA6D9F7)
            }
            for x: CGFloat in [0, 1718] {
                oval(x, 175, 129, 129, cream)
                oval(x + 14, 189, 101, 101, 0xE56239)
                oval(x + 32, 207, 65, 65, trim)
            }
        }
    }

    private func front() {
        rect(32, 149, 1785, 568, 68, 0xFFE7C6, 0.27)
        rect(3, 561, 1843, 176, 32, cream)
        rect(13, 571, 1823, 151, 27, trim)
        rect(18, 572, 1813, 18, 9, cream)
        for x: CGFloat in [103, 628, 1392] {
            c.move(to: CGPoint(x: x, y: 172))
            c.addLine(to: CGPoint(x: x + 166, y: 172))
            c.addLine(to: CGPoint(x: x - 12, y: 546))
            c.addLine(to: CGPoint(x: x - 104, y: 546))
            c.setFillColor(color(0xFFFFFF, 0.51))
            c.fillPath()
        }
    }

    private func upholster(front: Bool) {
        let upholstery: Int
        switch venue {
        case .bus: upholstery = front ? 0x3C7877 : 0x8A5267
        case .ferry: upholstery = front ? 0x3C6082 : 0x30716E
        case .cafe, .wedding: upholstery = front ? 0x7A935B : 0xB77449
        case .theater: upholstery = front ? 0xA83538 : 0x892D48
        case .concert: upholstery = front ? 0x395F6B : 0x77395D
        }
        rect(5, 2, 260, 206, 50, ink)
        rect(10, 6, 250, 201, 46, brass)
        rect(14, 10, 242, 197, 42, upholstery)
        rect(20, 14, 230, 135, 38, cream, 0.12)
        rect(25, 15, 220, 34, 16, cream, 0.12)
        for x: CGFloat in [54, 108, 162, 216] {
            oval(x - 9, 76, 18, 19, ink, 0.55)
            oval(x - 5, 76, 10, 10, cream, 0.44)
        }
        rect(1, 138, 268, 91, 33, ink)
        rect(5, 139, 260, 84, 30, upholstery)
        rect(7, 140, 256, 60, 27, cream, 0.35)
        rect(17, 143, 236, 18, 9, cream, 0.20)
        rect(8, 199, 254, 5, 2, brass, 0.75)
    }

    private func walker() {
        for x: CGFloat in [10, 97] {
            oval(x, 9, 63, 70, ink)
            oval(x + 4, 16, 55, 57, 0xDE977F)
            oval(x + 6, 188, 45, 17, ink)
        }
        rect(30, 93, 110, 98, 32, trim)
        oval(17, 34, 138, 100, ink)
        oval(23, 38, 127, 90, 0xCA9868)
        oval(65, 77, 60, 45, cream)
        for x: CGFloat in [57, 112] { oval(x, 65, 13, 18, ink) }
        oval(84, 81, 24, 16, ink)
        rect(25, 121, 124, 18, 8, brass)
    }

    private func street() {
        let water = venue == .ferry || venue == .concert
        let field = venue == .wedding
        let ground = water ? 0x335471 : (field ? 0x71974C : 0xA8765F)
        rect(0, 0, 960, 640, 0, ground)
        for n in 0..<325 {
            let x = CGFloat(n * 499 % 960)
            let y = CGFloat(n * 389 % 640)
            let width = CGFloat(n * 151 % 64) + 25
            rect(x, y, width, 4 + CGFloat(n % 7), 4, n.isMultiple(of: 3) ? cream : ink, water ? 0.22 : 0.08)
        }
        if field {
            for n in 0..<52 {
                let x = CGFloat(n * 397 % 938)
                let y = CGFloat(n * 227 % 613)
                oval(x, y, 18, 18, n.isMultiple(of: 2) ? cream : 0xFFAD81)
            }
        } else if !water {
            for i in 0..<6 {
                let x = CGFloat(i) * 160
                rect(x, 0, 158, 75, 6, 0xDDA571)
                rect(x, 6, 158, 50, 5, 0xF7CF9B)
                rect(x, 50, 158, 4, 2, cream)
            }
            rect(0, 78, 960, 9, 4, ink, 0.45)
            if venue == .bus {
                for n in 0..<3 { rect(CGFloat(n) * 320, 393, 206, 13, 6, cream, 0.85) }
            }
        }
    }
}
