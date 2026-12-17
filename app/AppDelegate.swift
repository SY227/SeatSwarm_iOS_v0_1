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
        #if DEBUG && targetEnvironment(simulator)
            // Only the XCTest app shell is passive. Real ticket controllers
            // still use -store. A second listener here would consume updates
            // before the case owns its local storefront and test history.
            let process = ProcessInfo.processInfo
            let hosted =
                process.environment["XCTestConfigurationFilePath"] != nil
                || process.environment["XCTestBundlePath"] != nil || NSClassFromString("XCTestCase") != nil
            if hosted && process.arguments.contains("-store") {
                self.window = window
                window.rootViewController = UIViewController()
                window.makeKeyAndVisible()
                return
            }
        #endif
        let controller = RideController()
        self.window = window
        self.controller = controller
        #if DEBUG
            if controller.frameAudit.enabled && ProcessInfo.processInfo.arguments.contains("-qaSE") {
                window.rootViewController = SEFrameHost(ride: controller)
            } else {
                window.rootViewController = controller
            }
        #else
            window.rootViewController = controller
        #endif
        window.makeKeyAndVisible()
    }
    func sceneDidBecomeActive(_ scene: UIScene) { controller?.setRunning(true) }
    func sceneWillResignActive(_ scene: UIScene) { controller?.checkpoint(); controller?.setRunning(false) }
    func sceneDidDisconnect(_ scene: UIScene) { controller?.checkpoint() }
    func sceneDidEnterBackground(_ scene: UIScene) { controller?.checkpoint() }
}
