import XCTest

/// The phone's half of the link walk (`just watch-link-walk`). It drives the installed
/// phone app the way a person would: set up, log moments, or just open it.
final class PhoneWalk: XCTestCase {
  private let app = XCUIApplication(bundleIdentifier: "com.freiolabs.knowme")
  private var env: [String: String] { ProcessInfo.processInfo.environment }

  override func setUp() {
    continueAfterFailure = false
  }

  override func tearDown() {
    if let run = testRun, run.failureCount > 0 { print("PHONE-WALK screen at failure:\n\(app.debugDescription)") }
    // "The phone app closed" is a real step in the scenarios.
    app.terminate()
  }

  private func element(_ label: String) -> XCUIElement {
    app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label)).firstMatch
  }

  private func tap(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
    let found = element(label)
    XCTAssertTrue(found.waitForExistence(timeout: 30), "\(label) did not appear", file: file, line: line)
    var swipes = 0
    while !found.isHittable && swipes < 10 {
      app.swipeUp()
      swipes += 1
    }
    found.tap()
  }

  private func shot(_ name: String) {
    guard let dir = env["SHOTS_DIR"] else { return }
    try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(name).png"))
  }

  private func logMoments(_ count: Int) {
    for _ in 0..<count {
      tap("Log")
      tap("5 of 10")
      tap("No")
      tap("Save")
      // Save returns to Today.
      XCTAssertTrue(element("I'm in it").waitForExistence(timeout: 30), "Today after a save")
    }
  }

  /// A fresh install: through onboarding and Setup with one preset, then PHONE_LOGS moments.
  func testSetUpAndLog() {
    app.launch()
    tap("Skip")
    tap("Alcohol")
    tap("Done")
    XCTAssertTrue(element("I'm in it").waitForExistence(timeout: 30), "Today after Setup")
    logMoments(Int(env["PHONE_LOGS"] ?? "") ?? 0)
    shot(env["SHOT_NAME"] ?? "phone-set-up")
    sleep(3)
  }

  /// An installed, set-up phone: PHONE_LOGS more moments.
  func testLog() {
    app.launch()
    XCTAssertTrue(element("I'm in it").waitForExistence(timeout: 30), "Today")
    logMoments(Int(env["PHONE_LOGS"] ?? "") ?? 1)
    shot(env["SHOT_NAME"] ?? "phone-log")
    sleep(3)
  }

  /// Cold launch time, five times. Xcode prints the average and the spread.
  func testLaunchTime() {
    let options = XCTMeasureOptions()
    options.iterationCount = 5
    measure(metrics: [XCTApplicationLaunchMetric()], options: options) {
      app.launch()
    }
  }

  /// Just open the phone app and give the link a moment.
  func testOpen() {
    app.launch()
    XCTAssertTrue(element("I'm in it").waitForExistence(timeout: 30), "Today")
    sleep(UInt32(env["PHONE_WAIT"] ?? "") ?? 8)
    shot(env["SHOT_NAME"] ?? "phone-open")
  }
}
