import ExpoModulesCore
import WatchConnectivity

func spikeLog(_ line: String) {
  let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("kmspike.log")
  let text = "\(Date().timeIntervalSince1970) \(line)\n"
  if let h = try? FileHandle(forWritingTo: url) { h.seekToEndOfFile(); h.write(text.data(using: .utf8)!); try? h.close() }
  else { try? text.write(to: url, atomically: true, encoding: .utf8) }
}

public class WatchLinkAppDelegateSubscriber: ExpoAppDelegateSubscriber, WCSessionDelegate {
  public func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
    spikeLog("PHONE launch supported=\(WCSession.isSupported())")
    if WCSession.isSupported() {
      WCSession.default.delegate = self
      WCSession.default.activate()
    }
    return true
  }
  public func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) {
    spikeLog("PHONE activated state=\(state.rawValue) paired=\(session.isPaired) watchAppInstalled=\(session.isWatchAppInstalled) reachable=\(session.isReachable) err=\(String(describing: error))")
    spikeLog("PHONE receivedContext=\(session.receivedApplicationContext)")
    do {
      try session.updateApplicationContext(["from": "phone", "t": Date().timeIntervalSince1970])
      spikeLog("PHONE updateApplicationContext ok")
    } catch { spikeLog("PHONE updateApplicationContext error \(error)") }
    session.transferUserInfo(["from": "phone-userinfo", "t": Date().timeIntervalSince1970])
  }
  public func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
    spikeLog("PHONE didReceiveApplicationContext \(applicationContext)")
  }
  public func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
    spikeLog("PHONE didReceiveUserInfo \(userInfo)")
  }
  public func sessionDidBecomeInactive(_ session: WCSession) {}
  public func sessionDidDeactivate(_ session: WCSession) { session.activate() }
}
