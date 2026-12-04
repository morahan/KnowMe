import ExpoModulesCore
import WatchConnectivity
import os

/// Sizes and outcomes only. A document's contents are never logged.
private let log = Logger(subsystem: "com.freiolabs.knowme", category: "watchlink")

/// The phone's end of the watch link. Each side keeps one JSON document as its
/// application context, so the latest one waits for whichever side opens next.
/// This file moves strings. What may be in them is decided in src/features/watch-link.
final class WatchLinkSession: NSObject, WCSessionDelegate {
  static let shared = WatchLinkSession()
  private static let key = "doc"

  /// Called when the watch's document may have changed. May run on any thread.
  var onWatchDoc: (() -> Void)?

  private var ready: Bool {
    WCSession.isSupported() && WCSession.default.activationState == .activated
  }

  /// Off the main thread, so reaching for the watch never holds up the first screen.
  func start() {
    DispatchQueue.global(qos: .utility).async {
      guard WCSession.isSupported() else { return }
      WCSession.default.delegate = self
      WCSession.default.activate()
    }
  }

  var watchDoc: String? {
    ready ? WCSession.default.receivedApplicationContext[Self.key] as? String : nil
  }

  func publish(_ doc: String) throws {
    guard ready else { throw WatchLinkNotReady() }
    do {
      try WCSession.default.updateApplicationContext([Self.key: doc])
      log.notice("published \(doc.utf8.count, privacy: .public) bytes")
    } catch {
      log.error("publish of \(doc.utf8.count, privacy: .public) bytes failed: \(error.localizedDescription, privacy: .public)")
      throw error
    }
  }

  func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
    onWatchDoc?()
  }

  func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
    onWatchDoc?()
  }

  func sessionWatchStateDidChange(_ session: WCSession) {
    onWatchDoc?()
  }

  func sessionDidBecomeInactive(_ session: WCSession) {}

  // A person who switches watches gets a new session.
  func sessionDidDeactivate(_ session: WCSession) {
    session.activate()
  }
}

final class WatchLinkNotReady: Exception {
  override var reason: String { "The watch link is not ready yet." }
}

/// Starts the session at launch, before any screen, so a document the watch left is there to read.
public class WatchLinkAppDelegateSubscriber: ExpoAppDelegateSubscriber {
  public func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
    WatchLinkSession.shared.start()
    return true
  }
}
