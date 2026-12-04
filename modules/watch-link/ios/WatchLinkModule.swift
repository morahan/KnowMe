import ExpoModulesCore

/// `WatchLink` as src/features/watch-link/native.ts describes it.
public class WatchLinkModule: Module {
  public func definition() -> ModuleDefinition {
    Name("WatchLink")

    Events("onWatchDoc")

    OnStartObserving {
      WatchLinkSession.shared.onWatchDoc = { [weak self] in
        self?.sendEvent("onWatchDoc", [:])
      }
    }

    OnStopObserving {
      WatchLinkSession.shared.onWatchDoc = nil
    }

    AsyncFunction("getWatchDoc") { () -> String? in
      WatchLinkSession.shared.watchDoc
    }

    AsyncFunction("publish") { (doc: String) in
      try WatchLinkSession.shared.publish(doc)
    }
  }
}
