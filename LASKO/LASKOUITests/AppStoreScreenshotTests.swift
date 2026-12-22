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
            app.staticTexts["Decentralized Social Media"].waitForExistence(timeout: 15)
                || app.buttons["Get Started"].waitForExistence(timeout: 5)
                || app.buttons["Log in via Zeroa"].waitForExistence(timeout: 5),
            "Welcome screen did not appear"
        )
        RunLoop.current.run(until: Date().addingTimeInterval(0.8))
        saveScreenshot(named: "01-welcome", in: app)

        if app.buttons["Get Started"].waitForExistence(timeout: 4) {
            app.buttons["Get Started"].firstMatch.tap()
        }

        RunLoop.current.run(until: Date().addingTimeInterval(1.2))
        saveScreenshot(named: "02-feed", in: app)

        openSideMenu(in: app)
        RunLoop.current.run(until: Date().addingTimeInterval(0.7))
        // Assert gated features are not visible in the menu.
        XCTAssertFalse(app.staticTexts["Subscription"].exists, "Subscription must stay gated off for 1.0")
        XCTAssertFalse(app.staticTexts["FluxDrive Storage"].exists, "FluxDrive must stay gated off for 1.0")
        saveScreenshot(named: "03-side-menu", in: app)
    }

    private func openSideMenu(in app: XCUIApplication) {
        if app.buttons["line.3.horizontal"].waitForExistence(timeout: 3) {
            app.buttons["line.3.horizontal"].firstMatch.tap()
            return
        }
        let frame = app.windows.firstMatch.frame
        if frame.width > 0 {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.08)).tap()
        }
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
