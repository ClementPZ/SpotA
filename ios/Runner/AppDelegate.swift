import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Required by flutter_local_notifications so the daily reminder is also
    // displayed when the app happens to be open at 12:30.
    UNUserNotificationCenter.current().delegate = self as? UNUserNotificationCenterDelegate
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  // The channel lib/push.dart talks to. `register` asks iOS for an APNs token,
  // which arrives in the two callbacks below and goes back to Dart as `token`.
  private var pushChannel: FlutterMethodChannel?

  // A tapped server push, where it wants to land (`spota` in the payload, see
  // supabase/functions/notify). Held here until Dart takes it with `takeOpen`:
  // on a cold start Dart is not listening yet, so `open` is only a ping, and
  // the tap is handed over exactly once whichever of the two reads first.
  private var pendingOpen: [String: Any]?

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let channel = FlutterMethodChannel(
      name: "com.spota/push",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    channel.setMethodCallHandler { call, result in
      if call.method == "register" {
        DispatchQueue.main.async {
          UIApplication.shared.registerForRemoteNotifications()
        }
        result(nil)
      } else if call.method == "takeOpen" {
        result(self.pendingOpen)
        self.pendingOpen = nil
      } else if call.method == "authStatus" {
        // The notification permission as iOS holds it. flutter_local_notifications
        // only says on or off, and "never asked" and "refused" must be told apart:
        // the first can still show the system dialog, the second only leads to
        // Settings.
        UNUserNotificationCenter.current().getNotificationSettings { settings in
          let status: String
          switch settings.authorizationStatus {
          case .notDetermined: status = "notDetermined"
          case .denied: status = "denied"
          case .authorized: status = "authorized"
          case .provisional: status = "provisional"
          case .ephemeral: status = "ephemeral"
          @unknown default: status = "denied"
          }
          DispatchQueue.main.async { result(status) }
        }
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
    pushChannel = channel
  }

  override func application(
    _ application: UIApplication,
    didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
  ) {
    let token = deviceToken.map { String(format: "%02x", $0) }.joined()
    pushChannel?.invokeMethod("token", arguments: token)
    super.application(application, didRegisterForRemoteNotificationsWithDeviceToken: deviceToken)
  }

  override func application(
    _ application: UIApplication,
    didFailToRegisterForRemoteNotificationsWithError error: Error
  ) {
    pushChannel?.invokeMethod("error", arguments: error.localizedDescription)
    super.application(application, didFailToRegisterForRemoteNotificationsWithError: error)
  }

  // A tap on a notification. A server push carries `spota` and is ours, the
  // local dare is flutter_local_notifications' and goes to super, which hands
  // it to the plugin.
  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    let info = response.notification.request.content.userInfo
    guard let spota = info["spota"] as? [String: Any] else {
      super.userNotificationCenter(
        center, didReceive: response, withCompletionHandler: completionHandler)
      return
    }
    var open: [String: Any] = ["route": spota["route"] as? String ?? "today"]
    // What happened and who did it ride along since build 24, for the line
    // the dare shows when the gate holds the tap back.
    for key in ["spot_id", "kind", "actor", "emoji"] {
      if let value = spota[key] as? String { open[key] = value }
    }
    pendingOpen = open
    pushChannel?.invokeMethod("open", arguments: nil)
    completionHandler()
  }
}
