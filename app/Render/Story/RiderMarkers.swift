import SpriteKit
import UIKit

/// Keep one reusable control per cast member so VoiceOver can keep its focus
/// when another passenger moves. The objects never enter the SpriteKit layer.
@MainActor
final class RiderMarkers {
    private weak var cabin: Cabin?
    private weak var canvas: SKView?
    private let buttons = Species.allCases.map { RiderMarkerControl($0) }
    private var last = [OffscreenMarker]()
    private var priorFrame = CGRect.zero
    private var reduced = false
    var visible: [UIControl] { buttons.filter { !$0.isHidden && $0.superview != nil } }
    var riders: [Species] { last.map(\.rider) }

    func install(in view: SKView, cabin: Cabin) {
        remove()
        self.canvas = view
        self.cabin = cabin
        for button in buttons {
            button.isHidden = true
            button.showSeat = { [weak self] rider in
                guard let self, let scene = self.canvas?.scene as? RideScene,
                    !scene.entryHeld, !scene.awaitingAdvance
                else { return }
                self.cabin?.pan(to: rider, in: scene.bus, reduced: self.reduced)
            }
            view.addSubview(button)
        }
        cabin.signs.markerUpdate = { [weak self] markers, frame, reduced in
            self?.update(markers, play: frame, reduced: reduced)
        }
    }

    func remove() {
        cabin?.signs.markerUpdate = nil
        // BEGIN S-I ALTERNATIVES
        #if SW_I_B
            canvas?.viewWithTag(6365087)?.removeFromSuperview()
        #endif
        // END S-I ALTERNATIVES
        for button in buttons { button.removeFromSuperview() }
        cabin = nil
        canvas = nil
        last = []
        priorFrame = .zero
    }

    private func update(_ markers: [OffscreenMarker], play: CGRect, reduced: Bool) {
        self.reduced = reduced
        guard last != markers || priorFrame != play else { return }
        last = markers
        priorFrame = play
        for button in buttons {
            guard let marker = markers.first(where: { $0.rider == button.rider }) else {
                button.isHidden = true
                continue
            }
            let box = marker.gutter.box
            button.frame = CGRect(
                x: play.minX + CGFloat(box.x), y: play.minY + CGFloat(box.y),
                width: CGFloat(box.width), height: CGFloat(box.height))
            button.direction = marker.direction
            button.isHidden = false
        }
        // BEGIN S-I ALTERNATIVES
        #if SW_I_B
            canvas?.viewWithTag(6365087)?.removeFromSuperview()
            if markers.count > 1 && (markers.first?.gutter.box.y ?? 0) < 0, let canvas {
                let folded = visible
                for member in folded { member.isHidden = true }
                let button = UIButton(type: .system)
                button.tag = 6365087
                button.setImage(UIImage(systemName: "person.3.fill"), for: .normal)
                button.frame = CGRect(x: play.midX - 22, y: play.minY - 52, width: 44, height: 44)
                button.accessibilityLabel = "Show unhappy riders"
                button.addAction(
                    UIAction { [weak button] _ in
                        button?.removeFromSuperview()
                        for member in folded { member.isHidden = false }
                    }, for: .touchUpInside)
                canvas.addSubview(button)
            }
        #elseif SW_I_C
            if let first = markers.first, first.gutter.box.y < 0, let cabin, cabin.zoom > 1 {
                cabin.pinch(scale: 1 / cabin.zoom, at: CGPoint(x: play.midX, y: play.midY), began: true)
            }
        #endif
        // END S-I ALTERNATIVES
        canvas?.accessibilityElements = nil
    }
}

private final class RiderMarkerControl: UIControl {
    let rider: Species
    private let face: UIImage
    private let badge = RuleArt.badge(.violated, preview: false)
    var showSeat: ((Species) -> Void)?
    var direction = OffscreenMarker.Direction.above {
        didSet { setNeedsDisplay() }
    }

    init(_ rider: Species) {
        self.rider = rider
        self.face = RuleArt.portrait(rider)
        super.init(frame: .zero)
        isOpaque = false
        contentMode = .redraw
        isAccessibilityElement = true
        accessibilityIdentifier = "rider.marker.\(rider.rawValue)"
        accessibilityLabel = rider.riderName + " is unhappy and out of view"
        accessibilityTraits = .button
        accessibilityHint = "Centers this rider in the room."
        addTarget(self, action: #selector(reveal), for: .touchUpInside)
    }

    required init?(coder: NSCoder) { nil }
    @objc private func reveal() { showSeat?(rider) }
    override func accessibilityActivate() -> Bool {
        reveal()
        return true
    }

    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext() else { return }
        let d = min(36, bounds.width)
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        let frame = CGRect(x: center.x - d / 2, y: center.y - d / 2, width: d, height: d)
        context.saveGState()
        context.translateBy(x: center.x, y: center.y)
        switch direction {
        case .above: break
        case .below: context.rotate(by: .pi)
        case .left: context.rotate(by: -.pi / 2)
        case .right: context.rotate(by: .pi / 2)
        }
        context.setFillColor(Art.ivory.cgColor)
        context.fillEllipse(in: CGRect(x: -d * 0.47, y: -d * 0.47, width: d * 0.94, height: d * 0.94))
        context.move(to: CGPoint(x: -d * 0.26, y: -d * 0.32))
        context.addLine(to: CGPoint(x: 0, y: -d * 0.5))
        context.addLine(to: CGPoint(x: d * 0.26, y: -d * 0.32))
        context.setFillColor(Art.coral.cgColor)
        context.fillPath()
        context.restoreGState()
        face.draw(in: frame.insetBy(dx: d * 0.11, dy: d * 0.11))
        let side = max(10, d * 0.42)
        badge.draw(in: CGRect(x: frame.maxX - side, y: frame.maxY - side, width: side, height: side))
    }
}
