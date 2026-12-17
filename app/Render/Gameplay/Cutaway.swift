import SpriteKit
import UIKit

/// Cache by stage fingerprint. Furniture and glazing are authored data.
final class VenueAtlas {
    private let textures: [String: SKTexture]

    init(_ images: [String: UIImage]) {
        textures = images.mapValues { image in
            let page = SKTexture(image: image)
            page.filteringMode = .linear
            return page
        }
    }

    var pages: [SKTexture] { Array(textures.values) }

    func textureNamed(_ name: String) -> SKTexture {
        guard let page = textures[name] else { preconditionFailure("Missing venue layer " + name) }
        return page
    }
}

extension PlanRect {
    var paintingBounds: CGRect {
        CGRect(x: CGFloat(x), y: CGFloat(y), width: CGFloat(width), height: CGFloat(height))
    }
}

/// All locations are in the stage's top-left drawing coordinates. Only
/// furniture that moves or changes with the simulation gets a separate node.
struct Cutaway {
    let stage: StageDefinition
    let c: CGContext
    let ink = 0x492A2C
    let cream = 0xFFF1BF
    let brass = 0xEA9F45
    var venue: Venue { stage.venue }
    private static var recent: (UInt64, VenueAtlas)?

    static func atlas(for stage: StageDefinition) -> VenueAtlas {
        if let recent, recent.0 == stage.fingerprint { return recent.1 }
        Art.missed()
        let span = ClarityTiming.begin("Cutaway render")
        defer { span.end() }
        func render(_ size: CGSize, _ paint: (Cutaway) -> Void) -> UIImage {
            Art.rendering()
            let format = UIGraphicsImageRendererFormat()
            format.scale = 2532 / Art.planSize.width
            return UIGraphicsImageRenderer(size: size, format: format).image { renderer in
                paint(Cutaway(stage: stage, c: renderer.cgContext))
            }
        }
        let tile = CGSize(width: 270, height: 230)
        let dictionary: [String: UIImage] = [
            "shellBack": render(Art.planSize) { $0.back() },
            "shellFront": render(Art.planSize) { $0.glaze() },
            "seat": render(tile) { $0.upholster(front: true) },
            "bench": render(tile) { $0.upholster(front: false) },
            "mouse": render(CGSize(width: 170, height: 210)) { $0.walker() },
            "pavement": render(CGSize(width: 960, height: 2100)) { $0.street() },
        ]
        PaletteSamples.export(stage.venue, images: dictionary)
        let atlas = VenueAtlas(dictionary)
        recent = (stage.fingerprint, atlas)
        return atlas
    }

    var trim: Int {
        switch venue {
        case .bus: return 0x15756B
        case .cafe: return 0xBA473B
        case .theater: return 0x902343
        case .ferry: return 0x225988
        case .wedding: return 0x568257
        case .concert: return 0x502449
        }
    }

    func color(_ n: Int, _ alpha: CGFloat = 1) -> CGColor {
        UIColor(
            red: CGFloat(n >> 16 & 255) / 255, green: CGFloat(n >> 8 & 255) / 255,
            blue: CGFloat(n & 255) / 255, alpha: alpha
        ).cgColor
    }

    func rect(
        _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat, _ n: Int, _ a: CGFloat = 1
    ) {
        box(CGRect(x: x, y: y, width: w, height: h), r, n, a)
    }

    func box(_ bounds: CGRect, _ r: CGFloat, _ n: Int, _ a: CGFloat = 1) {
        c.setFillColor(color(n, a))
        c.addPath(UIBezierPath(roundedRect: bounds, cornerRadius: r).cgPath)
        c.fillPath()
    }

    func wash(_ bounds: CGRect, _ r: CGFloat, _ top: Int, _ bottom: Int, alpha: CGFloat = 1) {
        let colors = [color(top, alpha), color(bottom, alpha)] as CFArray
        guard
            let gradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: nil)
        else { return }
        c.saveGState()
        UIBezierPath(roundedRect: bounds, cornerRadius: r).addClip()
        c.drawLinearGradient(
            gradient, start: bounds.origin, end: CGPoint(x: bounds.minX, y: bounds.maxY), options: [])
        c.restoreGState()
    }

    func oval(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ n: Int, _ a: CGFloat = 1) {
        c.setFillColor(color(n, a))
        c.fillEllipse(in: CGRect(x: x, y: y, width: w, height: h))
    }

    func disc(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat, _ n: Int, _ a: CGFloat = 1) {
        oval(x - radius, y - radius, 2 * radius, 2 * radius, n, a)
    }

    func shape(_ points: [(CGFloat, CGFloat)], _ n: Int, _ a: CGFloat = 1) {
        c.addLines(between: points.map { CGPoint(x: $0.0, y: $0.1) })
        c.closePath()
        c.setFillColor(color(n, a))
        c.fillPath()
    }

    private func back() {
        let border = CGRect(x: 6, y: 12, width: 1837, height: 1158)
        let radius: CGFloat = venue == .ferry ? 180 : (venue == .bus ? 112 : 52)
        box(border.offsetBy(dx: 0, dy: 20), radius, ink)
        wash(border, radius, trim, ink)
        let rim = border.insetBy(dx: 12, dy: 12)
        wash(rim, radius - 12, 0xFFF8DE, brass)
        box(rim.insetBy(dx: 22, dy: 19), radius - 30, trim)
        box(rim.insetBy(dx: 30, dy: 28), radius - 34, ink)
        let floor = rim.insetBy(dx: 37, dy: 36)
        c.saveGState()
        UIBezierPath(roundedRect: floor, cornerRadius: radius - 42).addClip()
        flooring(in: floor)
        for aisle in stage.layout?.aisle ?? [] { runner(aisle.paintingBounds) }
        c.restoreGState()
        c.saveGState()
        if venue == .ferry {
            // The rails and gangway follow the curved hull, even where the
            // rectangular door polygon continues all the way to the edge.
            UIBezierPath(roundedRect: border, cornerRadius: radius).addClip()
        }
        for wall in stage.layout?.walls ?? [] {
            let b = wall.paintingBounds
            let side = b.width < b.height
            let accent = side ? b.insetBy(dx: b.width * 0.42, dy: 12) : b.insetBy(dx: 12, dy: b.height * 0.43)
            box(accent, 4, cream, 0.8)
        }
        for window in stage.layout?.windows ?? [] { pane(window.paintingBounds) }
        switch venue {
        case .bus:
            driverCab()
            if stage.layout == nil {
                for seat in stage.graph.seats where seat.side != .none {
                    c.saveGState()
                    c.translateBy(x: seat.side == .left ? 54 : 1795, y: CGFloat(seat.y))
                    c.rotate(by: .pi / 2)
                    pane(CGRect(x: -102, y: -24, width: 204, height: 48))
                    c.restoreGState()
                }
            }
            c.saveGState()
            c.clip(to: CGRect(x: 0, y: 1105, width: 1849, height: 95))
            for x: CGFloat in [454, 1474] { wheel(x) }
            c.restoreGState()
        case .cafe: terrace()
        case .theater, .concert: auditorium()
        case .wedding: reception()
        case .ferry: deck()
        }
        for table in stage.layout?.tables ?? [] { diningTable(table.paintingBounds) }
        for door in stage.layout?.doors ?? [] {
            if venue == .ferry {
                gangway(door.paintingBounds)
            } else {
                entrance(door.paintingBounds)
            }
        }
        c.restoreGState()
    }

    private func flooring(in b: CGRect) {
        switch venue {
        case .theater, .concert:
            let cinema = venue == .theater
            wash(b, 0, cinema ? 0x482340 : 0x213259, cinema ? 0x8F3446 : 0x6D3F63)
            for i in 0..<18 {
                for j in 0..<24 {
                    let x = CGFloat(j) * 88 + CGFloat(i % 2) * 44
                    let y = CGFloat(i) * 74
                    shape([(x, y - 13), (x + 9, y), (x, y + 13), (x - 9, y)], cream, 0.092)
                }
            }
        case .cafe:
            wash(b, 0, 0xBA694D, 0xF6B16D)
            for i in 0..<12 {
                for j in 0..<18 {
                    let x = CGFloat(j) * 110, y = CGFloat(i) * 110
                    rect(x, y, 108, 108, 6, (i + j).isMultiple(of: 2) ? cream : 0xFFAC73, 0.52)
                    shape([(x - 11, y), (x, y - 11), (x + 11, y), (x, y + 11)], trim, 0.72)
                }
            }
        case .bus, .ferry, .wedding:
            let pale = venue == .wedding
            wash(b, 0, pale ? 0xEBD587 : 0xBC7045, pale ? 0xBD8048 : 0xEDB56F)
            for i in 0..<21 {
                let y = CGFloat(i * 61)
                rect(0, y, 1850, 3, 0, ink, 0.17)
                rect(0, y + 3, 1850, 4, 0, cream, 0.23)
                for j in -1...4 {
                    let x = CGFloat(j * 470 + i * 191 % 470)
                    rect(x, y, 2, 60, 0, ink, 0.12)
                    rect(x, y + 4, 470, 57, 0, j.isMultiple(of: 2) ? cream : ink, 0.047)
                    rect(x + 36, y + 19, 161, 4, 2, cream, 0.15)
                    oval(x + 270, y + 33, 89, 8, ink, 0.09)
                }
            }
        }
        wash(b, 0, ink, cream, alpha: 0.09)
    }

    private func runner(_ b: CGRect) {
        let textile: Int
        switch venue {
        case .bus: textile = 0xFFE3A6
        case .cafe: textile = 0xD26B40
        case .ferry: textile = 0x4E9B9F
        case .wedding: textile = 0xFFDCAA
        case .theater: textile = 0xAC3041
        case .concert: textile = 0x256E84
        }
        let horizontal = b.width > b.height
        box(b, 4, ink, 0.22)
        let pad = b.insetBy(dx: horizontal ? 0 : 5, dy: horizontal ? 5 : 0)
        box(pad, 3, textile, 0.87)
        for side: CGFloat in [-1, 1] {
            let x = horizontal ? b.minX : b.midX + side * (b.width / 2 - 18)
            let y = horizontal ? b.midY + side * (b.height / 2 - 18) : b.minY
            rect(x, y, horizontal ? b.width : 5, horizontal ? 5 : b.height, 2, brass, 0.87)
        }
        if venue == .bus {
            for i in 0..<4 {
                let x = b.minX + 168 + CGFloat(i) * 380
                if x > b.maxX - 85 { break }
                let y = b.midY
                shape([(x - 18, y - 21), (x + 22, y), (x - 18, y + 21), (x - 4, y)], 0xBD7841, 0.67)
            }
        }
    }

    private func pane(_ b: CGRect) {
        let frame =
            b.height < 38
            ? CGRect(x: b.minX, y: b.midY < 600 ? b.maxY - 38 : b.minY, width: b.width, height: 38)
            : b
        box(frame, 13, ink)
        box(frame.insetBy(dx: 4, dy: 4), 10, brass)
        let pane = frame.insetBy(dx: 8, dy: 6)
        c.saveGState()
        UIBezierPath(roundedRect: pane, cornerRadius: 8).addClip()
        wash(pane, 0, 0x3F8C9C, 0xBEF0DE)
        for x in [b.minX + 12, b.midX + 16] {
            shape(
                [(x, frame.maxY), (x + 17, frame.minY), (x + 47, frame.minY), (x + 30, frame.maxY)], 0xFEFFE6,
                0.61)
        }
        c.restoreGState()
    }

    private func gangway(_ door: CGRect) {
        let landing = door.insetBy(dx: 12, dy: 0)
        let top = door.minY + 102
        let span = (door.maxY - top) / 9
        for j in 0..<9 {
            let y = top + CGFloat(j) * span
            let teak = j.isMultiple(of: 2) ? 0xCB8F5F : 0xE5AB72
            rect(landing.minX, y, landing.width, span - 2, 4, teak)
            rect(landing.minX, y, landing.width, 3, 1, cream, 0.57)
        }
        for x in [landing.minX, landing.maxX] {
            rect(x - 5, top, 10, door.maxY - top, 5, ink)
            rect(x - 3, top, 6, door.maxY - top, 3, cream)
            for y in [top, top + span * 4, top + span * 8] {
                disc(x, y, 15, ink)
                disc(x, y - 3, 12, brass)
                disc(x - 3, y - 6, 6, cream)
            }
        }
    }

    private func entrance(_ b: CGRect) {
        box(b, 6, ink)
        for i in 0..<3 {
            let step = b.height / 3
            let y = b.minY + CGFloat(i) * step
            rect(b.minX + 6, y, b.width - 12, step - 3, 3, i == 2 ? trim : 0xAD7553)
            rect(b.minX + 7, y, b.width - 14, 4, 2, cream, 0.67)
        }
        for x in [b.minX, b.maxX - 7] {
            rect(x, b.minY, 7, b.height, 3, brass)
        }
    }

    private func glaze() {
        // Glass and highlights are the only layer drawn above the riders.
        for window in stage.layout?.windows ?? [] {
            let pane = window.paintingBounds
            box(pane.insetBy(dx: 10, dy: 3), 6, 0xFFFFEB)
        }
    }
}
