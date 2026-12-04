import SwiftUI
import WatchConnectivity

func spikeLog(_ line: String) {
  let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("kmspike.log")
  let text = "\(Date().timeIntervalSince1970) \(line)\n"
  if let h = try? FileHandle(forWritingTo: url) { h.seekToEndOfFile(); h.write(text.data(using: .utf8)!); try? h.close() }
  else { try? text.write(to: url, atomically: true, encoding: .utf8) }
}

final class Link: NSObject, ObservableObject, WCSessionDelegate {
  @Published var lines: [String] = []
  func add(_ s: String) { spikeLog(s); DispatchQueue.main.async { self.lines.append(s) } }
  override init() {
    super.init()
    add("WATCH launch supported=\(WCSession.isSupported())")
    WCSession.default.delegate = self
    WCSession.default.activate()
  }
  func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) {
    add("WATCH activated state=\(state.rawValue) companionInstalled=\(session.isCompanionAppInstalled) reachable=\(session.isReachable) err=\(String(describing: error))")
    add("WATCH receivedContext=\(session.receivedApplicationContext)")
    do {
      try session.updateApplicationContext(["from": "watch", "t": Date().timeIntervalSince1970])
      add("WATCH updateApplicationContext ok")
    } catch { add("WATCH updateApplicationContext error \(error)") }
    session.transferUserInfo(["from": "watch-userinfo", "t": Date().timeIntervalSince1970])
  }
  func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
    add("WATCH didReceiveApplicationContext \(applicationContext)")
  }
  func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
    add("WATCH didReceiveUserInfo \(userInfo)")
  }
  func sessionReachabilityDidChange(_ session: WCSession) { add("WATCH reachable=\(session.isReachable)") }
}

@main
struct KnowMeWatchApp: App {
  @StateObject private var link = Link()
  var body: some Scene {
    WindowGroup {
      ScrollView { Text(link.lines.joined(separator: "\n")).font(.system(size: 10)) }
    }
  }
}
