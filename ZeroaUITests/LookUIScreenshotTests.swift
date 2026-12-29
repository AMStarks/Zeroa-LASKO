import XCTest
import UIKit

/// Captures Look UI refresh screenshots for Chief review (1.1.2).
/// Covers welcome, wallet, send, receive, profile, menu, settings, delete account.
/// Prefer `scripts/capture-look-ui-screenshots.sh` which sets `.target-folder`.
final class LookUIScreenshotTests: XCTestCase {
    private var repoRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    private var deviceFolderName: String {
        let marker = repoRoot.appendingPathComponent("app-store-screenshots/.target-folder")
        if let value = try? String(contentsOf: marker, encoding: .utf8)
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !value.isEmpty {
            return value
        }
        return "iphone-6.9"
    }

    private var screenshotDirectory: URL {
        repoRoot
            .appendingPathComponent("app-store-screenshots", isDirectory: true)
            .appendingPathComponent(deviceFolderName, isDirectory: true)
    }

    override func setUpWithError() throws {
        continueAfterFailure = true
        try FileManager.default.createDirectory(at: screenshotDirectory, withIntermediateDirectories: true)
        print("Look screenshots → \(screenshotDirectory.path)")
    }

    @MainActor
    func testCaptureLookUIScreenshots() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-UI_TEST_SCREENSHOTS", "1", "-DEMO_MODE", "1"]
        app.launch()

        // Demo mode auto-enters home. Capture wallet first, then navigate.
        guard waitForWallet(in: app) else {
            XCTFail("Wallet did not appear")
            return
        }
        saveScreenshot(named: "02-wallet", in: app)

        if openSend(in: app) {
            saveScreenshot(named: "03-send", in: app)
            dismissSheet(in: app)
        }

        if openReceive(in: app) {
            saveScreenshot(named: "04-receive", in: app)
            dismissSheet(in: app)
        }

        // Profile tab — scroll to bottom so Delete Account / Log Out clear the floating bar
        tapTab(named: "Profile", in: app)
        if app.staticTexts["Digital Fingerprint"].waitForExistence(timeout: 5)
            || app.staticTexts["Active"].waitForExistence(timeout: 3) {
            scrollToBottom(in: app)
            _ = app.staticTexts["Log Out"].waitForExistence(timeout: 2)
                || app.buttons["Log Out"].waitForExistence(timeout: 1)
            saveScreenshot(named: "05-profile", in: app)
        }

        // Menu tab
        tapTab(named: "Menu", in: app)
        XCTAssertTrue(app.staticTexts["Menu"].waitForExistence(timeout: 5) || app.buttons["bottomNav.menu"].exists)
        saveScreenshot(named: "06-menu", in: app)

        // Settings (pushed from Menu)
        let settings = app.staticTexts["Settings"]
        if settings.waitForExistence(timeout: 4) {
            settings.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            _ = app.buttons["settings.deleteAccount"].waitForExistence(timeout: 5)
                || app.staticTexts["ACCOUNT"].waitForExistence(timeout: 3)
            saveScreenshot(named: "07-settings", in: app)
            if app.buttons["Back"].waitForExistence(timeout: 2) {
                app.buttons["Back"].tap()
            }
        }

        // Delete Account — open from Menu shortcut (sheet), more reliable than Settings push + sheet
        tapTab(named: "Menu", in: app)
        let menuDelete = app.buttons["menu.deleteAccountShortcut"]
        if menuDelete.waitForExistence(timeout: 5) {
            menuDelete.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        } else if app.staticTexts["Delete Account"].waitForExistence(timeout: 3) {
            app.staticTexts["Delete Account"].firstMatch.tap()
        }
        _ = app.staticTexts["Recovery phrase"].waitForExistence(timeout: 8)
            || app.buttons["settings.deleteAccount.confirm"].waitForExistence(timeout: 3)
        saveScreenshot(named: "08-delete-account", in: app)
        if app.buttons["Cancel"].waitForExistence(timeout: 2) {
            app.buttons["Cancel"].tap()
        } else {
            app.swipeDown()
        }

        // Logout to welcome for welcome screenshot
        tapTab(named: "Menu", in: app)
        if app.buttons["Logout"].waitForExistence(timeout: 3) || app.staticTexts["Logout"].waitForExistence(timeout: 2) {
            let logout = app.buttons["Logout"].exists ? app.buttons["Logout"] : app.staticTexts["Logout"]
            logout.tap()
            let confirm = app.alerts.buttons["Logout"].exists ? app.alerts.buttons["Logout"] : app.alerts.buttons["Log Out"]
            if confirm.waitForExistence(timeout: 3) {
                confirm.tap()
            }
        } else if app.buttons["menu.logout"].waitForExistence(timeout: 2) {
            app.buttons["menu.logout"].tap()
            if app.alerts.buttons["Logout"].waitForExistence(timeout: 3) {
                app.alerts.buttons["Logout"].tap()
            }
        }

        // Fresh launch without demo auto-login for welcome? Demo seeds wallet.
        // Clear and relaunch without auto home by using a fresh install is heavy;
        // instead relaunch without DEMO so welcome shows if keychain cleared — demo always homes.
        // Capture welcome by launching a second process without demo when possible:
        saveWelcomeViaRelaunch()
    }

    @MainActor
    private func saveWelcomeViaRelaunch() {
        let welcomeApp = XCUIApplication()
        welcomeApp.terminate()
        welcomeApp.launchArguments = ["-UI_TEST_SCREENSHOTS", "1", "-UI_TEST_WELCOME_ONLY", "1"]
        welcomeApp.launch()

        _ = welcomeApp.buttons["Sign In"].waitForExistence(timeout: 10)
            || welcomeApp.staticTexts["Your digital fingerprint"].waitForExistence(timeout: 5)
        saveScreenshot(named: "01-welcome", in: welcomeApp)
    }

    @discardableResult
    private func waitForWallet(in app: XCUIApplication) -> Bool {
        app.staticTexts["Send"].waitForExistence(timeout: 25)
            || app.staticTexts["Wallet"].waitForExistence(timeout: 5)
            || app.staticTexts["Receive"].waitForExistence(timeout: 5)
    }

    private func tapTab(named label: String, in app: XCUIApplication) {
        let button = app.buttons[label]
        if button.waitForExistence(timeout: 3) {
            button.tap()
            return
        }
        if label == "Menu" {
            let menu = app.buttons["bottomNav.menu"]
            if menu.waitForExistence(timeout: 2) { menu.tap() }
        }
    }

    @discardableResult
    private func openSend(in app: XCUIApplication) -> Bool {
        guard app.staticTexts["Send"].waitForExistence(timeout: 8) else { return false }
        app.staticTexts["Send"].firstMatch.tap()
        return app.navigationBars.staticTexts["Send"].waitForExistence(timeout: 5)
            || app.buttons["Send"].waitForExistence(timeout: 3)
            || app.staticTexts["Recipient Address"].waitForExistence(timeout: 3)
    }

    @discardableResult
    private func openReceive(in app: XCUIApplication) -> Bool {
        guard app.staticTexts["Receive"].waitForExistence(timeout: 8) else { return false }
        app.staticTexts["Receive"].firstMatch.tap()
        return app.navigationBars.staticTexts["Receive"].waitForExistence(timeout: 5)
            || app.staticTexts["Your Address"].waitForExistence(timeout: 3)
            || app.buttons["Share Address"].waitForExistence(timeout: 3)
    }

    private func dismissSheet(in app: XCUIApplication) {
        if app.buttons["Close"].waitForExistence(timeout: 2) {
            app.buttons["Close"].tap()
        } else if app.buttons["Done"].waitForExistence(timeout: 1) {
            app.buttons["Done"].tap()
        } else if app.buttons["Cancel"].waitForExistence(timeout: 1) {
            app.buttons["Cancel"].tap()
        } else {
            app.swipeDown()
        }
        _ = waitForWallet(in: app)
    }

    /// Swipe up a few times so the last Profile/Menu rows clear the floating tab bar.
    private func scrollToBottom(in app: XCUIApplication) {
        let frame = app.frame
        guard frame.height > 0 else { return }
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.78))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.28))
        for _ in 0..<3 {
            start.press(forDuration: 0.05, thenDragTo: end)
        }
    }

    private func saveScreenshot(named name: String, in app: XCUIApplication) {
        let shot = app.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)

        let url = screenshotDirectory.appendingPathComponent("\(name).png")
        try? shot.pngRepresentation.write(to: url, options: .atomic)
        // Also copy into artifacts for the PR
        let artifacts = URL(fileURLWithPath: "/opt/cursor/artifacts", isDirectory: true)
        try? FileManager.default.createDirectory(at: artifacts, withIntermediateDirectories: true)
        let artifactName = "\(deviceFolderName)-\(name).png"
        try? shot.pngRepresentation.write(to: artifacts.appendingPathComponent(artifactName), options: .atomic)
        print("Wrote \(url.path)")
    }
}
