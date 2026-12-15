import UIKit
import SpriteKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(
        _ application: UIApplication, configurationForConnecting session: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        let config = UISceneConfiguration(name: "Ride", sessionRole: session.role)
        config.delegateClass = WindowDelegate.self
        return config
    }
}

final class WindowDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    private var controller: RideController?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: scene)
        let controller = RideController()
        self.window = window
        self.controller = controller
        window.rootViewController = controller
        window.makeKeyAndVisible()
    }
    func sceneDidBecomeActive(_ scene: UIScene) { controller?.setRunning(true) }
    func sceneWillResignActive(_ scene: UIScene) { controller?.setRunning(false) }
    func sceneDidEnterBackground(_ scene: UIScene) { controller?.game.saveProgress() }
}

final class RideController: UIViewController {
    let game = RideScene(size: CGSize(width: 844, height: 390))
    private var active = true
    var settingsOpen = false
    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .landscape }

    override func loadView() {
        let canvas = SKView(frame: .zero)
        canvas.backgroundColor = UIColor(red: 0.25, green: 0.16, blue: 0.13, alpha: 1)
        canvas.preferredFramesPerSecond = Ride.hz
        canvas.ignoresSiblingOrder = true
        canvas.isMultipleTouchEnabled = true
        canvas.showsFPS = false
        canvas.showsNodeCount = false
        view = canvas
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        game.scaleMode = .resizeFill
        let undo = UITapGestureRecognizer(target: self, action: #selector(undoRide))
        undo.numberOfTouchesRequired = 2
        view.addGestureRecognizer(undo)
        #if DEBUG
            installLab()
        #endif
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard let canvas = view as? SKView, canvas.bounds.width > 0, canvas.bounds.height > 0,
            canvas.scene == nil
        else { return }
        game.size = canvas.bounds.size
        canvas.presentScene(game)
        setRunning(active)
        if ProcessInfo.processInfo.arguments.contains("-qaReplay") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { [weak self] in
                guard let self else { return }
                let clean = self.game.hasNoOverlay() && self.game.cabin.ready
                RideLog.runQA(clean: clean)
            }
        }
    }
    @objc private func undoRide() { game.undo() }
    func setRunning(_ active: Bool) {
        self.active = active
        let playing = active && !settingsOpen
        (viewIfLoaded as? SKView)?.isPaused = !playing
        game.running(playing)
    }
    func resumeLab() {
        settingsOpen = false
        setRunning(active)
    }
}
