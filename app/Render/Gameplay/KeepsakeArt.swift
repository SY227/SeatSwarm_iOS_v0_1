import SpriteKit
import UIKit

/// The same small objects travel on the cabin rail and on the postcard.
/// Paint at twice the in-room size so the larger postcard can show the folds.
struct KeepsakeArt {
    private let c: CGContext
    private let ink = 0x41243A
    private let ivory = 0xFFF5CD
    private let honey = 0xFFC449
    private let coral = 0xF25258
    private let mint = 0x53DAC4

    static func paint(_ item: Keepsake) -> SKTexture {
        Art.make(CGSize(width: 240, height: 240)) { context in
            let brush = KeepsakeArt(c: context)
            context.setLineJoin(.round)
            context.setLineCap(.round)
            switch item {
            case .collarLantern: brush.tag()
            case .sharedRibbon: brush.bow()
            case .paperBoat: brush.boat()
            }
        }
    }

    static let rail = Art.make(CGSize(width: 220, height: 94)) { context in
        let b = KeepsakeArt(c: context)
        b.bar(4, 9, 212, 81, 39, b.ink)
        b.bar(8, 6, 204, 76, 36, 0xBA7135)
        b.bar(8, 3, 204, 72, 36, 0xFFD77C)
        b.bar(14, 9, 192, 60, 30, 0x713942)
        b.bar(17, 12, 186, 52, 26, 0x235362)
        b.bar(20, 20, 180, 35, 17, 0x31727A)
        for x: CGFloat in [27, 193] {
            b.oval(x, 40, 8, 8, b.ink)
            b.oval(x, 38, 6, 6, b.honey)
            b.oval(x - 2, 36, 3, 3, b.ivory)
        }
    }

    private func color(_ n: Int) -> CGColor {
        UIColor(
            red: CGFloat(n >> 16 & 255) / 255, green: CGFloat(n >> 8 & 255) / 255,
            blue: CGFloat(n & 255) / 255, alpha: 1
        ).cgColor
    }

    private func oval(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ shade: Int) {
        c.setFillColor(color(shade))
        c.fillEllipse(in: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2))
    }

    private func bar(
        _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ radius: CGFloat, _ shade: Int
    ) {
        c.setFillColor(color(shade))
        let frame = CGRect(x: x, y: y, width: w, height: h)
        c.addPath(UIBezierPath(roundedRect: frame, cornerRadius: radius).cgPath)
        c.fillPath()
    }

    private func fill(_ shade: Int, edge: CGFloat = 0) {
        c.closePath()
        c.setFillColor(color(shade))
        c.setLineWidth(edge)
        c.setStrokeColor(color(ink))
        c.drawPath(using: edge > 0 ? .fillStroke : .fill)
    }

    private func fold(_ shade: Int, _ points: [(CGFloat, CGFloat)], edge: CGFloat = 0) {
        c.addLines(between: points.map { CGPoint(x: $0.0, y: $0.1) })
        fill(shade, edge: edge)
    }

    private func tag() {
        // Teal collar, brass split ring, paper ribs and a backlit paw.
        bar(21, 16, 198, 49, 24, ink)
        bar(29, 23, 182, 31, 15, 0x11918E)
        bar(41, 24, 159, 8, 4, mint)
        for x: CGFloat in [53, 78, 162, 187] { oval(x, 42, 6, 6, ivory) }
        oval(120, 52, 28, 31, ink)
        oval(120, 52, 20, 24, honey)
        oval(120, 52, 11, 14, ink)
        bar(111, 193, 18, 38, 6, ink)
        bar(115, 198, 10, 28, 4, coral)
        oval(120, 136, 83, 75, ink)
        oval(120, 134, 74, 65, 0xF46934)
        oval(120, 131, 60, 62, honey)
        oval(120, 128, 47, 58, 0xFFF498)
        for y: CGFloat in [60, 184] {
            bar(76, y, 88, 24, 10, ink)
            bar(85, y + 4, 70, 11, 5, honey)
            bar(92, y + 5, 30, 4, 2, ivory)
        }
        oval(120, 146, 26, 19, ink)
        oval(91, 124, 10, 13, ink)
        oval(120, 110, 12, 14, ink)
        oval(149, 124, 10, 13, ink)
        oval(64, 110, 5, 11, ivory)
    }

    private func bow() {
        // Mirror the two loops, retaining each rider's own colour.
        for left in [true, false] {
            let cloth = left ? coral : mint
            let shade = left ? 0xA12448 : 0x177783
            let gleam = left ? 0xFFA795 : 0xB6FFF0
            c.saveGState()
            if !left {
                c.translateBy(x: 240, y: 0)
                c.scaleBy(x: -1, y: 1)
            }
            fold(cloth, [(106, 99), (26, 196), (63, 187), (77, 219), (132, 111)], edge: 10)
            fold(shade, [(111, 107), (59, 175), (84, 160), (120, 116)])
            c.move(to: CGPoint(x: 117, y: 92))
            c.addCurve(
                to: CGPoint(x: 22, y: 55), control1: CGPoint(x: 81, y: 46), control2: CGPoint(x: 26, y: 8))
            c.addCurve(
                to: CGPoint(x: 38, y: 148), control1: CGPoint(x: 7, y: 113), control2: CGPoint(x: 18, y: 144))
            c.addQuadCurve(to: CGPoint(x: 119, y: 113), control: CGPoint(x: 63, y: 160))
            fill(cloth, edge: 10)
            oval(53, 122, 23, 14, shade)
            fold(shade, [(52, 109), (112, 100), (61, 133)])
            oval(46, 57, 14, 9, gleam)
            c.restoreGState()
        }
        oval(120, 107, 41, 39, ink)
        oval(120, 104, 33, 30, honey)
        c.move(to: CGPoint(x: 120, y: 125))
        c.addCurve(
            to: CGPoint(x: 120, y: 93), control1: CGPoint(x: 82, y: 100), control2: CGPoint(x: 107, y: 78))
        c.addCurve(
            to: CGPoint(x: 120, y: 125), control1: CGPoint(x: 133, y: 78), control2: CGPoint(x: 158, y: 100))
        fill(0xAC294C)
    }

    private func boat() {
        // A folded ticket, with a little gold passenger looking over the bow.
        oval(120, 204, 96, 14, 0x207B85)
        oval(120, 201, 69, 9, mint)
        fold(ivory, [(20, 149), (93, 34), (184, 149)], edge: 10)
        fold(0x84D8DD, [(39, 138), (90, 56), (85, 139)])
        fold(0xDE9769, [(96, 48), (127, 139), (96, 132)])
        oval(152, 121, 42, 34, ink)
        oval(152, 121, 34, 28, honey)
        oval(163, 89, 39, 38, ink)
        oval(163, 89, 31, 30, honey)
        oval(149, 74, 9, 6, ivory)
        oval(174, 85, 6, 8, ink)
        fold(0xFF7839, [(189, 91), (217, 99), (189, 112)], edge: 6)
        fold(ivory, [(13, 119), (120, 145), (227, 119), (183, 197), (58, 197)], edge: 11)
        fold(0xE5AA70, [(33, 132), (117, 153), (117, 191), (64, 189)])
        fold(0xE7524C, [(51, 163), (118, 175), (195, 163), (189, 174), (119, 184), (57, 175)])
    }
}
