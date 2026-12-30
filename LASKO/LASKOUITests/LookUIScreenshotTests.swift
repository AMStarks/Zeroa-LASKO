import XCTest
import UIKit

/// Captures LASKO 1.0.1 Look UI screenshots for Chief review.
/// Prefer `scripts/capture-lasko-look-screenshots.sh` which sets `.target-folder`.
final class LookUIScreenshotTests: XCTestCase {
    private var repoRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // LASKOUITests
            .deletingLastPathComponent() // LASKO/
            .deletingLastPathComponent() // repo
    }

    private var laskoRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    private var deviceFolderName: String {
        let markers = [
            repoRoot.appendingPathComponent("app-store-screenshots/.target-folder"),
            laskoRoot.appendingPathComponent("AppStore/screenshots/.target-folder")
        ]
        for marker in markers {
            if let value = try? String(contentsOf: marker, encoding: .utf8)
                .trimmingCharacters(in: .whitespacesAndNewlines),
               !value.isEmpty {
                return value
            }
        }
        return "iphone-6.9"
    }

    private var screenshotDirectories: [URL] {
        [
            repoRoot
                .appendingPathComponent("app-store-screenshots", isDirectory: true)
                .appendingPathComponent(deviceFolderName, isDirectory: true),
            laskoRoot
                .appendingPathComponent("AppStore/screenshots", isDirectory: true)
                .appendingPathComponent(deviceFolderName, isDirectory: true)
        ]
    }

    override func setUpWithError() throws {
        continueAfterFailure = true
        for dir in screenshotDirectories {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        print("LASKO Look screenshots → \(screenshotDirectories.map(\.path).joined(separator: ", "))")
    }

    @MainActor
    func testCaptureLookUIScreenshots() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-UI_TEST_SCREENSHOTS", "1", "-UI_TEST_WELCOME_ONLY", "1"]
        app.launch()

        XCTAssertTrue(
            app.staticTexts["The social home your community can actually keep."].waitForExistence(timeout: 15)
                || app.buttons["welcome.join"].waitForExistence(timeout: 5)
                || app.buttons["Join as me"].waitForExistence(timeout: 5),
            "Welcome screen did not appear"
        )
        RunLoop.current.run(until: Date().addingTimeInterval(0.6))
        saveScreenshot(named: "01-welcome", in: app)

        // Enter feed via Join (demo mode is authenticated)
        if app.buttons["welcome.join"].waitForExistence(timeout: 3) {
            app.buttons["welcome.join"].tap()
        } else if app.buttons["Join as me"].waitForExistence(timeout: 2) {
            app.buttons["Join as me"].tap()
        }

        XCTAssertTrue(
            app.images["LASKO"].waitForExistence(timeout: 10)
                || app.staticTexts["LASKO"].waitForExistence(timeout: 3)
                || app.otherElements["lasko.floatingTabBar"].waitForExistence(timeout: 5)
                || app.buttons["Home"].waitForExistence(timeout: 5),
            "Feed did not appear"
        )
        // Assert gated tabs stay off
        XCTAssertFalse(app.buttons["Channels"].exists, "Channels tab must stay gated")
        XCTAssertFalse(app.buttons["Events"].exists, "Events tab must stay gated")
        XCTAssertFalse(app.buttons["Notifications"].exists, "Notifications tab must stay gated")
        RunLoop.current.run(until: Date().addingTimeInterval(0.8))
        saveScreenshot(named: "02-feed", in: app)

        // Open first post thread if possible
        openFirstPost(in: app)
        RunLoop.current.run(until: Date().addingTimeInterval(0.7))
        saveScreenshot(named: "03-post-thread", in: app)
        if app.buttons["Back"].waitForExistence(timeout: 2) {
            app.buttons["Back"].tap()
        }

        // Composer
        if app.buttons["home.compose"].waitForExistence(timeout: 3) {
            app.buttons["home.compose"].tap()
            _ = app.buttons["composer.post"].waitForExistence(timeout: 4)
                || app.buttons["Post"].waitForExistence(timeout: 2)
            saveScreenshot(named: "04-composer", in: app)
            if app.buttons["Cancel"].waitForExistence(timeout: 2) {
                app.buttons["Cancel"].tap()
            } else {
                app.swipeDown()
            }
        } else {
            saveScreenshot(named: "04-composer", in: app)
        }

        // Profile tab
        tapProfile(in: app)
        scrollToBottom(in: app)
        saveScreenshot(named: "05-profile", in: app)

        // Settings
        if app.buttons["profile.settings"].waitForExistence(timeout: 3) {
            app.buttons["profile.settings"].tap()
        } else if app.buttons["profile.row.settings"].waitForExistence(timeout: 2) {
            app.buttons["profile.row.settings"].tap()
        }
        _ = app.buttons["settings.deleteAccount"].waitForExistence(timeout: 5)
            || app.staticTexts["Delete Account"].waitForExistence(timeout: 3)
        saveScreenshot(named: "06-settings", in: app)

        // Licences (SIL OFL for bundled fonts)
        let licensesButton = app.descendants(matching: .any)["settings.licenses"]
        XCTAssertTrue(licensesButton.waitForExistence(timeout: 5), "Licences row missing in Settings")
        licensesButton.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        var licensesVisible =
            app.staticTexts["Plus Jakarta Sans"].waitForExistence(timeout: 5)
            || app.staticTexts["Open font licences"].waitForExistence(timeout: 2)
        if !licensesVisible {
            // Fallback: tap by visible label mid-sheet.
            let label = app.staticTexts["Licences"]
            if label.waitForExistence(timeout: 2) {
                label.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            }
            licensesVisible =
                app.staticTexts["Plus Jakarta Sans"].waitForExistence(timeout: 5)
                || app.staticTexts["Open font licences"].waitForExistence(timeout: 2)
        }
        if licensesVisible {
            RunLoop.current.run(until: Date().addingTimeInterval(0.5))
            saveScreenshot(named: "09-licenses", in: app)
            if app.buttons["Back"].waitForExistence(timeout: 2) {
                app.buttons["Back"].firstMatch.tap()
            }
        } else {
            // Dedicated testCaptureLicensesScreen covers this path via -UI_TEST_OPEN_LICENSES.
            print("Licences row tap did not navigate; skipping 09 in combined flow")
        }

        // Delete account confirm alert
        if app.buttons["settings.deleteAccount"].waitForExistence(timeout: 3) {
            app.buttons["settings.deleteAccount"].tap()
            _ = app.alerts.buttons["Delete Account"].waitForExistence(timeout: 3)
            saveScreenshot(named: "07-delete-account", in: app)
            if app.alerts.buttons["Cancel"].waitForExistence(timeout: 2) {
                app.alerts.buttons["Cancel"].tap()
            }
        }

        if app.buttons["Back"].waitForExistence(timeout: 2) {
            app.buttons["Back"].tap()
        }

        // Report/Block menu from feed
        tapHome(in: app)
        openModerationMenu(in: app)
        RunLoop.current.run(until: Date().addingTimeInterval(0.5))
        saveScreenshot(named: "08-report-block-menu", in: app)
    }


    @MainActor
    func testCaptureLicensesScreen() throws {
        let app = XCUIApplication()
        app.launchArguments += [
            "-UI_TEST_SCREENSHOTS", "1",
            "-UI_TEST_WELCOME_ONLY", "1",
            "-UI_TEST_OPEN_LICENSES", "1"
        ]
        app.launch()

        // Enter app → profile → settings (settings auto-opens licences via launch arg once presented)
        if app.buttons["welcome.join"].waitForExistence(timeout: 10) {
            app.buttons["welcome.join"].tap()
        }
        _ = app.otherElements["lasko.floatingTabBar"].waitForExistence(timeout: 8)
            || app.buttons["Home"].waitForExistence(timeout: 3)
        tapProfile(in: app)
        if app.buttons["profile.settings"].waitForExistence(timeout: 4) {
            app.buttons["profile.settings"].tap()
        } else if app.buttons["profile.row.settings"].waitForExistence(timeout: 2) {
            app.buttons["profile.row.settings"].tap()
        }
        XCTAssertTrue(
            app.staticTexts["Plus Jakarta Sans"].waitForExistence(timeout: 8)
                || app.staticTexts["Open font licences"].waitForExistence(timeout: 4),
            "Licences screen did not auto-open"
        )
        RunLoop.current.run(until: Date().addingTimeInterval(0.4))
        saveScreenshot(named: "09-licenses", in: app)
    }

    private func openFirstPost(in app: XCUIApplication) {
        let openPost = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "feed.post.")).firstMatch
        if openPost.waitForExistence(timeout: 4) {
            openPost.tap()
        } else if app.buttons["Open post"].waitForExistence(timeout: 2) {
            app.buttons["Open post"].firstMatch.tap()
        } else {
            let frame = app.windows.firstMatch.frame
            if frame.height > 0 {
                app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.32)).tap()
            }
        }
        _ = app.buttons["Back"].waitForExistence(timeout: 5)
            || app.staticTexts["Post"].waitForExistence(timeout: 2)
            || app.buttons["thread.send"].waitForExistence(timeout: 2)
    }

    private func tapProfile(in app: XCUIApplication) {
        if app.buttons["Profile"].waitForExistence(timeout: 3) {
            app.buttons["Profile"].tap()
            return
        }
        if app.buttons["bottomNav.profile"].waitForExistence(timeout: 2) {
            app.buttons["bottomNav.profile"].tap()
        }
    }

    private func tapHome(in app: XCUIApplication) {
        if app.buttons["Home"].waitForExistence(timeout: 3) {
            app.buttons["Home"].tap()
            return
        }
        if app.buttons["bottomNav.home"].waitForExistence(timeout: 2) {
            app.buttons["bottomNav.home"].tap()
        }
    }

    private func openModerationMenu(in app: XCUIApplication) {
        if app.buttons["moderation.menu"].waitForExistence(timeout: 3) {
            app.buttons["moderation.menu"].firstMatch.tap()
            return
        }
        if app.buttons["post.moderationMenu"].waitForExistence(timeout: 2) {
            app.buttons["post.moderationMenu"].firstMatch.tap()
            return
        }
        // Ellipsis fallback
        let ellipsis = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'ellipsis' OR label CONTAINS[c] 'More'")).firstMatch
        if ellipsis.waitForExistence(timeout: 2) {
            ellipsis.tap()
        }
    }

    private func scrollToBottom(in app: XCUIApplication) {
        let frame = app.frame
        guard frame.height > 0 else { return }
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.78))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.28))
        for _ in 0..<2 {
            start.press(forDuration: 0.05, thenDragTo: end)
        }
    }

    private func saveScreenshot(named name: String, in app: XCUIApplication) {
        let shot = app.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)

        let png = shot.pngRepresentation
        for dir in screenshotDirectories {
            let url = dir.appendingPathComponent("\(name).png")
            try? png.write(to: url, options: .atomic)
            print("Wrote \(url.path)")
        }

        let artifacts = URL(fileURLWithPath: "/opt/cursor/artifacts", isDirectory: true)
        try? FileManager.default.createDirectory(at: artifacts, withIntermediateDirectories: true)
        try? png.write(
            to: artifacts.appendingPathComponent("\(deviceFolderName)-\(name).png"),
            options: .atomic
        )
    }
}
