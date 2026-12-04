import Foundation
import WatchConnectivity
import os

/// Sizes and outcomes only. A document's contents are never logged.
private let log = Logger(subsystem: "com.freiolabs.knowme.watchkitapp", category: "watchlink")

/// The watch's end of the link. Each side keeps one JSON document as its
/// application context, so the latest one waits for whichever side opens next.
final class PhoneLink: NSObject, WCSessionDelegate {
  private static let key = "doc"
  /// WatchConnectivity does not resend a context equal to the last one, so a phone app that was
  /// deleted and installed again would never hear from this watch. A stamp per launch makes the
  /// first send of each launch new, and every repeat within it still costs nothing.
  private let launch = Date().timeIntervalSince1970

  /// Both run on the main actor.
  var onPhoneDoc: (@MainActor (PhoneDoc) -> Void)?
  var onPhoneApp: (@MainActor (Bool) -> Void)?

  /// A document that could not be sent yet. Only touched on the main actor.
  private var waiting: WatchDoc?

  private var ready: Bool { WCSession.default.activationState == .activated }

  func start() {
    guard WCSession.isSupported() else { return }
    WCSession.default.delegate = self
    WCSession.default.activate()
  }

  /// The phone's latest document, if it has left one.
  var latest: PhoneDoc? {
    ready ? Self.decode(WCSession.default.receivedApplicationContext) : nil
  }

  @MainActor
  func publish(_ doc: WatchDoc) {
    waiting = doc
    guard ready else { return }
    let encoder = JSONEncoder()
    // The same document is the same text, so sending it again costs nothing.
    encoder.outputFormatting = .sortedKeys
    guard let data = try? encoder.encode(doc), let text = String(data: data, encoding: .utf8) else { return }
    do {
      try WCSession.default.updateApplicationContext([Self.key: text, "launch": launch])
      waiting = nil
      log.notice("published \(text.utf8.count, privacy: .public) bytes")
    } catch {
      // Kept in `waiting`; the next session event tries again.
      log.error("publish of \(text.utf8.count, privacy: .public) bytes failed: \(error.localizedDescription, privacy: .public)")
    }
  }

  private static func decode(_ context: [String: Any]) -> PhoneDoc? {
    guard let text = context[key] as? String, let doc = try? JSONDecoder().decode(PhoneDoc.self, from: Data(text.utf8)), doc.v == 1 else { return nil }
    return doc
  }

  private func refresh(_ session: WCSession) {
    let installed = session.isCompanionAppInstalled
    let doc = Self.decode(session.receivedApplicationContext)
    Task { @MainActor in
      onPhoneApp?(installed)
      if let waiting { publish(waiting) }
      if let doc { onPhoneDoc?(doc) }
    }
  }

  func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
    refresh(session)
  }

  func sessionCompanionAppInstalledDidChange(_ session: WCSession) {
    refresh(session)
  }

  func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
    refresh(session)
  }
}
