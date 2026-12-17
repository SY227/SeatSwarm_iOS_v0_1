import UIKit
import SpriteKit

/// Shared, transparent 64-pixel masters for the paper checklist and the in-room
/// bubbles. Relational wishes use the actual cast portrait, including the ears.
enum RuleArt {
    private static var icons = [RuleGlyph: UIImage]()
    private static var badges = [RuleStatus: [Bool: UIImage]]()
    private static var portraits = [Species: UIImage]()
    private static let ink = UIColor(red: 0.25, green: 0.14, blue: 0.13, alpha: 1)
    private static let sky = UIColor(red: 0.56, green: 0.84, blue: 0.90, alpha: 1)
    private static let mint = UIColor(red: 0.37, green: 0.73, blue: 0.49, alpha: 1)
    private static let plum = UIColor(red: 0.49, green: 0.33, blue: 0.65, alpha: 1)
    private static let peach = UIColor(red: 0.99, green: 0.66, blue: 0.31, alpha: 1)
    private static let red = UIColor(red: 0.93, green: 0.27, blue: 0.23, alpha: 1)

    static func image(_ paint: (CGContext) -> Void) -> UIImage {
        Art.rendering()
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let size = CGSize(width: 64, height: 64)
        return UIGraphicsImageRenderer(size: size, format: format).image { renderer in
            let c = renderer.cgContext
            c.setLineWidth(3)
            c.setLineCap(.round)
            c.setLineJoin(.round)
            c.setStrokeColor(ink.cgColor)
            paint(c)
        }
    }

    static func portrait(_ rider: Species) -> UIImage {
        if let saved = portraits[rider] { return saved }
        Art.missed()
        let span = ClarityTiming.begin("Portrait render")
        defer { span.end() }
        let original = Art.painting(Art.names[rider.rawValue] + "0", "Assets/Cast")
        let crops: [(CGFloat, CGFloat, CGFloat)] = [
            (0.57, 0.36, 0.75), (0.50, 0.35, 0.72), (0.46, 0.34, 0.70), (0.41, 0.36, 0.69),
            (0.55, 0.41, 0.74), (0.47, 0.43, 0.68), (0.46, 0.35, 0.65), (0.43, 0.37, 0.76),
        ]
        let (x, y, cropSize) = crops[rider.rawValue]
        let portrait = image { c in
            let ring = CGRect(x: 1.5, y: 1.5, width: 61, height: 61)
            c.saveGState()
            c.addEllipse(in: ring)
            c.clip()
            c.setFillColor(Art.cream.cgColor)
            c.fill(ring)
            let side = 64 / cropSize
            original.draw(in: CGRect(x: 32 - side * x, y: 32 - side * y, width: side, height: side))
            c.restoreGState()
            c.strokeEllipse(in: ring)
        }
        portraits[rider] = portrait
        return portrait
    }

    static func icon(_ glyph: RuleGlyph) -> UIImage {
        if let saved = icons[glyph] { return saved }
        Art.missed()
        let span = ClarityTiming.begin("Icon render")
        defer { span.end() }
        let result = image { c in paint(glyph, on: c) }
        icons[glyph] = result
        return result
    }

    static func preparedIcon(_ glyph: RuleGlyph) -> UIImage {
        guard let icon = icons[glyph] else {
            Art.missed()
            assertionFailure("Missing prepared glyph")
            return UIImage()
        }
        return icon
    }

    static func preparedPortrait(_ rider: Species) -> UIImage {
        guard let face = portraits[rider] else {
            Art.missed()
            assertionFailure("Missing prepared portrait")
            return UIImage()
        }
        return face
    }

    private static func paint(_ glyph: RuleGlyph, on c: CGContext) {
        func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ fill: UIColor, _ r: CGFloat) {
            let rect = CGRect(x: x, y: y, width: w, height: h)
            c.addPath(UIBezierPath(roundedRect: rect, cornerRadius: r).cgPath)
            finish(fill)
        }
        func oval(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ fill: UIColor) {
            c.addEllipse(in: CGRect(x: x, y: y, width: w, height: h))
            finish(fill)
        }
        func finish(_ fill: UIColor) {
            c.setFillColor(fill.cgColor)
            c.drawPath(using: .fillStroke)
        }
        func path(_ points: [(CGFloat, CGFloat)], _ fill: UIColor? = nil) {
            c.addLines(between: points.map { CGPoint(x: $0.0, y: $0.1) })
            if let fill { c.closePath(); finish(fill) } else { c.strokePath() }
        }
        func heart() {
            c.move(to: CGPoint(x: 48, y: 29))
            c.addCurve(
                to: CGPoint(x: 48, y: 8), control1: CGPoint(x: 20, y: 9), control2: CGPoint(x: 38, y: -1))
            c.addCurve(
                to: CGPoint(x: 48, y: 29), control1: CGPoint(x: 58, y: -1), control2: CGPoint(x: 75, y: 10))
            finish(red)
        }
        func seat(_ x: CGFloat, filled: Bool) {
            box(x, 19, 25, 33, peach, 6)
            box(x - 1, 39, 27, 12, Art.gold, 5)
            if filled {
                oval(x + 3, 8, 19, 19, mint)
                box(x + 4, 27, 17, 14, mint, 6)
            }
        }
        func wave(_ y: CGFloat) {
            c.move(to: CGPoint(x: 5, y: y))
            for i in 0..<3 {
                c.addQuadCurve(
                    to: CGPoint(x: 23 + CGFloat(i) * 18, y: y),
                    control: CGPoint(x: 14 + CGFloat(i) * 18, y: y + 11))
            }
            c.strokePath()
        }
        switch glyph {
        case .near(let partner):
            portrait(partner).draw(in: CGRect(x: 1, y: 8, width: 53, height: 53))
            heart()
        case .avoid(let partner):
            portrait(partner).draw(in: CGRect(x: 3, y: 3, width: 58, height: 58))
            c.setLineWidth(12)
            c.setStrokeColor(Art.ivory.cgColor)
            path([(9, 55), (55, 9)])
            c.setLineWidth(8)
            c.setStrokeColor(red.cgColor)
            path([(9, 55), (55, 9)])
        case .nearGroup:
            for (rider, x, y) in [(Species.parentDuck, 14, 2), (.duckling, 0, 25), (.dog, 28, 25)] {
                portrait(rider).draw(in: CGRect(x: x, y: y, width: 36, height: 36))
            }
            heart()
        case .company, .alone:
            seat(4, filled: true)
            seat(35, filled: glyph == .company)
        case .faceTravel:
            seat(6, filled: true)
            path([(32, 24), (45, 24), (45, 16), (61, 31), (45, 46), (45, 38), (32, 38)], mint)
        case .quiet:
            oval(4, 16, 49, 41, Art.gold)
            c.setLineWidth(4)
            for x: CGFloat in [12, 31] {
                c.move(to: CGPoint(x: x, y: 34))
                c.addQuadCurve(to: CGPoint(x: x + 12, y: 34), control: CGPoint(x: x + 6, y: 45))
                c.strokePath()
            }
            c.setStrokeColor(plum.cgColor)
            c.setLineWidth(5)
            path([(39, 7), (58, 7), (39, 24), (58, 24)])
        case .likesNoise:
            path([(17, 48), (17, 13), (54, 5), (54, 41), (48, 41), (48, 18), (23, 24), (23, 48)], plum)
            oval(4, 39, 20, 17, plum)
            oval(35, 32, 20, 17, plum)
        case .window:
            box(7, 5, 50, 52, peach, 8)
            box(13, 11, 38, 40, sky, 4)
            path([(32, 11), (32, 51)])
            path([(13, 30), (51, 30)])
            box(4, 52, 56, 7, Art.gold, 3)
        case .openView, .scenery(.nature):
            box(5, 6, 54, 51, sky, 8)
            oval(33, 12, 18, 18, Art.gold)
            path([(6, 40), (22, 23), (39, 42), (49, 33), (58, 42), (58, 55), (6, 55)], mint)
        case .sightline:
            box(7, 5, 50, 32, sky, 5)
            c.move(to: CGPoint(x: 4, y: 41))
            c.addQuadCurve(to: CGPoint(x: 60, y: 41), control: CGPoint(x: 32, y: 7))
            c.addQuadCurve(to: CGPoint(x: 4, y: 41), control: CGPoint(x: 32, y: 75))
            finish(.white)
            oval(21, 30, 22, 22, Art.teal)
            c.setFillColor(UIColor.white.cgColor)
            c.fillEllipse(in: CGRect(x: 26, y: 33, width: 7, height: 7))
        case .sheltered:
            c.setLineWidth(5)
            c.move(to: CGPoint(x: 32, y: 5))
            c.addLine(to: CGPoint(x: 32, y: 49))
            c.addCurve(
                to: CGPoint(x: 47, y: 46), control1: CGPoint(x: 32, y: 61), control2: CGPoint(x: 47, y: 61))
            c.strokePath()
            c.setLineWidth(3)
            c.move(to: CGPoint(x: 4, y: 34))
            c.addCurve(
                to: CGPoint(x: 60, y: 34), control1: CGPoint(x: 6, y: 0), control2: CGPoint(x: 58, y: 0))
            for x: CGFloat in [42, 22, 4] {
                c.addQuadCurve(to: CGPoint(x: x, y: 34), control: CGPoint(x: x + 10, y: 26))
            }
            finish(Art.coral)
        case .freshAir:
            c.setLineWidth(4)
            c.setStrokeColor(Art.teal.cgColor)
            path([(6, 16), (30, 16)])
            path([(12, 26), (21, 26)])
            c.setStrokeColor(ink.cgColor)
            c.move(to: CGPoint(x: 57, y: 7))
            c.addCurve(
                to: CGPoint(x: 17, y: 48), control1: CGPoint(x: 34, y: 19), control2: CGPoint(x: 13, y: 19))
            c.addQuadCurve(to: CGPoint(x: 57, y: 7), control: CGPoint(x: 59, y: 60))
            finish(mint)
            path([(8, 56), (43, 29)])
        case .bakery:
            c.move(to: CGPoint(x: 4, y: 39))
            c.addCurve(
                to: CGPoint(x: 60, y: 39), control1: CGPoint(x: 0, y: 6), control2: CGPoint(x: 64, y: 6))
            c.addCurve(
                to: CGPoint(x: 4, y: 39), control1: CGPoint(x: 60, y: 55), control2: CGPoint(x: 4, y: 55))
            finish(peach)
            path([(17, 18), (24, 30)])
            path([(29, 15), (36, 27)])
            path([(41, 16), (48, 28)])
        case .scenery(.water):
            oval(21, 5, 23, 23, Art.gold)
            c.setStrokeColor(Art.teal.cgColor)
            c.setLineWidth(5)
            wave(28)
            wave(39)
            wave(50)
        case .scenery(.landmark):
            path([(21, 56), (27, 22), (40, 22), (45, 56)], Art.rose)
            box(21, 14, 24, 13, Art.gold, 2)
            path([(17, 14), (33, 3), (49, 14)], Art.coral)
            path([(10, 56), (54, 56)])
        case .scenery(.street):
            path([(5, 57), (24, 8), (40, 8), (59, 57)], plum)
            c.setStrokeColor(Art.cream.cgColor)
            c.setLineWidth(5)
            path([(32, 15), (32, 25)])
            path([(32, 36), (32, 49)])
        case .scenery(.tunnel):
            box(5, 6, 54, 50, peach, 18)
            box(16, 18, 32, 40, ink, 15)
        case .scenery(.wall):
            box(5, 9, 54, 46, Art.coral, 3)
            path([(5, 24), (59, 24)])
            path([(5, 40), (59, 40)])
            path([(32, 9), (32, 24)])
            path([(18, 24), (18, 40)])
            path([(46, 24), (46, 40)])
            path([(32, 40), (32, 55)])
        case .scenery(.screen), .scenery(.stage):
            box(4, 9, 56, 41, glyph == .scenery(.stage) ? plum : sky, 4)
            path([(25, 19), (43, 30), (25, 41)], Art.cream)
            path([(8, 56), (56, 56)])
        }
    }

    static func tint(_ status: RuleStatus) -> UIColor {
        switch status {
        case .satisfied: return UIColor(red: 0.015, green: 0.36, blue: 0.23, alpha: 1)
        case .violated: return UIColor(red: 0.95, green: 0.31, blue: 0.25, alpha: 1)
        case .pending: return UIColor(white: 0.36, alpha: 1)
        }
    }

    static func badge(_ status: RuleStatus, preview: Bool) -> UIImage {
        if let saved = badges[status]?[preview] { return saved }
        Art.missed()
        let span = ClarityTiming.begin("Badge render")
        defer { span.end() }
        let result = image { c in
            let color = tint(status)
            c.setLineWidth(6)
            c.setStrokeColor((preview ? color : Art.ivory).cgColor)
            c.setFillColor((preview ? Art.ivory : color).cgColor)
            if status == .pending { c.setLineDash(phase: 0, lengths: [3, 7]) }
            c.addEllipse(in: CGRect(x: 3, y: 3, width: 58, height: 58))
            c.drawPath(using: .fillStroke)
            c.setLineDash(phase: 0, lengths: [])
            let mark: UIColor = preview ? color : .white
            c.setStrokeColor(mark.cgColor)
            c.setLineWidth(9)
            switch status {
            case .satisfied:
                c.move(to: CGPoint(x: 15, y: 32))
                c.addLine(to: CGPoint(x: 27, y: 43))
                c.addLine(to: CGPoint(x: 48, y: 20))
            case .violated:
                c.move(to: CGPoint(x: 20, y: 20))
                c.addLine(to: CGPoint(x: 44, y: 44))
                c.move(to: CGPoint(x: 44, y: 20))
                c.addLine(to: CGPoint(x: 20, y: 44))
            case .pending:
                c.setFillColor(mark.cgColor)
                for x: CGFloat in [14, 27, 40] {
                    c.fillEllipse(in: CGRect(x: x, y: 27, width: 10, height: 10))
                }
            }
            c.strokePath()
        }
        badges[status, default: [:]][preview] = result
        return result
    }

    /// INV-55 samples the generated masters, including antialiasing. Check
    /// the grayscale average and the silhouettes of the two white marks.
    static func badgesReadable() -> Bool {
        func grays(_ status: RuleStatus, preview: Bool = false) -> [UInt8] {
            var bytes = [UInt8](repeating: 255, count: 64 * 64)
            guard let master = badge(status, preview: preview).cgImage else { return [] }
            bytes.withUnsafeMutableBytes { buffer in
                guard
                    let context = CGContext(
                        data: buffer.baseAddress, width: 64, height: 64, bitsPerComponent: 8, bytesPerRow: 64,
                        space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)
                else { return }
                context.draw(master, in: CGRect(x: 0, y: 0, width: 64, height: 64))
            }
            return bytes
        }
        let yes = grays(.satisfied), no = grays(.violated)
        guard !yes.isEmpty, yes.count == no.count else { return false }
        let delta = zip(yes, no).reduce(0) { $0 + Int($1.1) - Int($1.0) }
        let changed = zip(yes, no).filter { ($0.0 > 220) != ($0.1 > 220) }
        // Downsample each master to half resolution with a two-by-two
        // box filter. Compare the marks again on the blurred images.
        func half(_ pixels: [UInt8]) -> [Int] {
            var result = [Int]()
            for y in stride(from: 0, to: 64, by: 2) {
                for x in stride(from: 0, to: 64, by: 2) {
                    let i = y * 64 + x
                    let top = Int(pixels[i]) + Int(pixels[i + 1])
                    let bottom = Int(pixels[i + 64]) + Int(pixels[i + 65])
                    result.append((top + bottom) / 4)
                }
            }
            return result
        }
        let a = half(yes), b = half(no)
        let blurred = zip(a, b).reduce(0) { $0 + $1.1 - $1.0 }
        let marks = zip(a, b).filter { ($0.0 > 220) != ($0.1 > 220) }
        guard delta >= 18 * yes.count && changed.count > 200 && blurred >= 18 * a.count && marks.count > 45
        else { return false }
        // A dotted pending mark must also survive the filter, including
        // the dark-on-paper silhouettes used by the preview.
        for preview in [false, true] {
            var masters = [[UInt8]]()
            for status in [RuleStatus.satisfied, .violated, .pending] {
                let pixels = grays(status, preview: preview)
                guard pixels.count == 4096 else { return false }
                for previous in masters {
                    let full = zip(previous, pixels).filter { abs(Int($0.0) - Int($0.1)) > 30 }
                    let small = zip(half(previous), half(pixels)).filter { abs($0.0 - $0.1) > 30 }
                    guard full.count > 150 && small.count > 32 else { return false }
                }
                masters.append(pixels)
            }
        }
        return true
    }
}
