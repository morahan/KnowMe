import Foundation

/// The watch's one file. Written whole to a temporary path and renamed, so a crash never leaves half a file.
struct WatchStore {
  let url: URL

  static var standard: WatchStore {
    let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    return WatchStore(url: dir.appendingPathComponent("knowme-watch.json"))
  }

  /// The saved state, or a new one with its own id on a first run.
  func load() -> WatchState {
    let files = FileManager.default
    if files.fileExists(atPath: url.path) {
      if let data = try? Data(contentsOf: url), let state = try? JSONDecoder().decode(WatchState.self, from: data) {
        return state
      }
      // A file we cannot read is set aside, never written over.
      try? files.moveItem(at: url, to: url.appendingPathExtension("unreadable-\(Int(Date().timeIntervalSince1970))"))
    }
    let fresh = WatchState(watchId: UUID().uuidString.lowercased())
    try? save(fresh)
    return fresh
  }

  func save(_ state: WatchState) throws {
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try JSONEncoder().encode(state).write(to: url, options: .atomic)
  }
}
