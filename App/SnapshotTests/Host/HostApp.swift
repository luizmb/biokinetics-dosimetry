import UIKit

/// A blank app for the snapshot tests to run in. Glass, materials and sheets are only drawn in a real window, and
/// a window needs an app. It isn't the real one: that would load this simulator's documents behind the tests.
@main
final class HostApp: UIResponder, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        configurationForConnecting connectingSceneSession: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
    }
}
