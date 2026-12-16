import Flutter
import UIKit
import GoogleMaps

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    if let rawKey = Bundle.main.object(forInfoDictionaryKey: "GMSApiKey") as? String {
      let gmsKey = rawKey.trimmingCharacters(in: .whitespacesAndNewlines)
      if !gmsKey.isEmpty && !gmsKey.hasPrefix("$(") {
        GMSServices.provideAPIKey(gmsKey)
      } else {
        #if DEBUG
        print("[BeepGo] GMSApiKey is missing or empty in Secrets.xcconfig; Google Maps SDK not initialized.")
        #endif
      }
    } else {
      #if DEBUG
      print("[BeepGo] GMSApiKey not found in Info.plist; Google Maps SDK not initialized.")
      #endif
    }
    GeneratedPluginRegistrant.register(with: self)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
