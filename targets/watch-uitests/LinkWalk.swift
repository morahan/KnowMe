import XCTest

/// The watch's half of the link walk (`just watch-link-walk`). Each test is one step;
/// the script runs them between steps on the phone.
final class LinkWalk: XCTestCase {
  private let app = XCUIApplication()
  private var env: [String: String] { ProcessInfo.processInfo.environment }

  override func setUp() {
    continueAfterFailure = false
  }

  override func tearDown() {
    if let run = testRun, run.failureCount > 0 { print("LINK-WALK screen at failure:\n\(app.debugDescription)") }
    // "The watch app closed" is a real step in the scenarios.
    app.terminate()
  }

  private func shot(_ name: String) {
    guard let dir = env["SHOTS_DIR"] else { return }
    try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(name).png"))
  }

  private func appear(_ element: XCUIElement, _ what: String, within seconds: TimeInterval = 30, file: StaticString = #filePath, line: UInt = #line) {
    XCTAssertTrue(element.waitForExistence(timeout: seconds), "\(what) did not appear", file: file, line: line)
  }

  private func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
    appear(element, element.description, file: file, line: line)
    var swipes = 0
    while !element.isHittable && swipes < 12 {
      if element.frame.minY < 0 { app.swipeDown() } else { app.swipeUp() }
      swipes += 1
    }
    element.tap()
  }

  private func moments(_ count: Int) -> XCUIElement {
    let words = "\(count) \(count == 1 ? Copy.momentToday : Copy.momentsToday)"
    return app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch
  }

  private func logOne() {
    tap(app.buttons[Copy.logMoment])
    tap(app.buttons[Copy.next])
    tap(app.buttons["work"])
    tap(app.buttons[Copy.skip])
    tap(app.buttons[Copy.yes])
    appear(app.staticTexts[Copy.noted], "the confirmation")
  }

  /// A fresh watch with no phone app anywhere: Setup, then WATCH_LOGS moments.
  func testStandalone() {
    app.launch()
    tap(app.buttons[Copy.presetLabels["alcohol"]!])
    tap(app.buttons[Copy.done])
    let count = Int(env["WATCH_LOGS"] ?? "") ?? 3
    for done in 1...count {
      logOne()
      appear(moments(done), "\(done) moments on Today")
    }
    XCTAssertFalse(app.buttons[Copy.linkOffer].exists, "no link row without a phone app")
  }

  /// The phone app has appeared. The watch asks once, and the answer here is Not now.
  func testAskedAndNotNow() {
    app.launch()
    appear(app.staticTexts[Copy.linkTitle], "the Link question", within: 240)
    shot("30-link-question")
    XCTAssertEqual(app.buttons[Copy.link].frame.size, app.buttons[Copy.notNow].frame.size, "Link and Not now must look the same")
    tap(app.buttons[Copy.notNow])
    appear(app.buttons[Copy.linkOffer], "the way back to Link on Today")
  }

  /// Link from the row on Today.
  func testLinkFromToday() {
    app.launch()
    tap(app.buttons[Copy.linkOffer])
    appear(app.staticTexts[Copy.linkTitle], "the Link question")
    tap(app.buttons[Copy.link])
    appear(app.buttons[Copy.linked], "the linked row on Today")
    shot("31-linked")
  }

  /// Open the watch and expect EXPECT_MOMENTS on Today. Prints how long that took from launch.
  func testExpectMoments() {
    let expected = Int(env["EXPECT_MOMENTS"] ?? "") ?? 0
    let started = Date()
    app.launch()
    appear(app.buttons[Copy.imInIt], "Today")
    let shown = Date()
    appear(moments(expected), "\(expected) moments on Today", within: TimeInterval(env["EXPECT_WITHIN"] ?? "") ?? 60)
    let done = Date()
    print(String(format: "LINK-WALK seconds from opening the watch to \(expected) moments: %.1f (%.1f of it after Today was on screen)",
                 done.timeIntervalSince(started), done.timeIntervalSince(shown)))
    shot(env["SHOT_NAME"] ?? "32-moments-\(expected)")
  }

  /// Just open the watch app and give the link a moment.
  func testOpen() {
    app.launch()
    appear(app.buttons[Copy.imInIt], "Today")
    sleep(8)
  }

  func testLogOne() {
    app.launch()
    appear(app.buttons[Copy.imInIt], "Today")
    logOne()
    sleep(3)
  }

  /// A different phone install answered. The old yes does not cover it, so the watch asks again.
  func testAskedAgainAndLink() {
    app.launch()
    appear(app.staticTexts[Copy.linkTitle], "the Link question, asked again", within: 240)
    shot("33-asked-again")
    tap(app.buttons[Copy.link])
    appear(app.buttons[Copy.linked], "the linked row on Today")
  }
}
