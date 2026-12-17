#if targetEnvironment(simulator)
    import UIKit
    import SpriteKit

    extension RideController {
        /// Only isolated simulator launches can run the comparison harness.
        func runNativeStudy(_ key: String, in documents: URL) {
            guard tour, game.isolated, let cafe = stages.first(where: { $0.venue == .cafe }) else { return }
            if key == "R" {
                guard let route = stages.first(where: { $0.venue == .concert && !State(stage: $0).happy })
                else { return }
                presentPage(.stage(route.id))
                afterProfileEntry { [weak self] in
                    guard let self else { return }
                    self.game.cabin.capture(zoom: 1.8)
                    self.game.qaFrame(nil)
                    let answer = self.game.qaFeedbackVariant()
                    RideLog.runQA(clean: self.game.hasNoOverlay() && self.game.cabin.ready)
                    try? answer.write(
                        to: documents.appendingPathComponent("Study.txt"), atomically: true, encoding: .utf8)
                }
                return
            }
            presentPage(.stage(cafe.id))
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
                guard let self else { return }
                let answer: String
                switch key {
                case "F", "K": answer = self.game.qaFeedbackVariant()
                case "G": answer = self.qaLanternVariant()
                case "H": answer = self.qaDailyVariant()
                case "I": answer = self.qaMarkerVariant()
                case "J": answer = self.qaStoryVariant()
                default: answer = "FAIL unknown study"
                }
                let file = documents.appendingPathComponent("Study.txt")
                try? answer.write(to: file, atomically: true, encoding: .utf8)
            }
        }
    }
#endif

#if DEBUG || targetEnvironment(simulator)
    /// Only the isolated effect audit needs a solved starting position.
    enum FeedbackFixture {
        static func path(_ room: State) -> [Move]? { Solver.path(room, depth: 4) }
    }
#endif
