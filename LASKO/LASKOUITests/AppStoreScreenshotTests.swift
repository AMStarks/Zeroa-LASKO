import XCTest

/// Captures App Store screenshots in demo mode (`-UI_TEST_SCREENSHOTS`).
/// Output dir: `LASKO/AppStore/screenshots/<device-folder>/` via `.target-folder` marker.
final class AppStoreScreenshotTests: XCTestCase {
    private var repoLASKORoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // LASKOUITests
            .deletingLastPathComponent() // LASKO/
    }

    private var deviceFolderName: String {
        let marker = repoLASKORoot
            .appendingPathComponent("AppStore/screenshots/.target-folder")
        if let value = try? String(contentsOf: marker, encoding: .utf8)
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !value.isEmpty {
            return value
        }
        return UIDevice.current.userInterfaceIdiom == .pad ? "ipad-13" : "iphone-6.9"
    }

    private var screenshotDirectory: URL {
        repoLASKORoot
            .appendingPathComponent("AppStore/screenshots", isDirectory: true)
            .appendingPathComponent(deviceFolderName, isDirectory: true)
    }

    override func setUpWithError() throws {
        continueAfterFailure = true
        try FileManager.default.createDirectory(at: screenshotDirectory, withIntermediateDirectories: true)
        print("LASKO screenshots → \(screenshotDirectory.path)")
    }

    @MainActor
    func testCaptureAppStoreScreenshots() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-UI_TEST_SCREENSHOTS"]
        app.launch()

        XCTAssertTrue(
            app.staticTexts["The social home your community can actually keep."].waitForExistence(timeout: 15)
                || app.buttons["Join as me"].waitForExistence(timeout: 5)
                || app.buttons["welcome.join"].waitForExistence(timeout: 5),
            "Welcome screen did not appear"
        )
        RunLoop.current.run(until: Date().addingTimeInterval(0.8))
        saveScreenshot(named: "01-welcome", in: app)

        if app.buttons["welcome.join"].waitForExistence(timeout: 4) {
            app.buttons["welcome.join"].firstMatch.tap()
        } else if app.buttons["Join as me"].waitForExistence(timeout: 2) {
            app.buttons["Join as me"].firstMatch.tap()
        }

        RunLoop.current.run(until: Date().addingTimeInterval(1.2))
        saveScreenshot(named: "02-feed", in: app)

        // Profile replaces the old side menu for Settings / gated entries.
        if app.buttons["Profile"].waitForExistence(timeout: 3) {
            app.buttons["Profile"].tap()
        } else if app.buttons["bottomNav.profile"].waitForExistence(timeout: 2) {
            app.buttons["bottomNav.profile"].tap()
        }
        RunLoop.current.run(until: Date().addingTimeInterval(0.7))
        XCTAssertFalse(app.staticTexts["Subscription"].exists, "Subscription must stay gated off for 1.0.1")
        XCTAssertFalse(app.staticTexts["FluxDrive Storage"].exists, "FluxDrive must stay gated off for 1.0.1")
        XCTAssertFalse(app.buttons["Channels"].exists, "Channels must stay gated off for 1.0.1")
        saveScreenshot(named: "03-profile", in: app)
    }

    private func saveScreenshot(named name: String, in app: XCUIApplication) {
        let shot = app.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)

        let png = shot.pngRepresentation
        let url = screenshotDirectory.appendingPathComponent("\(name).png")
        do {
            try png.write(to: url)
            print("Saved \(url.path)")
        } catch {
            XCTFail("Failed to write \(url.lastPathComponent): \(error)")
        }
    }
}
