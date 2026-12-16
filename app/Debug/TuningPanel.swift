import SpriteKit
import UIKit

extension RideScene {
    // Check the live scene graph as well as the static boundary lint.
    func hasNoOverlay() -> Bool {
        func check(_ node: SKNode) -> Bool {
            !(node is SKLabelNode) && node.children.allSatisfy { check($0) }
        }
        return check(self) && view?.showsFPS == false && view?.showsNodeCount == false
    }
}

#if DEBUG
    extension RideController {
        func installLab() {
            guard ProcessInfo.processInfo.arguments.contains("-tools") else { return }
            let hold = UILongPressGestureRecognizer(target: self, action: #selector(showLab(_:)))
            hold.numberOfTouchesRequired = 3
            hold.minimumPressDuration = 0.85
            view.addGestureRecognizer(hold)
        }
        @objc private func showLab(_ hold: UILongPressGestureRecognizer) {
            guard hold.state == .began, presentedViewController == nil else { return }
            game.sound.pause()
            settingsOpen = true
            game.running(false)
            (view as? SKView)?.isPaused = true
            let s = game.bus
            let title = "Ride lab · paused"
            let info =
                "Seed \(s.seed)   Tick \(s.tick)\nConfirm \(s.tuning.confirmTicks)   Cancel \(s.tuning.cancelTicks)   Buffer \(s.tuning.bufferTicks)\nMoves \(s.metrics.committed)   Guard rejections \(s.metrics.guardRejected)"
            let sheet = UIAlertController(title: title, message: info, preferredStyle: .alert)
            func choice(_ title: String, _ work: @escaping () -> Void) {
                sheet.addAction(
                    UIAlertAction(title: title, style: .default) { [weak self] _ in
                        work(); self?.resumeLab()
                    })
            }
            choice(s.commitGuard ? "Restart without guard" : "Restart with guard") { [weak self] in
                self?.game.reset(seed: s.seed, tuning: s.tuning, guarded: !s.commitGuard)
            }
            choice("Restart with shorter grace") { [weak self] in
                if let t = try? Tuning(
                    bufferTicks: Ride.bufferTicks, confirmTicks: Ride.confirmTicks - 5,
                    cancelTicks: Ride.cancelTicks - 6, seatGraceTicks: Ride.seatGraceTicks,
                    animTicks: Ride.animTicks - 6)
                {
                    self?.game.reset(seed: s.seed, tuning: t, guarded: s.commitGuard)
                }
            }
            choice("Restart with defaults") { [weak self] in self?.game.reset(seed: 227) }
            choice("Play reference ride") { [weak self] in self?.game.watchDemo() }
            if (try? RideLog.latest()) != nil {
                choice("Replay last completed ride") { [weak self] in self?.game.watchLast() }
            }
            choice("Save trace and continue") { [weak self] in self?.game.saveProgress() }
            sheet.addAction(
                UIAlertAction(title: "Resume", style: .cancel) { [weak self] _ in self?.resumeLab() })
            present(sheet, animated: true)
        }
    }
#endif
