import XCTest

/// The live walk for the standalone Apple Watch app: a fresh install with no phone app.
/// Run it with `just watch-walk`. Screenshots land in the folder named by SHOTS_DIR.
final class WatchWalk: XCTestCase {
  private let app = XCUIApplication()
  private var largeText = false

  override func setUp() {
    continueAfterFailure = false
  }

  private func launch() {
    app.launchArguments = largeText ? ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"] : []
    app.launch()
  }

  private func shot(_ name: String) {
    let screenshot = XCUIScreen.main.screenshot()
    let attachment = XCTAttachment(screenshot: screenshot)
    attachment.name = name
    attachment.lifetime = .keepAlways
    add(attachment)
    if let dir = ProcessInfo.processInfo.environment["SHOTS_DIR"] {
      try? screenshot.pngRepresentation.write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(name).png"))
    }
  }

  private func appear(_ element: XCUIElement, _ what: String, file: StaticString = #filePath, line: UInt = #line) {
    XCTAssertTrue(element.waitForExistence(timeout: 20), "\(what) did not appear", file: file, line: line)
  }

  /// Scrolls until the element can be tapped, then taps it.
  private func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
    appear(element, element.description, file: file, line: line)
    var swipes = 0
    while !element.isHittable && swipes < 12 {
      // Above the screen has a negative top edge.
      if element.frame.minY < 0 { app.swipeDown() } else { app.swipeUp() }
      swipes += 1
    }
    element.tap()
  }

  private func back() {
    app.navigationBars.buttons.firstMatch.tap()
  }

  /// Every button of ours on screen is at least the brand's minimum tap target.
  private func checkTapTargets(file: StaticString = #filePath, line: UInt = #line) {
    let system = Set(app.navigationBars.buttons.allElementsBoundByIndex.map(\.label))
    for button in app.buttons.allElementsBoundByIndex where button.exists && !system.contains(button.label) {
      XCTAssertGreaterThanOrEqual(button.frame.height, Brand.touchMin - 0.5, "\(button.label) is too short", file: file, line: line)
      XCTAssertGreaterThanOrEqual(button.frame.width, Brand.touchMin - 0.5, "\(button.label) is too narrow", file: file, line: line)
    }
  }

  private func text(containing part: String) -> XCUIElement {
    app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", part)).firstMatch
  }

  private func moments(_ count: Int) -> XCUIElement {
    text(containing: "\(count) \(count == 1 ? Copy.momentToday : Copy.momentsToday)")
  }

  private func logOne(yes: Bool, shots: Bool) {
    tap(app.buttons[Copy.logMoment])
    appear(app.staticTexts[Copy.logIntensity], "intensity")
    if shots {
      let intensity = app.descendants(matching: .any)["intensity"]
      XCTAssertEqual(intensity.value as? String, "5", "intensity starts in the middle")
      XCUIDevice.shared.rotateDigitalCrown(delta: 0.5)
      XCTAssertNotEqual(intensity.value as? String, "5", "the crown turns the number")
      shot("05-log-intensity")
      checkTapTargets()
    }
    tap(app.buttons[Copy.next])
    if shots { appear(app.buttons["work"], "contexts"); shot("06-log-where"); checkTapTargets() }
    tap(app.buttons["work"])
    tap(app.buttons["tired"])
    if shots { shot("07-log-feelings"); checkTapTargets() }
    tap(app.buttons[Copy.next])
    appear(app.buttons[Copy.yes], "the yes and no question")
    if shots {
      shot("08-log-question")
      checkTapTargets()
      XCTAssertEqual(app.buttons[Copy.yes].frame.size, app.buttons[Copy.no].frame.size, "Yes and No must look the same")
    }
    if yes {
      app.buttons[Copy.yes].tap()
    } else {
      app.buttons[Copy.no].tap()
      tap(app.buttons["walk"])
      if shots { shot("09-log-helped"); checkTapTargets() }
      tap(app.buttons[Copy.save])
    }
    appear(app.staticTexts[Copy.noted], "the confirmation")
  }

  func test1FreshInstallWalk() {
    launch()

    appear(app.staticTexts[Copy.setupTitle], "Setup on a fresh install")
    shot("01-setup")
    XCTAssertFalse(app.buttons[Copy.done].isEnabled, "Done waits for a pick")
    tap(app.buttons[Copy.presetLabels["alcohol"]!])
    checkTapTargets()
    tap(app.buttons[Copy.done])

    appear(app.buttons[Copy.imInIt], "Today")
    appear(text(containing: Copy.daysSince), "days since")
    shot("02-today")
    checkTapTargets()

    tap(app.buttons[Copy.supportTitle])
    appear(text(containing: Copy.supportBody), "Get support")
    XCTAssertEqual(app.buttons.matching(NSPredicate(format: "label CONTAINS '988'")).count, 2)
    for line in Copy.support { XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", line.label)).firstMatch.exists, line.label) }
    shot("03-support")
    checkTapTargets()
    back()

    // The long path, timed: No, then what helped.
    let started = Date()
    logOne(yes: false, shots: false)
    // Reported, not asserted: this is the test robot's pace, not a person's.
    print("WATCH-WALK log flow, 8 taps, robot seconds: \(String(format: "%.1f", Date().timeIntervalSince(started)))")
    appear(moments(1), "one moment on Today")

    logOne(yes: true, shots: true)
    appear(moments(2), "two moments on Today")
    appear(text(containing: "0, \(Copy.daysSince)"), "0 days after a Yes")
    shot("10-today-after")

    // Still there after a relaunch.
    app.terminate()
    launch()
    appear(moments(2), "both moments after a relaunch")

    tap(app.buttons[Copy.imInIt])
    // "walk" helped earlier today, so the words page comes first.
    appear(text(containing: Copy.whatHelps), "what has helped before")
    shot("11-in-it-words")
    checkTapTargets()
    tap(app.buttons[Copy.next])
    appear(app.buttons[Copy.through], "the breath")
    sleep(3)
    shot("12-in-it-breath")
    checkTapTargets()
    tap(app.buttons[Copy.through])
    appear(app.staticTexts[Copy.whereNow], "the closing question")
    shot("13-in-it-where-now")
    tap(app.buttons[Copy.save])
    appear(moments(3), "the I'm in it moment on Today")
  }

  /// The same screens at the largest text size: nothing may fall under the tap minimum.
  func test2LargestText() {
    largeText = true
    launch()
    appear(app.buttons[Copy.imInIt], "Today")
    shot("20-large-today")
    checkTapTargets()
    tap(app.buttons[Copy.logMoment])
    appear(app.staticTexts[Copy.logIntensity], "intensity")
    shot("21-large-intensity")
    checkTapTargets()
    tap(app.buttons[Copy.next])
    appear(app.buttons["work"], "contexts")
    shot("22-large-where")
    checkTapTargets()
    tap(app.buttons["work"])
    tap(app.buttons[Copy.skip])
    appear(app.buttons[Copy.yes], "the yes and no question")
    shot("23-large-question")
    checkTapTargets()
    back()
    tap(app.buttons[Copy.supportTitle])
    appear(text(containing: Copy.supportBody), "Get support")
    shot("24-large-support")
    checkTapTargets()
    back()
    tap(app.buttons[Copy.imInIt])
    tap(app.buttons[Copy.next])
    appear(app.buttons[Copy.through], "the breath")
    sleep(2)
    shot("25-large-breath")
    checkTapTargets()
  }
}
