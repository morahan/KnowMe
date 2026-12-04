import XCTest
@testable import KnowMeWatchCore

/// Runs every `watch-shared/fixtures/watch-*.json` case through the Swift logic.
/// The same cases run against the TypeScript reference and the Kotlin app.
final class FixtureTests: XCTestCase {
  private static let shared = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    .appendingPathComponent("watch-shared")

  private struct Event: Decodable {
    var type: String
    var habits: [LocalHabit]?
    var moment: WatchMoment?
    var doc: PhoneDoc?
  }
  private struct Fixture: Decodable {
    var name: String
    var initial: WatchState
    var events: [Event]
    var now: String
  }
  private struct Result: Encodable {
    var state: WatchState
    var watchDoc: WatchDoc
    var view: WatchScreenData
  }
  private struct CopyFile: Decodable {
    struct Preset: Decodable { var label: String; var question: String }
    var presets: [String: Preset]
    var feelingTags: [String]
    var helperTags: [String]
  }

  /// JSON with nulls dropped, so a missing key and an explicit null compare equal.
  private func normalized(_ value: Any) -> Any {
    if let dict = value as? [String: Any] {
      return dict.filter { !($0.value is NSNull) }.mapValues(normalized)
    }
    if let list = value as? [Any] { return list.map(normalized) }
    return value
  }

  func testEveryWatchFixture() throws {
    let copy = try JSONDecoder().decode(CopyFile.self, from: Data(contentsOf: Self.shared.appendingPathComponent("copy.json")))
    let defaults = ScreenDefaults(
      presetLabels: copy.presets.mapValues(\.label), presetQuestions: copy.presets.mapValues(\.question),
      feelingTags: copy.feelingTags, helperTags: copy.helperTags)
    let dir = Self.shared.appendingPathComponent("fixtures")
    let files = try FileManager.default.contentsOfDirectory(atPath: dir.path).filter { $0.hasPrefix("watch-") && $0.hasSuffix(".json") }.sorted()
    XCTAssertGreaterThanOrEqual(files.count, 11)

    for file in files {
      let data = try Data(contentsOf: dir.appendingPathComponent(file))
      let fixture = try JSONDecoder().decode(Fixture.self, from: data)
      var state = fixture.initial
      for event in fixture.events {
        switch event.type {
        case "pickHabits": state.pickHabits(event.habits ?? [])
        case "logMoment": state.logMoment(try XCTUnwrap(event.moment))
        case "link": state.link()
        case "notNow": state.notNow()
        case "phoneDoc": state.apply(try XCTUnwrap(event.doc))
        default: XCTFail("\(file): unknown event \(event.type)")
        }
      }
      let now = try XCTUnwrap(Timestamp.date(fixture.now))
      let view = WatchScreenData(state: state, now: now, defaults: defaults, timeZone: TimeZone(identifier: "UTC")!)
      let actual = try JSONSerialization.jsonObject(with: JSONEncoder().encode(Result(state: state, watchDoc: state.watchDoc, view: view)))
      let whole = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
      let expected = try XCTUnwrap(whole["expect"])
      XCTAssertEqual(normalized(actual) as? NSDictionary, normalized(expected) as? NSDictionary, file)
    }
  }

  func testNothingButTheIdIsPublishedBeforeLink() {
    var state = WatchState(watchId: "w")
    state.logMoment(WatchMoment(id: "m", habit_id: "h", created_at: "2026-12-01T10:00:00.000Z", intensity: 5, context: "home", feelings: [], outcome: "used", helpers: []))
    XCTAssertEqual(state.watchDoc, WatchDoc(watchId: "w", linked: false, outbox: []))
  }

  func testLongHistoryGoesInBatchesOldestFirst() {
    var state = WatchState(watchId: "w")
    for i in 0..<(maxOutboxPerDoc + 50) {
      state.logMoment(WatchMoment(id: "m\(i)", habit_id: "h", created_at: "2026-12-01T10:00:00.000Z", intensity: 5, context: "home", feelings: [], outcome: "used", helpers: []))
    }
    state.link()
    XCTAssertEqual(state.watchDoc.outbox.count, maxOutboxPerDoc)
    XCTAssertEqual(state.watchDoc.outbox.first?.seq, 1)
    state.apply(PhoneDoc(v: 1, phoneId: "p", ack: PhoneAck(watchId: "w", seq: maxOutboxPerDoc), habits: [], reasons: [], moments: [], feelingTags: [], helperTags: []))
    XCTAssertEqual(state.watchDoc.outbox.map(\.seq), Array((maxOutboxPerDoc + 1)...(maxOutboxPerDoc + 50)))
  }

  func testTimestampsMatchThePhoneFormat() {
    let date = Date(timeIntervalSince1970: 1_796_342_400.123)
    let text = Timestamp.string(date)
    XCTAssertEqual(text.count, 24)
    XCTAssertTrue(text.hasSuffix("Z"))
    XCTAssertEqual(Timestamp.date(text)!.timeIntervalSince1970, date.timeIntervalSince1970, accuracy: 0.001)
  }

  func testDaysSinceUsesTheGivenTimeZone() {
    var state = WatchState(watchId: "w")
    state.pickHabits([LocalHabit(id: "h", habitKind: "alcohol", created_at: "2026-12-03T04:30:00.000Z")])
    let defaults = ScreenDefaults(presetLabels: ["alcohol": "Alcohol"], presetQuestions: ["alcohol": "?"], feelingTags: [], helperTags: [])
    let now = Timestamp.date("2026-12-03T06:00:00.000Z")!
    // 04:30 UTC is still December 2 in New York at 23:30, and 06:00 UTC is December 3 at 01:00.
    XCTAssertEqual(WatchScreenData(state: state, now: now, defaults: defaults, timeZone: TimeZone(identifier: "America/New_York")!).habits[0].daysSince, 1)
    XCTAssertEqual(WatchScreenData(state: state, now: now, defaults: defaults, timeZone: TimeZone(identifier: "UTC")!).habits[0].daysSince, 0)
  }
}

final class WatchStoreTests: XCTestCase {
  private func temporaryStore() -> WatchStore {
    WatchStore(url: FileManager.default.temporaryDirectory
      .appendingPathComponent("knowme-\(UUID().uuidString)").appendingPathComponent("watch.json"))
  }

  func testAFirstRunGetsAnIdAndKeepsIt() {
    let store = temporaryStore()
    let first = store.load()
    XCTAssertFalse(first.watchId.isEmpty)
    XCTAssertEqual(store.load(), first)
  }

  func testWhatIsSavedComesBack() throws {
    let store = temporaryStore()
    var state = store.load()
    state.pickHabits([LocalHabit(id: "h", habitKind: "alcohol", created_at: "2026-12-01T10:00:00.000Z")])
    state.logMoment(WatchMoment(id: "m", habit_id: "h", created_at: "2026-12-01T10:05:00.000Z", intensity: 7, context: "work", feelings: ["tired"], outcome: "rode_it_out", helpers: ["walk"]))
    try store.save(state)
    XCTAssertEqual(store.load(), state)
  }

  func testAnUnreadableFileIsSetAsideNotWrittenOver() throws {
    let store = temporaryStore()
    let dir = store.url.deletingLastPathComponent()
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    try Data("not json".utf8).write(to: store.url)
    let fresh = store.load()
    XCTAssertTrue(fresh.outbox.isEmpty)
    let kept = try FileManager.default.contentsOfDirectory(atPath: dir.path).filter { $0.contains("unreadable") }
    XCTAssertEqual(kept.count, 1)
    XCTAssertEqual(try Data(contentsOf: dir.appendingPathComponent(kept[0])), Data("not json".utf8))
  }
}
