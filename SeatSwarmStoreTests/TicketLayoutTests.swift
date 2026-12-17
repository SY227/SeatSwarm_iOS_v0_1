import UIKit
import XCTest
@testable import SeatSwarm

/// Render the actual card with device-sized containers and UIKit Dynamic Type.
final class TicketLayoutTests: XCTestCase {
    @MainActor
    func testTicketFrames() async throws {
        let names: [(String, CGFloat, CGFloat)] = [("iPhone", 874, 402), ("SE", 667, 375), ("iPad", 1376, 1032)]
        let bundle = Bundle(for: TicketLayoutTests.self)
        let url = try XCTUnwrap(bundle.url(forResource: "Journey", withExtension: "storekit"))
        let configuration = try JSONSerialization.jsonObject(with: Data(contentsOf: url))
        let products = try XCTUnwrap((configuration as? [String: Any])?["products"] as? [[String: Any]])
        let fixture = try XCTUnwrap(products.first?["displayPrice"] as? String)
        let currency = NumberFormatter()
        currency.locale = Locale(identifier: "en_US")
        currency.numberStyle = .currency
        let price = try XCTUnwrap(currency.string(from: NSDecimalNumber(string: fixture)))
        for (name, width, height) in names {
            for category in [UIContentSizeCategory.large, .accessibilityExtraExtraExtraLarge] {
                try check(name, CGSize(width: width, height: height), category, price)
            }
        }
    }

    @MainActor
    private func check(
        _ device: String, _ size: CGSize, _ category: UIContentSizeCategory, _ price: String
    ) throws {
        let host = UIViewController()
        let scene = UIViewController()
        host.view.frame = CGRect(origin: .zero, size: size)
        host.addChild(scene)
        scene.view.frame = host.view.bounds
        host.view.addSubview(scene.view)
        scene.didMove(toParent: host)
        let card = RideCard(frame: scene.view.bounds)
        if #available(iOS 17.0, *) {
            card.traitOverrides.preferredContentSizeCategory = category
        } else {
            let traits = UITraitCollection(preferredContentSizeCategory: category)
            host.setOverrideTraitCollection(traits, forChild: scene)
        }
        scene.view.backgroundColor = RideCard.ink
        scene.view.addSubview(card)
        var calls = [String]()
        card.installTicket(
            price: nil, buy: { calls.append("buy") },
            restore: { calls.append("restore") }, back: { calls.append("back") })
        if #available(iOS 17.0, *) { card.updateTraitsIfNeeded() }
        card.layoutIfNeeded()
        let view = try XCTUnwrap(card.panel.subviews.compactMap { $0 as? JourneyTicket }.first)
        let scroll = try XCTUnwrap(view.subviews.compactMap { $0 as? UIScrollView }.first)
        let controls = scroll.subviews.compactMap { $0 as? UIButton }
        XCTAssertEqual(controls.count, 3)
        XCTAssertEqual(controls.first?.accessibilityLabel, "Unlock full journey")
        XCTAssertEqual(view.traitCollection.preferredContentSizeCategory, category)
        card.updateTicketPrice(price)
        card.layoutIfNeeded()
        view.layoutIfNeeded()
        XCTAssertTrue(card.accessibilityViewIsModal)
        XCTAssertTrue(card.bounds.contains(card.panel.frame))
        XCTAssertTrue(view.bounds.contains(scroll.frame))
        let art = view.subviews.compactMap { $0 as? UIImageView }
        XCTAssertEqual(art.count, 2)
        XCTAssertTrue(art.allSatisfy { $0.image != nil })
        XCTAssertEqual(controls.map(\.accessibilityIdentifier), ["journey.buy", "journey.restore", "journey.back"])
        XCTAssertEqual(controls.map(\.accessibilityLabel), ["Unlock for " + price, "Restore purchases", "Back to map"])
        let isLarge = category.isAccessibilityCategory
        XCTAssertEqual(scroll.isScrollEnabled, scroll.contentSize.height > scroll.bounds.height)
        if !isLarge { XCTAssertFalse(scroll.isScrollEnabled) }
        if isLarge && device != "iPad" { XCTAssertTrue(scroll.isScrollEnabled) }
        let full = CGRect(origin: .zero, size: scroll.contentSize)
        var buttons = [[String: Any]]()
        var end = CGFloat.zero
        for control in controls {
            let box = control.frame
            XCTAssertTrue(full.contains(box))
            XCTAssertGreaterThanOrEqual(box.height, 44)
            XCTAssertGreaterThanOrEqual(box.minY, end)
            end = box.maxY
            XCTAssertTrue(control.accessibilityTraits.contains(.button))
            XCTAssertTrue(control.isAccessibilityElement)
            let text = try XCTUnwrap(control.subviews.compactMap { $0 as? UILabel }.first {
                $0.text == control.accessibilityLabel
            })
            let required = text.sizeThatFits(CGSize(width: text.bounds.width, height: .greatestFiniteMagnitude))
            XCTAssertGreaterThanOrEqual(text.bounds.height + 1, required.height)
            XCTAssertGreaterThanOrEqual(text.bounds.width + 1, required.width)
            let position = min(max(0, box.midY - scroll.bounds.height / 2),
                               max(0, scroll.contentSize.height - scroll.bounds.height))
            scroll.setContentOffset(CGPoint(x: 0, y: position), animated: false)
            let visible = scroll.bounds.insetBy(dx: -1, dy: -1).contains(box)
            XCTAssertTrue(visible)
            let point = control.convert(CGPoint(x: control.bounds.midX, y: control.bounds.midY), to: card)
            XCTAssertTrue(card.hitTest(point, with: nil) === control)
            buttons.append([
                "id": control.accessibilityIdentifier ?? "", "label": control.accessibilityLabel ?? "",
                "traitsButton": control.accessibilityTraits.contains(.button), "frame": coordinates(box),
                "reachable": visible,
            ])
        }
        for label in scroll.subviews.compactMap({ $0 as? UILabel }) {
            XCTAssertTrue(full.contains(label.frame))
            XCTAssertGreaterThanOrEqual(label.bounds.height + 1, label.sizeThatFits(label.bounds.size).height)
        }
        scroll.setContentOffset(.zero, animated: false)
        let key = isLarge ? "AXXXL" : "large"
        let summary: [String: Any] = [
            "device": device, "category": key, "width": size.width, "height": size.height,
            "panel": coordinates(card.panel.frame), "viewport": coordinates(scroll.convert(scroll.bounds, to: card)),
            "contentHeight": scroll.contentSize.height, "buttons": buttons, "modal": card.accessibilityViewIsModal,
            "priceLoaded": controls.first?.accessibilityLabel == "Unlock for " + price,
            "scrollEnabled": scroll.isScrollEnabled,
        ]
        // Unified logging may put an Apple timestamp immediately after stdout.
        let payload = try JSONSerialization.data(withJSONObject: summary, options: .sortedKeys).base64EncodedString()
        print("TicketFrame [\(payload.utf8.count):\(payload)]")
        if !isLarge {
            let format = UIGraphicsImageRendererFormat()
            format.scale = min(1, 850 / size.width)
            format.opaque = true
            let rgb = UIGraphicsImageRenderer(size: size, format: format).image { c in
                scene.view.layer.render(in: c.cgContext)
            }
            let data = try XCTUnwrap(rgb.jpegData(compressionQuality: 0.78))
            let encoded = Array(data.base64EncodedString().utf8)
            let chunk = 5800
            let count = (encoded.count + chunk - 1) / chunk
            for i in 0..<count {
                let slice = encoded[(i * chunk)..<min(encoded.count, (i + 1) * chunk)]
                print("TicketJPG \(device) \(key) \(i + 1) \(count) " + String(decoding: slice, as: UTF8.self))
            }
        }
        for button in controls { button.sendActions(for: .touchUpInside) }
        XCTAssertEqual(calls, ["buy", "restore", "back"])
    }

    private func coordinates(_ rect: CGRect) -> [CGFloat] {
        [rect.minX, rect.minY, rect.width, rect.height]
    }
}
