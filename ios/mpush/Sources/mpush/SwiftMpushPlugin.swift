import Flutter
import UIKit
import UserNotifications

// NOTE: this class deliberately conforms ONLY to FlutterPlugin. The UIScene
// lifecycle is handled by the internal `MpushSceneDelegate` below. Conforming
// the (public, @objc) plugin class to the Swift-only `FlutterSceneLifeCycleDelegate`
// makes its generated ObjC header (imported by the app's ObjC
// GeneratedPluginRegistrant) clash across interdependent Swift plugin modules.
public class SwiftMpushPlugin: NSObject, FlutterPlugin {
    private static var staticChannel: FlutterMethodChannel?
    var launchNotification: [String: Any]?
    private var sceneDelegate: MpushSceneDelegate?

    public static var appGroupIdentifier: String?

    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(name: "mpush", binaryMessenger: registrar.messenger())
        let instance = SwiftMpushPlugin()
        registrar.addMethodCallDelegate(instance, channel: channel)
        registrar.addApplicationDelegate(instance)
        let sceneDelegate = MpushSceneDelegate(plugin: instance)
        instance.sceneDelegate = sceneDelegate
        registrar.addSceneDelegate(sceneDelegate)
        staticChannel = channel
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        if call.method == "configure" {
            result(nil)
        }
        if call.method == "requestToken" {
            self.requestToken(result)
        } else if call.method == "launchNotification" {
            result(launchNotification)
        } else if call.method == "add_custom_replacements" {
            addCustomReplacements(call, result)
        } else if (call.method == "remove_custom_replacements") {
            removeCustomReplacements(result)
        } else if (call.method == "get_custom_replacements") {
            getCustomReplacements(result)
        } else if call.method == "current_token" {
            // APNs only issues the token through registration, see requestToken
            result(nil)
        } else if (call.method == "get_notification_permission_status") {
            getNotificationPermissionStatus(result)
        }
    }

    func requestToken(_ result: @escaping FlutterResult) {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { (granted, _) in
            guard granted else { return }
            UNUserNotificationCenter.current().getNotificationSettings { (settings) in
                guard settings.authorizationStatus == .authorized else { return }
                DispatchQueue.main.async {
                    UIApplication.shared.registerForRemoteNotifications()
                    result(true)
                }
            }
        }
    }

    //MARK: - Application delegate

    public func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [AnyHashable : Any] = [:]) -> Bool {
        UIApplication.shared.applicationIconBadgeNumber = 0
        if let userInfo = launchOptions[UIApplication.LaunchOptionsKey.remoteNotification] as? [String: AnyHashable] {
            launchNotification = userInfo
        }
        return true
    }

    public func applicationWillEnterForeground(_ application: UIApplication) {
        UIApplication.shared.applicationIconBadgeNumber = 0
    }

    public func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        if let channel = SwiftMpushPlugin.staticChannel {
            let deviceTokenParts = deviceToken.map { data -> String in
                return String(format: "%02.2hhx", data)
            }

            let token = deviceTokenParts.joined()
            channel.invokeMethod("onToken", arguments: token, result: {(r:Any?) -> () in })
        }
    }

    //MARK: - User Notification Center Delegate

    public func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        if let channel = SwiftMpushPlugin.staticChannel,
           let userInfo = notification.request.content.userInfo as? [String: AnyHashable] {
            channel.invokeMethod("pushArrived", arguments: userInfo)
        }
        completionHandler(.alert)
    }

    public func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        if let channel = SwiftMpushPlugin.staticChannel,
           let userInfo = response.notification.request.content.userInfo as? [String: AnyHashable] {
            UIApplication.shared.applicationIconBadgeNumber = 0
            channel.invokeMethod("pushTapped", arguments: userInfo)
        }
        completionHandler()
    }

    // MARK: Custom replacements

    private let customDatakey = "com.mumble.mpush.customData"

    func addCustomReplacements(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
        guard let appGroupIdentifier = SwiftMpushPlugin.appGroupIdentifier else {
            result(FlutterError(code: "App group identifier not set",
                                message: "App group identifier not set",
                                details: nil))
            return
        }

        guard let customData = call.arguments as? [String: String] else {
            result(FlutterError(code: "Custom data not set",
                                message: "Custom data not set",
                                details: nil))
            return
        }

        UserDefaults(suiteName: appGroupIdentifier)?.set(customData, forKey: customDatakey)
        result(nil)
    }

    func removeCustomReplacements(_ result: @escaping FlutterResult) {
        guard let appGroupIdentifier = SwiftMpushPlugin.appGroupIdentifier else {
            result(FlutterError(code: "App group identifier not set",
                                message: "App group identifier not set",
                                details: nil))
            return
        }
        UserDefaults(suiteName: appGroupIdentifier)?.removeObject(forKey: customDatakey)
        result(nil)
    }

    func getCustomReplacements(_ result: @escaping FlutterResult) {
        guard let appGroupIdentifier = SwiftMpushPlugin.appGroupIdentifier else {
            result(FlutterError(code: "App group identifier not set",
                                message: "App group identifier not set",
                                details: nil))
            return
        }
        if let customData = UserDefaults(suiteName: appGroupIdentifier)?.object(forKey: customDatakey) as? [String: String] {
            result(customData)
        } else {
            result(nil)
        }
    }

    func getNotificationPermissionStatus(_ result: @escaping FlutterResult) {
        UNUserNotificationCenter.current().getNotificationSettings { (settings) in
            switch settings.authorizationStatus {
            case .notDetermined:
                result("undefined")
            case .denied:
                result("denied")
            case .authorized:
                result("granted")
            case .provisional:
                result("provisional")
            case .ephemeral:
                result("ephemeral")
            @unknown default:
                result("undefined")
            }
        }
    }
}

/// Handles the UIScene lifecycle for MPush. Kept internal (not the registered
/// plugin class) so its `FlutterSceneLifeCycleDelegate` conformance is never
/// exposed through the app's ObjC GeneratedPluginRegistrant.
final class MpushSceneDelegate: NSObject, FlutterSceneLifeCycleDelegate {
    private weak var plugin: SwiftMpushPlugin?

    init(plugin: SwiftMpushPlugin) {
        self.plugin = plugin
    }

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions?) -> Bool {
        UIApplication.shared.applicationIconBadgeNumber = 0
        if let notificationResponse = connectionOptions?.notificationResponse,
           let userInfo = notificationResponse.notification.request.content.userInfo as? [String: AnyHashable] {
            plugin?.launchNotification = userInfo
        }
        return true
    }

    func sceneWillEnterForeground(_ scene: UIScene) {
        UIApplication.shared.applicationIconBadgeNumber = 0
    }
}
