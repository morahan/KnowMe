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
  private static let askedKey = "linkAsked"
  private static let defaults = ScreenDefaults(
    presetLabels: Copy.presetLabels, presetQuestions: Copy.presetQuestions,
    feelingTags: Copy.feelingTags, helperTags: Copy.helperTags)

  @Published private(set) var screen: WatchScreenData
  @Published private(set) var session: InItSession?
  /// The person tapped Link, and has not tapped Not now since.
  @Published private(set) var linked: Bool
  /// KnowMe is on the paired phone, so linking is possible.
  @Published private(set) var phoneHasApp = false
  /// The Link question is on screen.
  @Published var askingToLink = false
  private let phone = PhoneLink()
  private var state: WatchState
  private var unsaved = false
  private let store: WatchStore

  init(store: WatchStore = .standard) {
    self.store = store
    let state = store.load()
    self.state = state
    linked = state.linked
    screen = WatchScreenData(state: state, now: Date(), defaults: Self.defaults)
    if let data = UserDefaults.standard.data(forKey: Self.sessionKey),
       let saved = try? JSONDecoder().decode(InItSession.self, from: data), saved.endsAt > Date() {
      session = saved
    }
    phone.onPhoneApp = { [weak self] installed in self?.phoneApp(installed) }
    phone.onPhoneDoc = { [weak self] doc in self?.receive(doc) }
    phone.start()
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
    let wasLinked = state.linked
    body(&state)
    unsaved = true
    persist()
    refresh()
    linked = state.linked
    // Nothing is sent before Link. After Not now, one last document tells the phone to stop.
    if state.linked || wasLinked { phone.publish(state.watchDoc) }
  }

  // MARK: The link

  private var asked: Bool {
    get { UserDefaults.standard.bool(forKey: Self.askedKey) }
    set { UserDefaults.standard.set(newValue, forKey: Self.askedKey) }
  }

  private func phoneApp(_ installed: Bool) {
    phoneHasApp = installed
    // Ask once. After that the row on Today is the way back.
    if installed, !state.linked, !asked { askingToLink = true }
    if state.linked { phone.publish(state.watchDoc) }
  }

  private func receive(_ doc: PhoneDoc) {
    guard state.linked, doc != state.phone else { return }
    change { $0.apply(doc) }
    // A different phone install: the old yes does not cover it. Ask again, and keep asking
    // on later launches until the person answers.
    if !state.linked {
      asked = false
      askingToLink = true
    }
  }

  func link() {
    asked = true
    askingToLink = false
    change { $0.link() }
    if let waiting = phone.latest { receive(waiting) }
  }

  func notNow() {
    asked = true
    askingToLink = false
    if state.linked { change { $0.notNow() } }
  }

  /// The Link question was closed without an answer. Nothing changes.
  func closedLinkQuestion() {
    asked = true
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
