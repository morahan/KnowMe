import Foundation
import os

/// An I'm in it session in progress. Kept by its end time so the clock is right after the app is reopened.
struct InItSession: Codable, Equatable {
  var habitId: String
  var endsAt: Date
}

@MainActor
final class AppModel: ObservableObject {
  /// The same 20 minutes as the phone (src/features/in-it/logic.ts).
  static let sessionSeconds: TimeInterval = 20 * 60
  /// Where the crown starts. The phone starts empty; a crown needs a place to turn from.
  static let startIntensity = 5

  private static let sessionKey = "inItSession"
  private static let defaults = ScreenDefaults(
    presetLabels: Copy.presetLabels, presetQuestions: Copy.presetQuestions,
    feelingTags: Copy.feelingTags, helperTags: Copy.helperTags)

  @Published private(set) var screen: WatchScreenData
  @Published private(set) var session: InItSession?
  private var state: WatchState
  private var unsaved = false
  private let store: WatchStore

  init(store: WatchStore = .standard) {
    self.store = store
    let state = store.load()
    self.state = state
    screen = WatchScreenData(state: state, now: Date(), defaults: Self.defaults)
    if let data = UserDefaults.standard.data(forKey: Self.sessionKey),
       let saved = try? JSONDecoder().decode(InItSession.self, from: data), saved.endsAt > Date() {
      session = saved
    }
  }

  func refresh() {
    screen = WatchScreenData(state: state, now: Date(), defaults: Self.defaults)
  }

  func persist() {
    guard unsaved else { return }
    do {
      try store.save(state)
      unsaved = false
    } catch {
      Logger().error("KnowMe could not save: \(error.localizedDescription, privacy: .public)")
    }
  }

  private func change(_ body: (inout WatchState) -> Void) {
    body(&state)
    unsaved = true
    persist()
    refresh()
  }

  private static func newId() -> String { UUID().uuidString.lowercased() }

  func pickHabits(_ kinds: [String]) {
    let now = Timestamp.string(Date())
    change { $0.pickHabits(kinds.map { LocalHabit(id: Self.newId(), habitKind: $0, created_at: now) }) }
  }

  func logMoment(habitId: String, intensity: Int, context: String = "home", feelings: [String] = [], outcome: String, helpers: [String] = []) {
    let moment = WatchMoment(
      id: Self.newId(), habit_id: habitId, created_at: Timestamp.string(Date()), intensity: intensity,
      context: context, feelings: feelings, outcome: outcome, helpers: helpers)
    change { $0.logMoment(moment) }
  }

  func startSession(habitId: String) {
    let started = InItSession(habitId: habitId, endsAt: Date().addingTimeInterval(Self.sessionSeconds))
    session = started
    UserDefaults.standard.set(try? JSONEncoder().encode(started), forKey: Self.sessionKey)
  }

  func endSession() {
    session = nil
    UserDefaults.standard.removeObject(forKey: Self.sessionKey)
  }
}
