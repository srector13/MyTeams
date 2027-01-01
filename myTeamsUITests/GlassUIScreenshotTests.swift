//
//  GlassUIScreenshotTests.swift
//  myTeamsUITests
//
//  Created by Stephen Rector on 10/3/26.
//  Copyright © 2026 Stephen Rector. All rights reserved.
//

import XCTest

/// The GlassUI verification harness (docs/UI_AUDIT_IOS27_GLASSUI.md §4,
/// Phase 0 step 0.7): the reachable screens, screenshotted at each Dynamic
/// Type size × appearance × accessibility setting in `matrix`, as named
/// attachments in the result bundle.
///
/// Opt-in, so the gate stays fast: runs only with `GLASSUI_SCREENSHOTS=1` in
/// the test runner's environment. From the command line, prefix the variable
/// with `TEST_RUNNER_`, which xcodebuild forwards to the runner:
///
///     TEST_RUNNER_GLASSUI_SCREENSHOTS=1 xcodebuild test -project myTeams.xcodeproj \
///       -scheme myTeams -destination 'platform=iOS Simulator,name=iPhone 17' \
///       -only-testing:myTeamsUITests/GlassUIScreenshotTests -resultBundlePath glassui.xcresult
final class GlassUIScreenshotTests: XCTestCase {

    // MARK: Knobs

    /// Dynamic Type sizes, as the `UIPreferredContentSizeCategoryName` the
    /// app reads from its launch arguments.
    enum TypeSize: String, CaseIterable {
        case large = "UICTContentSizeCategoryL"
        case xxxLarge = "UICTContentSizeCategoryXXXL"
        /// SwiftUI's `.accessibility3` is UIKit's `.accessibilityExtraLarge`.
        case accessibility3 = "UICTContentSizeCategoryAccessibilityXL"

        var label: String {
            switch self {
            case .large: "L"
            case .xxxLarge: "XXXL"
            case .accessibility3: "AX3"
            }
        }
    }

    /// The axes of the matrix. Each is a one-line switch: add a value to
    /// widen the pass.
    static let typeSizes = TypeSize.allCases
    static let darkModes = [false, true]
    // XCUITest can't toggle Increase Contrast, Reduce Transparency or
    // Reduce Motion in-process (they're `xcrun simctl ui` / Settings knobs
    // on the host), so the app stands them in from the launch environment
    // keys below (`Theme.LaunchAccessibility`). The full matrix leaves them
    // off to stay bounded; `accessibilityVariants` covers them on the main
    // screens. Add `true` here to widen the whole pass.
    static let increaseContrastModes = [false]
    static let reduceTransparencyModes = [false]
    static let reduceMotionModes = [false]

    /// Each accessibility setting on its own, at the default text size in
    /// both appearances, for the main screens (`captureMainScreens`).
    static var accessibilityVariants: [Configuration] {
        darkModes.flatMap { dark in
            [
                Configuration(typeSize: .large, dark: dark, increaseContrast: true, reduceTransparency: false, reduceMotion: false),
                Configuration(typeSize: .large, dark: dark, increaseContrast: false, reduceTransparency: true, reduceMotion: false),
                Configuration(typeSize: .large, dark: dark, increaseContrast: false, reduceTransparency: false, reduceMotion: true),
            ]
        }
    }

    /// Home with no game to show, so the page is its news feed alone
    /// (t_191edd79): each text size in both appearances, with every setting
    /// off. `testHomeFeedDominant` pins the clock and serves the fixtures.
    static var homeFeedVariants: [Configuration] {
        typeSizes.flatMap { typeSize in
            darkModes.map { dark in
                Configuration(typeSize: typeSize, dark: dark, increaseContrast: false, reduceTransparency: false, reduceMotion: false)
            }
        }
    }

    struct Configuration {
        var typeSize: TypeSize
        var dark: Bool
        var increaseContrast: Bool
        var reduceTransparency: Bool
        var reduceMotion: Bool

        /// Stamped on every screenshot, e.g. `AX3-dark-hc`.
        var name: String {
            var parts = [typeSize.label, dark ? "dark" : "light"]
            if increaseContrast { parts.append("hc") }
            if reduceTransparency { parts.append("rt") }
            if reduceMotion { parts.append("rm") }
            return parts.joined(separator: "-")
        }
    }

    static var matrix: [Configuration] {
        typeSizes.flatMap { typeSize in
            darkModes.flatMap { dark in
                increaseContrastModes.flatMap { increaseContrast in
                    reduceTransparencyModes.flatMap { reduceTransparency in
                        reduceMotionModes.map { reduceMotion in
                            Configuration(
                                typeSize: typeSize,
                                dark: dark,
                                increaseContrast: increaseContrast,
                                reduceTransparency: reduceTransparency,
                                reduceMotion: reduceMotion
                            )
                        }
                    }
                }
            }
        }
    }

    // MARK: Pass

    override func setUpWithError() throws {
        continueAfterFailure = true
        guard ProcessInfo.processInfo.environment["GLASSUI_SCREENSHOTS"] == "1" else {
            throw XCTSkip("Set GLASSUI_SCREENSHOTS=1 (TEST_RUNNER_GLASSUI_SCREENSHOTS=1 via xcodebuild) to run the GlassUI screenshot pass.")
        }
    }

    @MainActor
    func testScreenshotMatrix() throws {
        // Appearance is device-wide, so put it back for the tests after.
        let device = XCUIDevice.shared
        let originalAppearance = device.appearance
        defer { device.appearance = originalAppearance }

        for configuration in Self.matrix {
            device.appearance = configuration.dark ? .dark : .light
            let app = launch(configuration)
            captureScreens(app, configuration)
            app.terminate()
        }
    }

    /// The main screens under Increase Contrast, Reduce Transparency and
    /// Reduce Motion: the scrims, washes and placeholders that adapt to
    /// them (GlassUI 2c).
    @MainActor
    func testAccessibilityVariants() throws {
        let device = XCUIDevice.shared
        let originalAppearance = device.appearance
        defer { device.appearance = originalAppearance }

        for configuration in Self.accessibilityVariants {
            device.appearance = configuration.dark ? .dark : .light
            let app = launch(configuration)
            captureMainScreens(app, configuration)
            app.terminate()
        }
    }

    /// Home's feed-dominant layout (t_191edd79): the Chiefs, whose news the
    /// fixtures serve, on a day months before their first game
    /// (`HomeViewModel.launchNowKey`), so Live Now, Upcoming and Recent
    /// Results take no room and the news feed is the page.
    @MainActor
    func testHomeFeedDominant() throws {
        let device = XCUIDevice.shared
        let originalAppearance = device.appearance
        defer { device.appearance = originalAppearance }

        let fixtures = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("myTeamsTests")
            .appendingPathComponent("Fixtures")

        for configuration in Self.homeFeedVariants {
            device.appearance = configuration.dark ? .dark : .light
            let app = launch(configuration, environment: [
                "MYTEAMS_FAVORITES": "football/nfl:12",
                "MYTEAMS_FIXTURES_DIR": fixtures.path,
                // Mon, Jun 1, 2026, 12:00 UTC.
                "MYTEAMS_HOME_NOW": "1780315200",
            ])
            captureHomeFeed(app, configuration)
            app.terminate()
        }
    }

    /// `environment` is laid over the launch's own keys, so a pass can
    /// follow other favorites or serve fixtures.
    @MainActor
    private func launch(_ configuration: Configuration, environment: [String: String] = [:]) -> XCUIApplication {
        let app = XCUIApplication()
        // The four bundled teams: a fresh install follows none (t_afe5c297).
        // Read by Debug builds' `FavoritesStore.launchFavoritesKey`.
        app.launchEnvironment["MYTEAMS_FAVORITES"] = [
            "basketball/mens-college-basketball:2305",
            "football/nfl:12",
            "baseball/mlb:7",
            "soccer/usa.1:186",
        ].joined(separator: ",")
        app.launchEnvironment.merge(environment) { _, new in new }
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", configuration.typeSize.rawValue]
        // Read by the app's `Theme.LaunchAccessibility`.
        if configuration.increaseContrast {
            app.launchEnvironment["GLASSUI_INCREASE_CONTRAST"] = "1"
        }
        if configuration.reduceTransparency {
            app.launchEnvironment["GLASSUI_REDUCE_TRANSPARENCY"] = "1"
        }
        if configuration.reduceMotion {
            app.launchEnvironment["GLASSUI_REDUCE_MOTION"] = "1"
        }
        app.launch()
        return app
    }

    /// The main screens only: Home, the first team page, and its player and
    /// game sheets.
    @MainActor
    private func captureMainScreens(_ app: XCUIApplication, _ configuration: Configuration) {
        guard app.tabBars.buttons.firstMatch.waitForExistence(timeout: 10) else {
            XCTFail("\(configuration.name): the crest bar never appeared")
            return
        }
        captureHome(app, configuration)
        snapshot("team-page-1", configuration)

        // The cards scrolled under the bar, the crest and name pinned in
        // it (t_5478d64e); then back to the top for the sheets.
        app.swipeUp()
        snapshot("team-page-1-scrolled", configuration)
        app.swipeDown()
        app.swipeDown()

        capturePlayerSheet(app, configuration)
        captureGameSheet(app, configuration)
        captureScheduleCards(app, configuration)
    }

    /// Walks the screens reachable by identifier: Home, the first team
    /// page and its player, game, leaders and news sheets, a second team
    /// page, the team browser, a sport and a league in it, and Alerts.
    @MainActor
    private func captureScreens(_ app: XCUIApplication, _ configuration: Configuration) {
        let done = app.buttons["teamBrowser.done"]

        guard app.tabBars.buttons.firstMatch.waitForExistence(timeout: 10) else {
            XCTFail("\(configuration.name): the crest bar never appeared")
            return
        }
        captureHome(app, configuration)
        snapshot("team-page-1", configuration)

        // The cards scrolled under the bar, the crest and name pinned in
        // it (t_5478d64e); then back to the top for the sheets.
        app.swipeUp()
        snapshot("team-page-1-scrolled", configuration)
        app.swipeDown()
        app.swipeDown()

        captureSheets(app, configuration)
        // Scrolling down the page for the sheets minimized the tab bar.
        expandTabBar(app)

        let crests = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "teamPicker.team."))
        let second = crests.element(boundBy: 1)
        if second.waitForExistence(timeout: 5) {
            second.tap()
            snapshot("team-page-2", configuration)
        }

        // Teams are added from Settings, not the tab bar (t_fa6748f4).
        let gear = app.buttons["home.settings"]
        let addTeams = app.buttons["settings.addTeams"]
        guard gear.waitForExistence(timeout: 5) else {
            XCTFail("\(configuration.name): no Settings button on the team page")
            return
        }
        gear.tap()
        guard addTeams.waitForExistence(timeout: 5) else {
            XCTFail("\(configuration.name): Settings never opened")
            return
        }
        addTeams.tap()
        guard done.waitForExistence(timeout: 5) else {
            XCTFail("\(configuration.name): the team browser never opened")
            return
        }
        snapshot("team-browser", configuration)

        // A sport's leagues, then a league's teams, then back to the top
        // for Alerts.
        let sports = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "teamBrowser.sport."))
        let firstSport = sports.element(boundBy: 0)
        if firstSport.waitForExistence(timeout: 5) {
            firstSport.tap()
            let leagues = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "teamBrowser.league."))
            let firstLeague = leagues.element(boundBy: 0)
            if firstLeague.waitForExistence(timeout: 5) {
                snapshot("team-browser-sport", configuration)
                firstLeague.tap()
                let teams = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "teamBrowser.team."))
                _ = teams.firstMatch.waitForExistence(timeout: 10)
                snapshot("team-browser-league", configuration)
                app.teamBrowserBackButton.tap()
            }
            app.teamBrowserBackButton.tap()
        }

        let alerts = app.buttons["teamBrowser.alerts"]
        if alerts.waitForExistence(timeout: 5) {
            alerts.tap()
            if app.navigationBars["Alerts"].waitForExistence(timeout: 5) {
                snapshot("alerts-settings", configuration)
            }
        }
    }

    /// Home, where the app opens (t_0b94af11): whichever game sections
    /// have games at the top, then scrolled down the news feed under the
    /// tab bar (t_191edd79). At AX3 Live Now is a vertical list rather than
    /// a carousel. Then the first team's tab, for the team page passes
    /// after it.
    @MainActor
    private func captureHome(_ app: XCUIApplication, _ configuration: Configuration) {
        // The feed's header is always there; the game sections only with
        // games.
        let news = app.descendants(matching: .any)["home.section.news"].firstMatch
        if news.waitForExistence(timeout: 10) {
            snapshot("home", configuration)
            app.swipeUp()
            snapshot("home-scrolled", configuration)
            app.swipeUp()
            snapshot("home-headlines", configuration)
            // Back to the top, which brings back a bar the scroll
            // minimized.
            for _ in 0..<3 {
                app.swipeDown()
            }
        } else {
            XCTFail("\(configuration.name): the app didn't open on Home")
        }

        let crests = app.tabBars.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "teamPicker.team."))
        let first = crests.firstMatch
        // Home is the bar's first tab, the first team its second; by
        // position on a launch whose bar lost its identifiers.
        let firstTeam = first.waitForExistence(timeout: 5) ? first : app.tabBars.buttons.element(boundBy: 1)
        guard firstTeam.waitForExistence(timeout: 5) else {
            XCTFail("\(configuration.name): no team's tab after Home")
            return
        }
        firstTeam.tap()
    }

    /// Home as its news feed alone: the top, with the feed's stories
    /// straight under the bar, and scrolled down the feed.
    @MainActor
    private func captureHomeFeed(_ app: XCUIApplication, _ configuration: Configuration) {
        let row = app.buttons["home.news.row"].firstMatch
        guard row.waitForExistence(timeout: 15) else {
            XCTFail("\(configuration.name): Home's news feed never showed")
            return
        }
        snapshot("home-feed", configuration)
        app.swipeUp()
        snapshot("home-feed-scrolled", configuration)
    }

    /// The first team page's player, game and news sheets, each opened from
    /// its first card in view and closed again. A card that never loads
    /// (no network, an empty feed) skips its sheet rather than failing.
    @MainActor
    private func captureSheets(_ app: XCUIApplication, _ configuration: Configuration) {
        capturePlayerSheet(app, configuration)
        captureGameSheet(app, configuration)
        captureScheduleCards(app, configuration)
        captureLeadersSheet(app, configuration)

        if let article = firstHittable("news.article", in: app, swipes: 12) {
            article.tap()
            // Safari's own Done (labelled "Close" where it draws an xmark),
            // or the sheet's close button when the link isn't a web page.
            let safariDone = app.buttons.matching(NSPredicate(format: "label IN %@", ["Done", "Close"])).firstMatch
            let close = app.buttons["newsDetail.close"]
            if safariDone.waitForExistence(timeout: 10) || close.exists {
                snapshot("news-detail", configuration)
                (close.exists ? close : safariDone).tap()
            } else {
                XCTFail("\(configuration.name): the news sheet never opened")
            }
        }
    }

    /// The first roster card's player sheet, opened and closed again.
    @MainActor
    private func capturePlayerSheet(_ app: XCUIApplication, _ configuration: Configuration) {
        // The roster is the page's last section.
        guard let player = firstHittable("roster.player", in: app, swipes: 8) else { return }
        player.tap()
        let close = app.buttons["playerDetail.close"]
        if close.waitForExistence(timeout: 5) {
            snapshot("player-detail", configuration)
            close.tap()
        } else {
            XCTFail("\(configuration.name): the player sheet never opened")
        }
    }

    /// The first schedule card's game sheet, opened and closed again.
    @MainActor
    private func captureGameSheet(_ app: XCUIApplication, _ configuration: Configuration) {
        guard let game = firstHittable("schedule.game", in: app, swipes: 4) else { return }
        game.tap()
        // Best effort: the sheet zooming out of its card (X-13), or the
        // system's slide under Reduce Motion. Whatever frame the screenshot
        // lands on, it's mid-presentation or just past it.
        snapshot("game-detail-zoom", configuration)
        let close = app.buttons["gameDetail.close"]
        if close.waitForExistence(timeout: 5) {
            // Opens at the medium detent; the drag indicator is there
            // to take it to large.
            snapshot("game-detail", configuration)
            close.tap()
        } else {
            XCTFail("\(configuration.name): the game sheet never opened")
        }
    }

    /// The schedule carousel's cards (UI-3) in view: names on two lines
    /// rather than clipped, and the status pills over the team colour.
    @MainActor
    private func captureScheduleCards(_ app: XCUIApplication, _ configuration: Configuration) {
        guard firstHittable("schedule.game", in: app, swipes: 4) != nil else { return }
        snapshot("schedule-cards", configuration)
    }

    /// The league leaders sheet, opened from the leaders section's header
    /// button and closed again: its season shows as the title's subtitle
    /// (LL-3). Skipped if the section never shows the button.
    @MainActor
    private func captureLeadersSheet(_ app: XCUIApplication, _ configuration: Configuration) {
        guard let leaders = firstHittable("leaders.league", in: app, swipes: 6) else { return }
        leaders.tap()
        let close = app.buttons["leagueLeaders.close"]
        if close.waitForExistence(timeout: 5) {
            snapshot("league-leaders", configuration)
            close.tap()
        } else {
            XCTFail("\(configuration.name): the leaders sheet never opened")
        }
    }

    /// Brings the system tab bar back to full size if scrolling down the
    /// page minimized it: scrolling back up does, as in the system's apps.
    @MainActor
    private func expandTabBar(_ app: XCUIApplication) {
        // A minimized bar keeps only the selected tab, the first team's:
        // the second team's (after Home and the first) is back once the
        // bar is.
        let secondTab = app.tabBars.buttons.element(boundBy: 2)
        for _ in 0..<3 where !secondTab.isHittable {
            app.swipeDown()
        }
    }

    /// The first element whose identifier starts with `identifier` that's
    /// on screen and tappable, scrolling the page up to `swipes` times to
    /// bring one into view. A prefix, since cards carry their item's id
    /// ("roster.player.<id>", "schedule.game.<id>").
    @MainActor
    private func firstHittable(_ identifier: String, in app: XCUIApplication, swipes: Int = 0) -> XCUIElement? {
        let matches = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", identifier))
        guard matches.firstMatch.waitForExistence(timeout: 10) else { return nil }
        for attempt in 0...swipes {
            if attempt > 0 {
                app.swipeUp()
            }
            if let element = matches.allElementsBoundByIndex.first(where: { $0.isHittable }) {
                return element
            }
        }
        return nil
    }

    @MainActor
    private func snapshot(_ screen: String, _ configuration: Configuration) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "\(screen)__\(configuration.name)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
