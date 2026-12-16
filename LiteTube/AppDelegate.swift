import UIKit
import AVFoundation

@UIApplicationMain
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        configureAudioSession()

        let home = UINavigationController(rootViewController: HomeViewController())
        home.tabBarItem = UITabBarItem(
            title: "Khám phá",
            image: Theme.tabIcon(systemName: "play.rectangle.fill", fallbackGlyph: "▸"),
            tag: 0
        )
        Theme.configureNavigationBar(home)

        let shorts = UINavigationController(rootViewController: ShortsViewController())
        shorts.tabBarItem = UITabBarItem(
            title: "Shorts",
            image: Theme.tabIcon(systemName: "bolt.fill", fallbackGlyph: "⚡"),
            tag: 1
        )
        Theme.configureNavigationBar(shorts)

        let search = UINavigationController(rootViewController: SearchViewController())
        search.tabBarItem = UITabBarItem(
            title: "Tìm kiếm",
            image: Theme.tabIcon(systemName: "magnifyingglass", fallbackGlyph: "⌕"),
            tag: 2
        )
        Theme.configureNavigationBar(search)

        let library = UINavigationController(rootViewController: LibraryViewController())
        library.tabBarItem = UITabBarItem(
            title: "Thư viện",
            image: Theme.tabIcon(systemName: "bookmark.fill", fallbackGlyph: "★"),
            tag: 3
        )
        Theme.configureNavigationBar(library)

        let settings = UINavigationController(rootViewController: SettingsViewController())
        settings.tabBarItem = UITabBarItem(
            title: "Cài đặt",
            image: Theme.tabIcon(systemName: "gear", fallbackGlyph: "⚙"),
            tag: 4
        )
        Theme.configureNavigationBar(settings)

        let tabBar = UITabBarController()
        tabBar.viewControllers = [home, shorts, search, library, settings]
        Theme.configureTabBar(tabBar.tabBar)

        let window = UIWindow(frame: UIScreen.main.bounds)
        window.backgroundColor = Theme.background
        window.rootViewController = tabBar
        window.makeKeyAndVisible()
        self.window = window

        MiniPlayerManager.shared.attach(to: tabBar)

        return true
    }

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .moviePlayback, options: [])
            try session.setActive(true)
        } catch {
            // Audio session failure should not prevent launching the UI.
        }
    }
}
