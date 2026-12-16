import SpriteKit
import UIKit

/// Vector accents for the landscape. These are rasterized once in artwork points.
enum ScenicArt {
    /// Coordinates are traced along the inside of the glass on the painted frame.
    /// Cutting out the hanging straps keeps them in front of the moving landscape.
    static let shuttleGlass = Art.make(Art.size) { c in
        let b = Brush(c: c)
        c.setFillColor(UIColor.white.cgColor)
        c.move(to: CGPoint(x: 366, y: 161))
        c.addQuadCurve(to: CGPoint(x: 404, y: 121), control: CGPoint(x: 370, y: 125))
        c.addQuadCurve(to: CGPoint(x: 462, y: 116), control: CGPoint(x: 441, y: 153))
        c.addQuadCurve(to: CGPoint(x: 658, y: 108), control: CGPoint(x: 542, y: 110))
        c.addCurve(
            to: CGPoint(x: 716, y: 107), control1: CGPoint(x: 665, y: 143), control2: CGPoint(x: 714, y: 143))
        c.addLine(to: CGPoint(x: 898, y: 105))
        c.addCurve(
            to: CGPoint(x: 959, y: 105), control1: CGPoint(x: 901, y: 142), control2: CGPoint(x: 957, y: 143))
        c.addLine(to: CGPoint(x: 1140, y: 107))
        c.addCurve(
            to: CGPoint(x: 1201, y: 109), control1: CGPoint(x: 1142, y: 142),
            control2: CGPoint(x: 1194, y: 144))
        c.addLine(to: CGPoint(x: 1390, y: 116))
        c.addQuadCurve(to: CGPoint(x: 1450, y: 123), control: CGPoint(x: 1417, y: 153))
        c.addQuadCurve(to: CGPoint(x: 1481, y: 162), control: CGPoint(x: 1479, y: 128))
        c.addLine(to: CGPoint(x: 1481, y: 247))
        c.addQuadCurve(to: CGPoint(x: 1450, y: 281), control: CGPoint(x: 1482, y: 280))
        c.addLine(to: CGPoint(x: 393, y: 281))
        c.addQuadCurve(to: CGPoint(x: 365, y: 248), control: CGPoint(x: 365, y: 282))
        c.fillPath()
        for corners in [
            [(0, 74), (40, 85), (51, 105), (51, 155), (0, 147)],
            [(0, 171), (51, 181), (51, 439), (46, 454), (0, 478)],
            [(101, 116), (110, 104), (176, 123), (187, 137), (187, 181), (101, 167)],
            [(101, 188), (187, 202), (187, 383), (180, 396), (101, 436)],
            [(222, 143), (230, 139), (276, 153), (280, 165), (280, 199), (222, 191)],
            [(222, 211), (280, 218), (280, 347), (271, 358), (222, 380)],
            [(1568, 164), (1573, 155), (1610, 145), (1615, 151), (1615, 196), (1568, 201)],
            [(1568, 220), (1615, 214), (1615, 370), (1570, 351)],
            [(1648, 149), (1656, 136), (1687, 128), (1687, 187), (1648, 193)],
            [(1648, 213), (1687, 206), (1687, 407), (1649, 388)],
            [(1749, 157), (1756, 144), (1769, 146), (1774, 159), (1774, 446), (1768, 457), (1750, 446)],
            [(1818, 146), (1825, 136), (1839, 133), (1849, 148), (1849, 477), (1841, 491), (1820, 478)],
        ] {
            b.shape(0xFFFFFF, corners)
        }
    }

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
