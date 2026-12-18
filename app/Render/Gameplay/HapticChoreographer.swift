import UIKit

/// The three generators live as long as the scene. Silent sessions never
/// construct one, even during preparation.
@MainActor
final class RideHapticOutput: HapticOutput {
    private lazy var pickup = UIImpactFeedbackGenerator(style: .light)
    private lazy var cushion = UIImpactFeedbackGenerator(style: .soft)
    private lazy var seal = UIImpactFeedbackGenerator(style: .rigid)

    private func generator(_ event: HapticEvent) -> UIImpactFeedbackGenerator {
        switch event {
        case .lift, .hoverValid: return pickup
        case .land, .frownSoft: return cushion
        case .chainRipple, .stamp: return seal
        }
    }

    func prepare(_ event: HapticEvent) {
        generator(event).prepare()
    }

    func play(_ event: HapticEvent) {
        generator(event).impactOccurred(intensity: CGFloat(event.strength) / 100)
    }
}
