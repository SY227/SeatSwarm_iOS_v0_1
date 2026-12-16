import SpriteKit
import UIKit

/// Vector accents for the landscape. These are rasterized once in artwork points.
enum ScenicArt {
    static let bird = Art.make(CGSize(width: 64, height: 24)) { c in
        c.setFillColor(UIColor.white.cgColor)
        c.move(to: CGPoint(x: 0, y: 3))
        c.addQuadCurve(to: CGPoint(x: 32, y: 14), control: CGPoint(x: 17, y: -3))
        c.addQuadCurve(to: CGPoint(x: 64, y: 3), control: CGPoint(x: 47, y: -3))
        c.addQuadCurve(to: CGPoint(x: 32, y: 24), control: CGPoint(x: 47, y: 5))
        c.addQuadCurve(to: CGPoint(x: 0, y: 3), control: CGPoint(x: 17, y: 5))
        c.fillPath()
    }

    static let orchard = Art.make(CGSize(width: 320, height: 240)) { c in
        let b = Brush(c: c)
        b.shape(
            0x674936,
            [
                (136, 230), (151, 110), (99, 52), (147, 90), (157, 39), (165, 114), (225, 66), (169, 133),
                (173, 233),
            ])
        for (x, y, r) in [(82, 99, 58), (207, 98, 75), (149, 76, 72), (258, 115, 34), (115, 130, 40)] {
            b.oval(0x4C7052, x - r, y - r, 2 * r, 2 * r)
            b.oval(0x77994A, x - r, y - r, 2 * r - 4, 2 * r - 18)
            b.oval(0x9EBA54, x - r, y - r, r + 12, r)
            b.oval(0xD2DC70, x - r + 9, y - r + 4, r / 2, r / 3)
            for i in 0..<16 {
                let a = x - r + i * 571 % (2 * r)
                let h = y - r + i * 283 % r
                b.oval(i.isMultiple(of: 2) ? 0xF0E390 : 0xA1C05A, a, h, 6 + i % 7, 7)
            }
        }
        b.oval(0x789440, 4, 213, 309, 25)
        b.oval(0xA9B755, 21, 202, 146, 26)
    }

    static let roadside = Art.make(CGSize(width: 344, height: 330)) { c in
        let b = Brush(c: c)
        b.shape(0x75533B, [(134, 314), (141, 73), (164, 77), (176, 314)])
        b.shape(0xC89154, [(137, 314), (141, 79), (151, 76), (146, 314)])
        b.shape(0x72503C, [(87, 91), (142, 71), (216, 88), (211, 97), (141, 84), (90, 102)])
        b.shape(0x3E6170, [(119, 67), (136, 18), (169, 18), (189, 67)])
        b.shape(0xFFD188, [(124, 54), (139, 21), (165, 21), (172, 54)])
        b.shape(0xFFF6B0, [(124, 54), (139, 21), (151, 21), (146, 54)])
        b.shape(0x85513D, [(104, 17), (152, 1), (196, 17), (187, 22), (113, 22)])
        for i in 0..<26 {
            let x = i * 739 % 288
            let y = 282 + i * 241 % 53
            b.oval(i.isMultiple(of: 2) ? 0x718E47 : 0xAABF52, x, y - 48, 55, 79)
            b.oval(i.isMultiple(of: 3) ? 0xECA35A : 0xFFF1AB, x + 21, y - 45, 8, 10)
        }
    }

    // Each silhouette has a strong roofline or sail, legible even at a distance.
    static func feature(_ scenery: Scenery) -> SKTexture {
        switch scenery {
        case .nature: return orchard
        case .water: return sail
        case .street: return cottages
        case .wall: return viaduct
        case .tunnel: return tunnel
        default: return beacon
        }
    }

    static let sail = Art.make(CGSize(width: 320, height: 240)) { c in
        let b = Brush(c: c)
        b.oval(0x4D9FB4, 0, 178, 320, 60)
        b.oval(0x89D3CD, 3, 180, 314, 22)
        for i in 0..<10 { b.oval(0xFFF8D3, 39 + i * 173 % 190, 196 + i * 39 % 34, 31 + i, 4) }
        b.shape(0x773D32, [(153, 8), (161, 8), (161, 176), (153, 176)])
        b.shape(0xB8473D, [(149, 29), (145, 155), (32, 154)])
        b.shape(0xFF7D53, [(149, 29), (145, 131), (51, 131)])
        b.shape(0xFFE9B4, [(168, 39), (290, 155), (168, 155)])
        b.shape(0xFFFEEB, [(168, 39), (254, 143), (168, 143)])
        b.shape(0xCB5240, [(162, 7), (213, 16), (162, 26)])
        b.shape(0x794133, [(29, 159), (284, 159), (244, 191), (65, 191)])
        b.shape(0xF49F5C, [(29, 159), (284, 159), (269, 171), (44, 171)])
    }

    static let beacon = Art.make(CGSize(width: 320, height: 240)) { c in
        let b = Brush(c: c)
        b.oval(0x75945C, 11, 199, 292, 38)
        b.oval(0xCDD267, 45, 192, 218, 29)
        b.shape(0x754734, [(102, 217), (124, 65), (196, 65), (220, 217)])
        b.shape(0xFFE8BE, [(108, 212), (130, 70), (190, 70), (213, 212)])
        b.shape(0xD45140, [(115, 166), (120, 130), (201, 130), (207, 166)])
        b.shape(0xE1443B, [(125, 98), (129, 70), (192, 70), (196, 98)])
        b.shape(0x8D523F, [(165, 72), (193, 72), (210, 212), (178, 212)], alpha: 0.4)
        b.oval(0x405567, 140, 174, 32, 32)
        b.box(0x405567, 140, 187, 32, 25)
        b.box(0x534445, 106, 60, 108, 16)
        b.box(0x764036, 124, 29, 74, 34)
        b.box(0xFFF4A0, 130, 29, 62, 30)
        b.box(0x87575C, 143, 29, 4, 30)
        b.box(0x87575C, 174, 29, 4, 30)
        b.shape(0xB53534, [(103, 30), (160, 2), (218, 30)])
        b.shape(0xFF7653, [(103, 30), (160, 2), (136, 30)])
    }

    static let cottages = Art.make(CGSize(width: 320, height: 240)) { c in
        let b = Brush(c: c)
        for (x, y) in [(9, 135), (184, 97), (93, 61)] {
            b.box(0xFFDA99, x + 6, y, 106, 227 - y)
            b.box(0xB57255, x + 72, y, 42, 227 - y)
            b.shape(0xB84830, [(x - 3, y), (x + 49, y - 55), (x + 120, y), (x + 120, y + 9), (x - 3, y + 9)])
            b.shape(0xFF9663, [(x - 3, y), (x + 49, y - 55), (x + 21, y)])
            for row in 0..<((220 - y) / 33) {
                let top = y + 18 + row * 33
                b.box(0x705349, x + 14, top, 19, 21)
                b.box(0x705349, x + 42, top, 19, 21)
                b.box(0xFFD875, x + 86, top, 16, 21)
            }
        }
        b.oval(0x8EAD57, 3, 208, 313, 29)
    }

    static let pillar = Art.make(CGSize(width: 102, height: 540)) { c in
        let b = Brush(c: c)
        b.box(0x532C44, 20, 76, 62, 396)
        b.box(0x7D4C50, 24, 76, 33, 396)
        b.box(0xDB9252, 29, 76, 7, 396)
        b.box(0xF7C777, 31, 76, 3, 396)
        b.box(0xAC6540, 67, 76, 6, 396)
        for y in [12, 455] {
            b.box(0x673446, 6, y, 90, 72)
            b.box(0x965335, 8, y + 5, 86, 63)
            b.box(0xAC6A39, 11, y + 10, 56, 51)
            b.box(0xFFD687, 6, y + 5, 90, 6)
            b.box(0xF1B950, 10, y + 58, 82, 5)
            b.shape(0xF7C777, [(51, y + 16), (68, y + 35), (51, y + 53), (34, y + 35)])
            b.shape(0xFFEDA1, [(51, y + 16), (51, y + 53), (34, y + 35)])
            b.oval(0x753747, 44, y + 28, 14, 14)
        }
    }

    static let viaduct = masonry(arch: false)
    static let tunnel = masonry(arch: true)

    private static func masonry(arch: Bool) -> SKTexture {
        Art.make(CGSize(width: 320, height: 240)) { c in
            let b = Brush(c: c)
            b.oval(0x729055, 4, 6, 310, 240)
            b.box(0x8A675D, 11, 68, 298, 170)
            for i in 0..<4 {
                for j in 0..<5 {
                    let w = 58
                    let x = 13 + j * w
                    let y = 72 + i * 42
                    b.box(i.isMultiple(of: 2) ? 0xB18A71 : 0xA87A64, x, y, w - 3, 38)
                }
            }
            if arch {
                b.oval(0xD8AD88, 40, 38, 240, 213)
                b.oval(0x392D44, 61, 55, 198, 196)
                b.box(0x392D44, 61, 152, 198, 87)
                b.oval(0xFFD66B, 78, 135, 16, 18)
                b.oval(0xFFD66B, 228, 135, 16, 18)
            }
        }
    }
}

private struct Brush {
    let c: CGContext
    func color(_ value: Int, _ alpha: CGFloat = 1) {
        let r = CGFloat((value >> 16) & 255) / 255
        let g = CGFloat((value >> 8) & 255) / 255
        let b = CGFloat(value & 255) / 255
        c.setFillColor(UIColor(red: r, green: g, blue: b, alpha: alpha).cgColor)
    }
    func oval(_ value: Int, _ x: Int, _ y: Int, _ w: Int, _ h: Int) {
        color(value)
        c.fillEllipse(in: CGRect(x: x, y: y, width: w, height: h))
    }
    func box(_ value: Int, _ x: Int, _ y: Int, _ w: Int, _ h: Int) {
        color(value)
        c.fill(CGRect(x: x, y: y, width: w, height: h))
    }
    func shape(_ value: Int, _ path: [(Int, Int)], alpha: CGFloat = 1) {
        color(value, alpha)
        for (i, p) in path.enumerated() {
            let point = CGPoint(x: p.0, y: p.1)
            if i == 0 { c.move(to: point) } else { c.addLine(to: point) }
        }
        c.fillPath()
    }
}

extension ScenicArt {
    /// Exhaustive binding means a newly introduced cue cannot silently ship
    /// invisible. The same cue is used by the audio director.
    static func binding(_ cue: WorldCue, for scenery: Scenery) -> SKTexture {
        switch cue {
        case .landmark: return feature(scenery)
        case .tunnel: return tunnel
        case .glare: return sun
        case .band: return band
        case .construction: return digger
        case .horn: return horn
        case .bakery: return bakery
        case .fishmarket: return fish
        case .flowers: return flowers
        }
    }

    static let shaft = Art.make(CGSize(width: 320, height: 448)) { c in
        c.addLines(between: [
            CGPoint(x: 0, y: 0), CGPoint(x: 218, y: 0),
            CGPoint(x: 320, y: 448), CGPoint(x: 118, y: 448),
        ])
        c.closePath()
        c.clip()
        let colors = [Art.ivory.cgColor, Art.gold.withAlphaComponent(0).cgColor] as CFArray
        if let gradient = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: nil)
        {
            c.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: 448), options: [])
        }
    }

    static let sightline = Art.make(CGSize(width: 228, height: 340)) { c in
        c.addLines(between: [
            CGPoint(x: 0, y: 0), CGPoint(x: 228, y: 0), CGPoint(x: 114, y: 340),
        ])
        c.setFillColor(UIColor.white.withAlphaComponent(0.51).cgColor)
        c.fillPath()
        c.move(to: CGPoint(x: 0, y: 0))
        c.addLine(to: CGPoint(x: 114, y: 340))
        c.addLine(to: CGPoint(x: 228, y: 0))
        c.setLineWidth(7)
        c.setStrokeColor(UIColor.white.cgColor)
        c.strokePath()
    }

    static let foldedDoor = Art.make(CGSize(width: 88, height: 86)) { c in
        let b = Brush(c: c)
        b.box(0x462A30, 0, 0, 88, 86)
        b.box(0xDB9544, 4, 4, 80, 77)
        b.box(0x20675F, 7, 7, 74, 70)
        b.box(0xFFEDA4, 12, 20, 64, 6)
        b.box(0x399E87, 12, 32, 64, 28)
    }

    static let shelter = Art.make(CGSize(width: 320, height: 240)) { c in
        let b = Brush(c: c)
        for x in [44, 252] {
            b.box(0x63372F, x, 40, 22, 198)
            b.box(0xE8A64D, x, 40, 9, 184)
        }
        b.shape(0xA33D2D, [(0, 65), (48, 8), (275, 8), (320, 65)])
        b.box(0xFFD785, 0, 57, 320, 16)
        b.box(0x653636, 36, 170, 245, 18)
        b.box(0xDF914B, 36, 166, 245, 12)
        for x in [83, 204] { b.box(0x63372F, x, 185, 15, 45) }
    }

    static let sun = Art.make(CGSize(width: 320, height: 240)) { c in
        let b = Brush(c: c)
        for i in 0..<12 {
            let angle = CGFloat(i) * .pi / 6
            let x = 149 + Int(102 * cos(angle))
            let y = 109 + Int(102 * sin(angle))
            b.oval(0xFFCF47, x, y, 22, 22)
        }
        b.oval(0xD97935, 77, 37, 166, 166)
        b.oval(0xFFD970, 82, 42, 156, 156)
        b.oval(0xFFFFAB, 107, 54, 112, 119)
    }

    static let flowers = Art.make(CGSize(width: 320, height: 140)) { c in
        let b = Brush(c: c)
        for i in 0..<37 {
            let x = i * 101 % 275
            let y = 20 + i * 131 % 80
            b.oval(i.isMultiple(of: 3) ? 0x42724F : 0x86AA55, x, y, 45, 67)
            let petal = [0xFF986E, 0xFFFCD2, 0xFFC769][i % 3]
            for j in 0..<5 {
                let angle = CGFloat(j) * 2 * .pi / 5
                b.oval(petal, x + 12 + Int(11 * cos(angle)), y + Int(11 * sin(angle)), 17, 17)
            }
            b.oval(0xCF612F, x + 15, y + 3, 11, 11)
        }
    }

    static let bakery = cart(fish: false)
    static let fish = cart(fish: true)

    private static func cart(fish: Bool) -> SKTexture {
        Art.make(CGSize(width: 320, height: 240)) { c in
            let b = Brush(c: c)
            let trim = fish ? 0x428DA8 : 0xCD5037
            for x in [43, 243] {
                b.box(0x61332E, x, 37, 21, 167)
                b.oval(0x423039, x - 19, 179, 60, 60)
                b.oval(0xFFD076, x - 4, 194, 30, 30)
            }
            b.box(0x6F3F30, 19, 131, 279, 66)
            b.box(trim, 23, 135, 270, 51)
            b.box(0xFFD367, 20, 145, 277, 7)
            for i in 0..<9 {
                let color = i.isMultiple(of: 2) ? trim : 0xFFF4CA
                b.box(color, 7 + 34 * i, 13, 34, 46)
                b.oval(color, 7 + 34 * i, 40, 34, 35)
            }
            for i in 0..<3 {
                let x = i * 74 + 51
                if fish {
                    b.oval(0x88DCDF, x, 100, 54, 28)
                    b.oval(0x482F34, x + 12, 106, 7, 7)
                    b.shape(0x8ACEE3, [(x + 46, 114), (x + 69, 93), (x + 69, 133)])
                } else {
                    b.oval(0xF7B442, x, 90, 65, 45)
                    for j in 0..<3 { b.oval(0xFFE7A5, x + 14 + 14 * j, 96, 6, 22) }
                }
            }
        }
    }

    static let digger = Art.make(CGSize(width: 320, height: 240)) { c in
        let b = Brush(c: c)
        b.box(0x623733, 40, 176, 202, 42)
        for x in [49, 120, 187] {
            b.oval(0x40323D, x - 8, 173, 58, 58)
            b.oval(0xDCA34F, x + 7, 188, 28, 28)
        }
        b.box(0xE99427, 41, 69, 137, 110)
        b.box(0x354458, 49, 77, 119, 71)
        b.box(0x70ADC6, 52, 82, 105, 48)
        b.box(0xFFD559, 23, 144, 196, 31)
        b.shape(0xED9C2C, [(179, 134), (223, 21), (262, 21), (309, 167), (288, 167), (241, 58), (213, 146)])
        b.oval(0x613838, 221, 16, 40, 40)
        b.oval(0xFFD664, 232, 27, 18, 18)
        b.shape(0x624345, [(264, 165), (318, 165), (313, 225), (231, 225)])
    }

    static let horn = Art.make(CGSize(width: 320, height: 240)) { c in
        let b = Brush(c: c)
        b.shape(0x9D563E, [(10, 94), (140, 89), (224, 32), (224, 208), (140, 152), (10, 148)])
        b.shape(0xFFC551, [(14, 99), (144, 95), (222, 38), (222, 196), (144, 143), (14, 141)])
        b.oval(0xF9D381, 184, 21, 74, 198)
        b.oval(0x724039, 194, 31, 54, 178)
        b.oval(0x452731, 199, 54, 42, 133)
        for x in [278, 300] { b.oval(0xFFEEAB, x, 79, 14, 82) }
    }

    static let band = Art.make(CGSize(width: 320, height: 240)) { c in
        let b = Brush(c: c)
        for x in [26, 164] {
            b.box(0x532A37, x, 24, 131, 202)
            b.box(0xAE5946, x + 6, 30, 119, 191)
            for y in [34, 122] {
                b.oval(0x492838, x + 20, y, 91, 91)
                b.oval(0x774343, x + 34, y + 14, 63, 63)
                b.oval(0xFFD982, x + 47, y + 27, 37, 37)
            }
        }
    }
}
