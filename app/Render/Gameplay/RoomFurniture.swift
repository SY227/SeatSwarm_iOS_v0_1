import SpriteKit
import UIKit

extension Cutaway {
    private func rose(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ petal: Int) {
        disc(x, y + 4, r * 1.24, 0x537646)
        for i in 0..<5 {
            let a = CGFloat(i) * 2 * .pi / 5
            disc(x + cos(a) * r * 0.6, y + sin(a) * r * 0.6, r * 0.56, petal)
        }
        disc(x, y, r * 0.44, brass)
        disc(x - 2, y - 3, r * 0.19, cream)
    }

    private func lantern(_ x: CGFloat, _ y: CGFloat) {
        c.saveGState()
        c.setShadow(offset: .zero, blur: 36, color: color(0xFFD574, 0.77))
        disc(x, y, 37, 0xF9903B)
        c.restoreGState()
        rect(x - 14, y + 40, 28, 24, 5, 0xD74931)
        rect(x - 17, y - 48, 34, 98, 10, ink)
        oval(x - 32, y - 42, 64, 84, 0xFF6636)
        oval(x - 23, y - 40, 46, 79, 0xFFB755)
        oval(x - 12, y - 32, 23, 61, 0xFFF4AB)
        for d: CGFloat in [-24, 0, 24] { rect(x - 29, y + d, 58, 3, 1, ink, 0.32) }
    }

    private func speaker(_ x: CGFloat, _ y: CGFloat) {
        rect(x - 75, y - 115, 150, 262, 27, ink)
        rect(x - 68, y - 110, 136, 238, 24, brass)
        rect(x - 63, y - 105, 126, 228, 20, 0x322238)
        for cy in [y - 47, y + 64] {
            disc(x, cy, 52, 0x865357)
            disc(x, cy, 44, 0x211C31)
            disc(x, cy, 36, 0x544157)
            disc(x, cy, 24, 0xF28D42)
            disc(x - 2, cy - 2, 19, 0xFFC863)
            oval(x - 10, cy - 12, 18, 9, cream)
        }
    }

    private func bun(_ x: CGFloat, _ y: CGFloat) {
        oval(x - 30, y - 20, 60, 42, 0xA84A2E)
        oval(x - 29, y - 20, 58, 34, 0xF4A647)
        for i in -1...1 {
            let px = x + CGFloat(i) * 13
            oval(px - 3, y - 16, 7, 18, cream)
        }
    }

    func diningTable(_ b: CGRect) {
        let feast = venue == .wedding
        let round = feast && b.midY > 600
        let bounds = round ? CGRect(x: b.midX - 116, y: b.midY - 116, width: 232, height: 232) : b
        let corner: CGFloat = round ? 116 : min(32, bounds.height / 3)
        box(bounds.offsetBy(dx: 8, dy: 21), corner, ink, 0.35)
        box(bounds.offsetBy(dx: 0, dy: 14), corner, ink)
        box(bounds.offsetBy(dx: 0, dy: 9), corner, 0xB86136)
        box(bounds, corner, brass)
        wash(bounds.insetBy(dx: 6, dy: 6), max(0, corner - 6), 0xFFFAD9, 0xFFD691)
        c.saveGState()
        UIBezierPath(roundedRect: bounds, cornerRadius: corner).addClip()
        if feast {
            let x = bounds.midX
            rect(x - 30, bounds.minY, 60, bounds.height, 0, 0xE66051, 0.82)
            for d: CGFloat in [-23, 23] { rect(x + d, bounds.minY, 4, bounds.height, 0, cream) }
            rose(x - 11, bounds.midY - 17, 24, 0xFF9271)
            rose(x + 15, bounds.midY + 12, 24, cream)
        } else {
            for i in stride(from: CGFloat.zero, to: bounds.width, by: 46) {
                rect(bounds.minX + i, bounds.minY, 22, bounds.height, 0, trim, 0.16)
            }
            for j in stride(from: CGFloat.zero, to: bounds.height, by: 46) {
                rect(bounds.minX, bounds.minY + j, bounds.width, 22, 0, trim, 0.16)
            }
            bun(bounds.midX, bounds.midY)
        }
        let across = bounds.width >= bounds.height
        for d: CGFloat in [-1, 1] {
            let x = bounds.midX + (across ? d * bounds.width * 0.32 : 0)
            let y = bounds.midY + (across ? 0 : d * bounds.height * 0.32)
            disc(x, y + 4, 31, ink, 0.3)
            disc(x, y, 31, 0xFFFFFF)
            disc(x, y, 26, 0xFFD792)
            disc(x, y, 22, 0xFFFFF0)
            if !feast {
                disc(x + 17, y, 8, 0xFFFFF0)
                disc(x, y, 15, 0x783B2B)
                oval(x - 8, y - 7, 11, 6, 0xFFE4AA)
            }
        }
        c.restoreGState()
    }

    func driverCab() {
        for cy: CGFloat in [178, 956] {
            rect(1789, cy, 60, 91, 29, ink)
            rect(1797, cy + 7, 45, 72, 22, brass)
            rect(1804, cy + 14, 33, 56, 16, 0xFFFABB)
            rect(0, cy, 54, 85, 24, ink)
            rect(7, cy + 6, 41, 50, 19, 0xF86339)
            rect(8, cy + 61, 38, 16, 7, brass)
        }
        for y: CGFloat in [328, 855] {
            rect(11, y, 37, 79, 13, ink)
            for i in 0..<4 { rect(16, y + 9 + CGFloat(i * 16), 27, 6, 3, brass) }
        }
        if stage.layout == nil {
            legacyCab()
            return
        }
        guard let cab = stage.layout?.focus.first?.paintingBounds else { return }
        let x = min(1580, max(1520, cab.midX - 35))
        let y = min(830, max(310, cab.midY))
        rect(1392, 105, 370, 989, 53, ink, 0.24)
        rect(1402, 110, 354, 966, 48, 0x734027, 0.52)
        rect(1410, 116, 340, 937, 44, 0xA96943)
        for n in 0..<9 { rect(1432, 166 + CGFloat(n * 98), 296, 4, 2, cream, 0.14) }
        rect(1709, 286, 102, 636, 44, ink)
        rect(1715, 294, 90, 613, 37, trim)
        for y: CGFloat in [352, 843] {
            disc(1756, y, 33, ink)
            disc(1756, y, 25, 0xFFF8BC)
            shape([(1754, y + 6), (1758, y + 6), (1764, y - 17)], 0xFF513F)
        }
        for i in 0..<4 {
            disc(1759, 410 + CGFloat(i) * 39, 14, ink)
            disc(1759, 410 + CGFloat(i) * 39, 10, i == 0 ? 0xFC7352 : 0xC1F58D)
        }
        driver(x, y)
    }

    /// The original recording has no spare column for the driver. Keep the
    /// cab above both historical rows, without displacing their touch targets.
    private func legacyCab() {
        rect(1486, 59, 293, 233, 36, ink)
        rect(1493, 65, 279, 214, 32, trim)
        c.saveGState()
        c.translateBy(x: 1614, y: 173)
        c.scaleBy(x: 0.69, y: 0.69)
        driver(0, 0)
        c.restoreGState()
    }

    private func driver(_ x: CGFloat, _ y: CGFloat) {
        // The conductor and dash are baked into the shell, outside the
        // passenger plan. No cushion or rider hit target belongs in the cab.
        rect(x - 144, y - 143, 13, 315, 6, brass)
        rect(x - 133, y - 138, 9, 302, 4, 0xADFFF9, 0.7)
        oval(x - 105, y + 16, 203, 129, ink)
        oval(x - 99, y + 21, 192, 116, trim)
        shape([(x - 60, y + 58), (x, y + 126), (x + 54, y + 58)], cream)
        disc(x, y + 98, 14, brass)
        for ear: CGFloat in [-1, 1] {
            disc(x + ear * 76, y - 74, 30, ink)
            disc(x + ear * 76, y - 74, 24, 0xBD7148)
            disc(x + ear * 76, y - 74, 15, 0x733E31)
        }
        rect(x - 106, y - 87, 207, 179, 75, ink)
        rect(x - 100, y - 83, 195, 167, 69, 0xC77A47)
        oval(x - 89, y - 62, 178, 132, 0xE8A467)
        oval(x - 24, y - 29, 136, 105, 0x945239)
        oval(x - 20, y - 24, 128, 92, 0xB37853)
        for side: CGFloat in [-1, 1] {
            disc(x - 8 + side * 61, y - 32, 10, ink)
            disc(x - 10 + side * 61, y - 36, 3, cream)
            oval(x + 53 + side * 17, y - 6, 13, 20, ink)
        }
        rect(x + 27, y + 33, 55, 6, 3, ink)
        oval(x - 91, y - 151, 187, 75, ink)
        oval(x - 84, y - 147, 173, 63, trim)
        rect(x - 68, y - 114, 141, 25, 12, brass)
        oval(x - 65, y - 106, 158, 34, ink)
        disc(x + 10, y - 119, 18, brass)
        disc(x + 10, y - 120, 10, cream)
        let wheelX = x + 115, wheelY = y + 67
        c.setLineWidth(16)
        c.setStrokeColor(color(0x342730))
        c.strokeEllipse(in: CGRect(x: wheelX - 54, y: wheelY - 63, width: 108, height: 126))
        rect(wheelX - 52, wheelY - 10, 104, 15, 3, ink)
        rect(wheelX - 8, wheelY, 16, 57, 6, ink)
        disc(wheelX, wheelY, 19, ink)
        disc(wheelX, wheelY, 12, brass)
        for side: CGFloat in [-1, 1] {
            let paw = wheelX + side * 46
            disc(paw, wheelY + 23, 21, ink)
            disc(paw, wheelY + 21, 18, 0xFFCF82)
        }
    }

    func wheel(_ x: CGFloat) {
        for (r, shade) in [(91, ink), (84, 0x30242E), (62, 0x68505A), (51, brass), (44, cream), (36, ink)] {
            disc(x, 1108, CGFloat(r), shade)
        }
        for i in 0..<6 {
            let a = CGFloat(i) * .pi / 3
            disc(x + cos(a) * 24, 1108 + sin(a) * 24, 5, cream)
        }
        disc(x, 1108, 15, brass)
    }

    func terrace() {
        for hatch in stage.layout?.focus ?? [] {
            let b = hatch.paintingBounds
            box(b, 22, ink)
            box(b.insetBy(dx: 7, dy: 6), 17, 0x91422B)
            let stripe = b.width / 11
            for i in 0..<11 {
                let x = b.minX + CGFloat(i) * stripe
                let cloth = i.isMultiple(of: 2) ? trim : cream
                rect(x, b.minY, stripe, b.height * 0.38, 5, cloth)
                oval(x, b.minY + b.height * 0.28, stripe, 30, cloth)
            }
            for offset: CGFloat in [-0.31, 0, 0.31] { bun(b.midX + offset * b.width, b.midY + 25) }
            rect(b.minX - 6, b.maxY - 19, b.width + 12, 28, 11, ink)
            rect(b.minX, b.maxY - 13, b.width, 13, 6, brass)
        }
        for x: CGFloat in [79, 1767] {
            for y: CGFloat in [337, 708, 917] {
                rect(x - 47, y - 45, 94, 118, 14, 0x78502C)
                rose(x, y - 31, 38, 0xF5926D)
                rose(x + 8, y + 16, 27, cream)
                rose(x - 15, y + 44, 25, 0xFFA450)
            }
        }
    }

    func auditorium() {
        let cinema = venue == .theater
        for object in stage.layout?.focus ?? [] {
            let b = object.paintingBounds
            box(b.offsetBy(dx: 0, dy: 19), 28, ink)
            box(b, 28, brass)
            let face = b.insetBy(dx: 9, dy: 9)
            box(face, 21, 0x2C1A31)
            c.saveGState()
            UIBezierPath(roundedRect: face.insetBy(dx: 9, dy: 8), cornerRadius: 17).addClip()
            if cinema {
                let picture = Art.painting("Dawn", "Assets/Story", "jpg")
                let h = b.width * picture.size.height / picture.size.width
                picture.draw(in: CGRect(x: b.minX, y: b.midY - h * 0.42, width: b.width, height: h))
                box(face, 0, 0xFDFDD7, 0.19)
                for i in 0..<17 {
                    let x = b.minX + b.width * CGFloat(i) / 17
                    rect(x, b.minY + 20, 3, b.height - 40, 0, cream, 0.1)
                }
            } else {
                wash(b, 0, 0xFF9E4E, 0xB8314B)
                for i in -4...4 {
                    let x = b.midX + CGFloat(i) * b.width * 0.103
                    rect(x, b.minY, 6, b.height, 3, ink, 0.36)
                    lantern(x, b.midY)
                }
            }
            c.restoreGState()
            for x in [b.minX, b.maxX] {
                for i in -1...1 {
                    let left = x - 23 + CGFloat(i) * 26
                    let panel = CGRect(
                        x: left, y: b.minY, width: 42, height: b.height + 23 - CGFloat(i * i) * 27)
                    box(panel, 19, 0x541B36)
                    wash(panel.insetBy(dx: 4, dy: 4), 15, 0xF24440, trim)
                }
                rect(x - 54, b.midY + 9, 113, 12, 6, brass)
            }
        }
        for x: CGFloat in [129, 1720] {
            speaker(x, 298)
            if !cinema { speaker(x, 612) }
            for y: CGFloat in [829, 982] { lantern(x, y) }
        }
    }

    func reception() {
        for focus in stage.layout?.focus ?? [] {
            let b = focus.paintingBounds
            for i in 0...24 {
                let a = CGFloat(i) * .pi / 24
                let x = b.midX + (b.width / 2 - 22) * cos(a)
                let y = b.maxY - 11 - (b.height - 42) * sin(a)
                rose(x, y, 26, i.isMultiple(of: 3) ? 0xF88468 : 0xFFF2C1)
            }
        }
        for x: CGFloat in [252, 1589] {
            for i in 0..<9 {
                let a = CGFloat(i) * .pi / 4.5
                rose(x + 111 * cos(a), 337 + 107 * sin(a), 42, i.isMultiple(of: 2) ? 0xFAB68B : cream)
            }
            lantern(x, 337)
        }
        speaker(1650, 520)
        for x: CGFloat in [802, 1037] {
            for i in 0..<7 { rose(x, 529 + CGFloat(i) * 94, 26, i.isMultiple(of: 2) ? 0xFB8368 : cream) }
        }
    }

    func deck() {
        for cabin in stage.layout?.focus ?? [] {
            let b = cabin.paintingBounds
            box(b, 40, 0x3F281B, 0.44)
            box(b.insetBy(dx: 7, dy: 7), 33, trim)
            box(b.insetBy(dx: 23, dy: 26), 22, 0x367F89)
            let pitch = b.width / 13
            for i in 0..<13 {
                let x = b.minX + CGFloat(i) * pitch
                let cloth = i.isMultiple(of: 2) ? cream : 0xD5533B
                rect(x, b.minY - 18, pitch, 72, 5, cloth)
                oval(x, b.minY + 22, pitch, 43, cloth)
            }
            for x in [b.minX + 19, b.maxX - 19] {
                for y in [b.minY + 52, b.maxY - 16] {
                    disc(x, y, 22, ink)
                    disc(x, y, 18, brass)
                    disc(x - 4, y - 4, 9, cream)
                }
            }
        }
        for x: CGFloat in [160, 1684] {
            let y: CGFloat = 622
            disc(x, y, 83, ink)
            disc(x, y, 77, cream)
            rect(x - 19, y - 76, 38, 152, 8, 0xE75735)
            rect(x - 76, y - 19, 152, 38, 8, 0xE75735)
            disc(x, y, 43, ink)
            disc(x, y, 37, trim)
            for h: CGFloat in [293, 410, 841, 962] {
                disc(x, h, 35, ink)
                disc(x, h, 29, brass)
                disc(x, h, 23, 0x3B6D89)
                disc(x - 7, h - 7, 11, 0xA3E8E2)
            }
        }
    }
}

/// A brass and enamel rail below the interaction plane. These mounts use
/// top-left painting coordinates, like the counter, proscenium and cabin.
struct KeepsakeRail {
    private let center: CGPoint
    private let vertical: Bool
    private let spacing: CGFloat = 118
    private let icon: CGFloat = 112
    private let cap: CGFloat = 120
    private let thickness: CGFloat = 78

    init(_ venue: Venue) {
        switch venue {
        case .bus:
            center = CGPoint(x: 1556, y: 850)
            vertical = true
        case .cafe:
            center = CGPoint(x: 900, y: 462)
            vertical = true
        case .theater:
            center = CGPoint(x: 1589, y: 652)
            vertical = true
        case .wedding:
            center = CGPoint(x: 495, y: 330)
            vertical = true
        case .ferry:
            center = CGPoint(x: 1350, y: 620)
            vertical = false
        case .concert:
            center = CGPoint(x: 924, y: 365)
            vertical = true
        }
    }

    func install(_ items: [Keepsake], in room: SKNode) {
        guard !items.isEmpty else { return }
        let anchor = CGPoint(x: center.x, y: Art.planSize.height - center.y)
        let span = CGFloat(items.count - 1) * spacing
        let rail = SKSpriteNode(texture: KeepsakeArt.rail)
        rail.position = anchor
        rail.centerRect = CGRect(x: 0.42, y: 0, width: 0.16, height: 1)
        rail.size = CGSize(width: cap + span, height: thickness)
        rail.zRotation = vertical ? .pi / 2 : 0
        rail.zPosition = -8.5
        rail.isUserInteractionEnabled = false
        room.addChild(rail)
        for (i, item) in items.enumerated() {
            let pin = SKSpriteNode(texture: Prewarm.keepsake(item))
            pin.name = "storyKeepsake"
            let offset = CGFloat(i) * spacing - span / 2
            pin.position = anchor.adding(vertical ? 0 : offset, vertical ? -offset : 0)
            pin.size = CGSize(width: icon, height: icon)
            pin.zPosition = -8
            pin.isUserInteractionEnabled = false
            room.addChild(pin)
        }
    }
}
