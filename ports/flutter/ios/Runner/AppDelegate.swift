import Flutter
import UIKit
import UniformTypeIdentifiers

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate, UIDocumentPickerDelegate {
  private static let channelName = "com.stammvm.stammvm_mobile/platform"
  private var pendingDirectoryResult: FlutterResult?
  private var activeSecurityScopedURLs: [URL] = []

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let channel = FlutterMethodChannel(
      name: AppDelegate.channelName,
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { return }
      switch call.method {
      case "pickDirectory":
        self.presentFolderPicker(result: result)
      case "getDefaultGamesDirectory":
        result(self.defaultGamesDirectoryPath())
      case "getConfigFilePath":
        result(self.defaultConfigFilePath())
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func presentFolderPicker(result: @escaping FlutterResult) {
    if pendingDirectoryResult != nil {
      result(FlutterError(code: "BUSY", message: "Folder picker already active", details: nil))
      return
    }
    guard let rootVC = topViewController() else {
      result(FlutterError(code: "NO_VIEW_CONTROLLER", message: "No root view controller available", details: nil))
      return
    }
    pendingDirectoryResult = result
    let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.folder], asCopy: false)
    picker.delegate = self
    picker.allowsMultipleSelection = false
    rootVC.present(picker, animated: true)
  }

  private func topViewController() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let keyWindow = scenes.flatMap { $0.windows }.first { $0.isKeyWindow }
    var top = keyWindow?.rootViewController
    while let presented = top?.presentedViewController {
      top = presented
    }
    return top
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    let callback = pendingDirectoryResult
    pendingDirectoryResult = nil
    guard let url = urls.first else {
      callback?(nil)
      return
    }
    if url.startAccessingSecurityScopedResource() {
      activeSecurityScopedURLs.append(url)
    }
    callback?(url.path)
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    let callback = pendingDirectoryResult
    pendingDirectoryResult = nil
    callback?(nil)
  }

  private func defaultGamesDirectoryPath() -> String {
    let fm = FileManager.default
    let docs = fm.urls(for: .documentDirectory, in: .userDomainMask).first
      ?? URL(fileURLWithPath: NSTemporaryDirectory())
    let gamesDir = docs.appendingPathComponent("games", isDirectory: true)
    try? fm.createDirectory(at: gamesDir, withIntermediateDirectories: true)
    return gamesDir.path
  }

  private func defaultConfigFilePath() -> String {
    let fm = FileManager.default
    let appSupport = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
      ?? URL(fileURLWithPath: NSTemporaryDirectory())
    let stammDir = appSupport.appendingPathComponent("StammVM", isDirectory: true)
    try? fm.createDirectory(at: stammDir, withIntermediateDirectories: true)
    return stammDir.appendingPathComponent("stammvm.ini").path
  }
}
