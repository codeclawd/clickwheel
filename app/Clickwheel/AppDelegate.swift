import UIKit

@UIApplicationMain
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(_ app: UIApplication, didFinishLaunchingWithOptions opts: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        Credentials.importProvisionFile()
        Credentials.apply()
        _ = Player.shared  // audio session + lock-screen commands before any UI
        app.beginReceivingRemoteControlEvents()
        #if CW_REMOTE
        DebugRemote.install()
        #endif

        let w = UIWindow(frame: UIScreen.main.bounds)
        w.backgroundColor = .black
        w.overrideUserInterfaceStyle = .dark
        let root = Root()
        w.rootViewController = root
        w.makeKeyAndVisible()
        window = w
        if Credentials.token == nil { root.select(2); root.currentStack.pushViewController(ServerPage(), animated: false) }
        return true
    }

    /// A provision file copied in while the app runs takes effect on the next foreground.
    func applicationWillEnterForeground(_ app: UIApplication) {
        if Credentials.importProvisionFile() { Credentials.apply() }
    }
}
