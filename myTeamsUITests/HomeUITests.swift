//
//  HomeUITests.swift
//  myTeamsUITests
//
//  Created by Stephen Rector on 10/6/26.
//  Copyright © 2026 Stephen Rector. All rights reserved.
//

import XCTest

/// The Home tab (t_0b94af11): first in the bar, where the app opens, with
/// the way to Settings. Its page leads with the hero, which pages across
/// the favorites by its chips, then This Week's games, My Teams, Around
/// Your Leagues and the favorites' news feed. Keyed on accessibility
/// identifiers; the week tests pin Home's clock (`MYTEAMS_HOME_NOW`)
/// against the Chiefs' fixture season, so This Week holds the same games
/// whenever they run.
final class HomeUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// The four bundled teams, as `TeamRef.id`s: they resolve from the app
    /// bundle, with no catalog to load.
    private static let bundledTeams = [
        "basketball/mens-college-basketball:2305",
        "football/nfl:12",
        "baseball/mlb:7",
        "soccer/usa.1:186",
    ].joined(separator: ",")

    /// The Chiefs alone: the one bundled team whose news the fixtures
    /// serve (`chiefs_news`), and a season (`chiefs_schedule`) whose dates
    /// the week tests are pinned against.
    private static let chiefs = "football/nfl:12"

    /// Sat, Sep 26, 2026, 12:00 UTC, in the Chiefs' fixture season: This
    /// Week runs from that day to Oct 3. Last played Sep 21 (401872945,
    /// final, five days back, before it); next Sep 27 (401872952, in it)
    /// then Oct 4 (401872976, past it). No scoreboard is served, so nothing
    /// is live.
    private static let midSeason = "1790424000"

    /// Mon, Sep 21, 2026, 03:20 UTC, three hours after the Chiefs and the
    /// Colts kicked off, a game the fixture lists as final: still the day
    /// of the game in any time zone but those three hours short of
    /// midnight at kick-off, so This Week holds that result (401872945)
    /// among today's games, and the next game (401872952), but not the
    /// Sep 15 result (401872931) or the Oct 4 game (401872976).
    private static let nightOfResult = "1789960800"

    /// Mon, Jun 1, 2026, 12:00 UTC: months before the Chiefs' first game,
    /// so This Week has nothing to show.
    private static let offSeason = "1780315200"

    /// Home's sections on `midSeason` in the default layout, top to bottom.
    /// Around Your Leagues shows for the Chiefs' NFL: the fixtures serve no
    /// scoreboard, so its league loads, then offers a retry.
    private static let sections = [
        "home.section.week",
        "home.section.myTeams",
        "home.section.leagues",
        "home.section.news",
    ]

    /// The app opens on Home, not on a team's page: Home's tab is selected,
    /// its bar is titled "Home", and no team page is on screen.
    @MainActor
    func testLaunchLandsOnHome() throws {
        let app = launchWithFixtures()

        let home = homeTab(app)
        XCTAssertTrue(home.waitForExistence(timeout: 10), "No Home tab in the bar.")
        XCTAssertTrue(home.isSelected, "The app didn't open on Home.")
        // First in the bar, before the teams.
        XCTAssertEqual(app.tabBars.buttons.element(boundBy: 0).label, home.label)

        XCTAssertTrue(app.navigationBars["Home"].waitForExistence(timeout: 5), "Home's bar isn't titled Home.")
        XCTAssertFalse(app.descendants(matching: .any)["teamPage.header"].exists, "A team's page is on screen.")
    }

    /// Home's identifiers are there: the page, the hero leading with the
    /// next game, the sections in order with a tile for the favorite, and
    /// the Settings gear in its bar.
    @MainActor
    func testHomeShowsItsSections() throws {
        let app = launchWithFixtures(following: Self.chiefs, now: Self.midSeason)
        XCTAssertTrue(homeTab(app).waitForExistence(timeout: 10))

        XCTAssertTrue(element("home.page", in: app).waitForExistence(timeout: 10), "Home's page never showed.")
        XCTAssertTrue(app.buttons["home.settings"].exists, "No Settings button in Home's bar.")
        XCTAssertTrue(element("home.hero", in: app).waitForExistence(timeout: 10), "No hero at the top of Home.")
        XCTAssertTrue(app.buttons["home.hero.details"].waitForExistence(timeout: 10), "The hero has no next game to open.")

        for identifier in Self.sections {
            let section = element(identifier, in: app)
            // The page scrolls; the lower sections may need bringing up.
            for _ in 0..<6 where !section.exists {
                app.swipeUp()
            }
            XCTAssertTrue(section.waitForExistence(timeout: 10), "No \(identifier) on Home.")
        }
        XCTAssertTrue(app.buttons["home.myTeams.\(Self.chiefs)"].exists, "No tile for the Chiefs in My Teams.")

        // Top to bottom, as laid out: back to the top and read their
        // frames together.
        for _ in 0..<6 {
            app.swipeDown()
        }
        let laidOut = Self.sections.map { element($0, in: app).frame.minY }
        XCTAssertEqual(laidOut, laidOut.sorted(), "Home's sections are out of order.")
        // At the foot of the page.
        let customize = app.buttons["home.customize"]
        for _ in 0..<8 where !customize.exists {
            app.swipeUp()
        }
        XCTAssertTrue(customize.exists, "No Customize Home at the foot of the page.")
    }

    /// With more than one favorite the hero has a chip for each, one of
    /// them selected, and tapping another selects it.
    @MainActor
    func testHeroChipsPickATeam() throws {
        let app = launchWithFixtures(now: Self.midSeason)
        XCTAssertTrue(element("home.hero", in: app).waitForExistence(timeout: 10), "No hero at the top of Home.")

        let chips = Self.bundledTeams.split(separator: ",").map { app.buttons["home.chip.\($0)"] }
        for chip in chips {
            XCTAssertTrue(chip.waitForExistence(timeout: 10), "A favorite has no chip in the hero.")
        }
        XCTAssertEqual(chips.filter { $0.isSelected }.count, 1, "The hero opened on no one team.")

        let other = try XCTUnwrap(chips.first { !$0.isSelected })
        other.tap()
        XCTAssertTrue(waitSelected(other), "Tapping a chip didn't select its team.")
        XCTAssertEqual(chips.filter { $0.isSelected }.count, 1, "Two chips are selected.")
    }

    /// This Week runs from today to seven days on, a row a game: tomorrow's
    /// is there and opens its sheet; the game eight days on and the result
    /// five days back are past its ends.
    @MainActor
    func testThisWeekListsTheNextGame() throws {
        let app = launchWithFixtures(following: Self.chiefs, now: Self.midSeason)

        XCTAssertTrue(element("home.section.week", in: app).waitForExistence(timeout: 15), "No This Week on Home.")
        let tomorrow = app.buttons["home.upcoming.401872952"]
        XCTAssertTrue(tomorrow.waitForExistence(timeout: 10), "Tomorrow's game isn't in This Week.")
        XCTAssertFalse(app.buttons["home.upcoming.401872976"].exists, "A game eight days on is in This Week.")
        XCTAssertFalse(app.buttons["home.result.401872945"].exists, "A result five days back is in This Week.")
        XCTAssertFalse(element("home.week.empty", in: app).exists, "This Week says it has no games.")

        for _ in 0..<3 where !tomorrow.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(tomorrow.isHittable, "Tomorrow's game never scrolled into view.")
        let close = app.buttons["gameDetail.close"]
        // On a cold launch the page can redraw under the first tap.
        for _ in 0..<3 where !close.exists {
            tomorrow.tap()
            _ = close.waitForExistence(timeout: 5)
        }
        XCTAssertTrue(close.exists, "A row of This Week didn't open its game.")
    }

    /// A game played today is a result row among This Week's: the night of
    /// the Colts game its final is there, and the next game is in the same
    /// list. The Sep 15 result, six days back, is not.
    @MainActor
    func testThisWeekShowsResults() throws {
        let app = launchWithFixtures(following: Self.chiefs, now: Self.nightOfResult)

        XCTAssertTrue(element("home.section.week", in: app).waitForExistence(timeout: 15), "No This Week on Home.")
        XCTAssertTrue(app.buttons["home.result.401872945"].waitForExistence(timeout: 10), "Today's result isn't in This Week.")
        XCTAssertFalse(app.buttons["home.upcoming.401872945"].exists, "A result showed as a game to come.")
        XCTAssertFalse(app.buttons["home.result.401872931"].exists, "A result six days back is in This Week.")

        XCTAssertTrue(app.buttons["home.upcoming.401872952"].exists, "The next game isn't in This Week with the result.")
        XCTAssertFalse(app.buttons["home.upcoming.401872976"].exists, "A game two weeks on is in This Week.")
    }

    /// With no game this week, This Week is one line and the news is still
    /// there below it, its stories there to open, the rest behind More
    /// News.
    @MainActor
    func testNewsFeedWithoutGames() throws {
        let app = launchWithFixtures(following: Self.chiefs, now: Self.offSeason)

        XCTAssertTrue(element("home.section.week", in: app).waitForExistence(timeout: 15), "No This Week on Home.")
        XCTAssertTrue(element("home.week.empty", in: app).waitForExistence(timeout: 10), "This Week didn't say it has no games.")
        let weekGames = app.buttons.matching(NSPredicate(
            format: "identifier BEGINSWITH %@ OR identifier BEGINSWITH %@ OR identifier BEGINSWITH %@",
            "home.upcoming.", "home.result.", "home.live."
        ))
        XCTAssertEqual(weekGames.count, 0, "This Week showed games in the off-season.")

        let news = element("home.section.news", in: app)
        for _ in 0..<6 where !news.exists {
            app.swipeUp()
        }
        XCTAssertTrue(news.waitForExistence(timeout: 15), "No news feed on Home.")
        let row = app.buttons["home.news.row"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10), "The news feed has no stories.")
        for _ in 0..<6 where !row.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(row.isHittable, "The feed's first story never scrolled into view.")

        // The section shows at most five stories (H5); the rest wait
        // behind More News beneath them, which shows them in place.
        let shownCount = app.buttons.matching(identifier: "home.news.row").count
        XCTAssertLessThanOrEqual(shownCount, 5, "Home's news showed more than five stories before More News.")
        let more = app.buttons["home.news.more"]
        XCTAssertTrue(more.waitForExistence(timeout: 5), "No More News on Home.")
        for _ in 0..<6 where !more.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(more.isHittable, "More News never scrolled into view.")
        more.tap()
        XCTAssertTrue(app.buttons["home.news.row"].firstMatch.waitForExistence(timeout: 5), "The feed ran out of stories.")
        XCTAssertGreaterThan(
            app.buttons.matching(identifier: "home.news.row").count, shownCount,
            "More News didn't show the rest of the stories."
        )
    }

    /// Around Your Leagues is on the page, with the Chiefs' league and the
    /// Today | This Week menu in its header, which switches the scope in
    /// place; the league is the NFL's whether its board has answered or
    /// not.
    @MainActor
    func testAroundYourLeaguesShows() throws {
        let app = launchWithFixtures(following: Self.chiefs, now: Self.midSeason)
        XCTAssertTrue(element("home.page", in: app).waitForExistence(timeout: 10), "Home's page never showed.")

        let section = element("home.section.leagues", in: app)
        for _ in 0..<6 where !section.exists {
            app.swipeUp()
        }
        XCTAssertTrue(section.waitForExistence(timeout: 10), "No Around Your Leagues on Home.")
        let league = element("home.leagues.league.football/nfl", in: app)
        XCTAssertTrue(league.waitForExistence(timeout: 10), "No NFL in Around Your Leagues.")

        let scope = element("home.leagues.scope", in: app)
        XCTAssertTrue(scope.waitForExistence(timeout: 5), "No Today | This Week menu in the section's header.")
        for _ in 0..<3 where !scope.isHittable {
            app.swipeUp()
        }
        if scope.isHittable {
            scope.tap()
            let week = app.buttons["This Week"].firstMatch
            XCTAssertTrue(week.waitForExistence(timeout: 5), "The scope menu didn't open.")
            week.tap()
            XCTAssertTrue(waitValue(of: scope, "This Week"), "This Week didn't take.")
            XCTAssertTrue(league.waitForExistence(timeout: 10), "The NFL went with the scope.")
            // Back to Today, the default, for the tests after.
            scope.tap()
            let today = app.buttons["Today"].firstMatch
            XCTAssertTrue(today.waitForExistence(timeout: 5), "The scope menu didn't open again.")
            today.tap()
            XCTAssertTrue(waitValue(of: scope, "Today"), "Today didn't take.")
        }
    }

    /// Settings' Home row opens Customize Home, Around Your Leagues'
    /// settings among its sections.
    @MainActor
    func testSettingsOpensCustomizeHome() throws {
        let app = launchWithFixtures(following: Self.chiefs, now: Self.midSeason)
        let gear = app.buttons["home.settings"]
        XCTAssertTrue(gear.waitForExistence(timeout: 10), "No Settings button in Home's bar.")

        let homeRow = app.buttons["settings.home"]
        // On a cold launch the bar can redraw under the first tap.
        for _ in 0..<3 where !homeRow.exists {
            gear.tap()
            _ = homeRow.waitForExistence(timeout: 5)
        }
        XCTAssertTrue(homeRow.exists, "Settings never opened, or has no Home row.")
        homeRow.tap()

        XCTAssertTrue(element("home.customize.leagues", in: app).waitForExistence(timeout: 5), "Customize Home didn't open from Settings.")
        let nflSwitch = element("home.customize.league.football/nfl", in: app)
        for _ in 0..<4 where !nflSwitch.exists {
            app.swipeUp()
        }
        XCTAssertTrue(nflSwitch.waitForExistence(timeout: 5), "No switch for the Chiefs' league in Customize Home.")
    }

    /// Home's gear opens Settings, the way to alerts and teams from where
    /// the app opens.
    @MainActor
    func testHomeOpensSettings() throws {
        let app = launchWithFixtures()
        let gear = app.buttons["home.settings"]
        XCTAssertTrue(gear.waitForExistence(timeout: 10), "No Settings button in Home's bar.")

        let alerts = app.buttons["settings.alerts"]
        // On a cold launch the bar can redraw under the first tap.
        for _ in 0..<3 where !alerts.exists {
            gear.tap()
            _ = alerts.waitForExistence(timeout: 5)
        }
        XCTAssertTrue(alerts.exists, "Settings never opened from Home.")
    }

    /// Settings' Theme row opens the theme screen, which holds the one
    /// palette picker; Settings' own list doesn't.
    @MainActor
    func testSettingsOpensTheme() throws {
        let app = launchWithFixtures()
        let gear = app.buttons["home.settings"]
        XCTAssertTrue(gear.waitForExistence(timeout: 10), "No Settings button in Home's bar.")

        let themeRow = app.buttons["settings.theme"]
        // On a cold launch the bar can redraw under the first tap.
        for _ in 0..<3 where !themeRow.exists {
            gear.tap()
            _ = themeRow.waitForExistence(timeout: 5)
        }
        XCTAssertTrue(themeRow.exists, "Settings never opened, or has no Theme row.")

        let current = element("settings.theme.current", in: app)
        XCTAssertFalse(current.exists, "The theme is still in Settings' own list.")
        for _ in 0..<3 where !current.exists {
            themeRow.tap()
            _ = current.waitForExistence(timeout: 5)
        }
        XCTAssertTrue(current.exists, "The Theme row never opened the theme screen.")
        XCTAssertFalse(element("settings.brandAccent.current", in: app).exists, "The old accent grid is still there.")

        // The grid's last tile: scrolled to only if it isn't in view.
        let graphite = element("settings.theme.graphite", in: app)
        for _ in 0..<4 where !graphite.exists || !graphite.isHittable {
            app.swipeUp()
            _ = graphite.waitForExistence(timeout: 2)
        }
        XCTAssertTrue(graphite.exists, "The theme screen has no Graphite tile.")
        XCTAssertTrue(element("settings.theme.classic", in: app).exists, "The theme screen has no Classic tile.")
    }

    /// A launch that asks for onboarding (`ThemeOnboarding.launchKey`)
    /// opens on the walkthrough's first page; swiping and Next step
    /// through its pages, the last offering Get Started, which hands off
    /// to the theme step; Continue there closes the sheet.
    @MainActor
    func testWalkthroughStepsToThemeStep() throws {
        let app = launch(environment: ["MYTEAMS_ONBOARDING": "1"])
        let skip = app.buttons["onboarding.walkthrough.skip"]
        XCTAssertTrue(skip.waitForExistence(timeout: 10), "The walkthrough never showed.")
        XCTAssertTrue(waitOnScreen(element("onboarding.walkthrough.page.1", in: app), in: app), "The walkthrough didn't open on its first page.")

        // Swiped to the second page.
        element("onboarding.walkthrough.page.1", in: app).swipeLeft()
        XCTAssertTrue(waitOnScreen(element("onboarding.walkthrough.page.2", in: app), in: app), "A swipe didn't turn to the second page.")
        XCTAssertFalse(app.buttons["onboarding.walkthrough.getStarted"].exists, "Get Started before the last page.")

        // Next to the last.
        let next = app.buttons["onboarding.walkthrough.next"]
        XCTAssertTrue(next.exists, "No Next on the second page.")
        next.tap()
        XCTAssertTrue(waitOnScreen(element("onboarding.walkthrough.page.3", in: app), in: app), "Next didn't turn to the last page.")
        XCTAssertTrue(skip.exists, "Skip went missing on the last page.")

        let getStarted = app.buttons["onboarding.walkthrough.getStarted"]
        XCTAssertTrue(getStarted.waitForExistence(timeout: 5), "No Get Started on the last page.")
        XCTAssertFalse(next.exists, "Next on the last page.")
        getStarted.tap()

        let continueButton = app.buttons["onboarding.theme.continue"]
        XCTAssertTrue(continueButton.waitForExistence(timeout: 5), "Get Started didn't hand off to the theme step.")
        XCTAssertTrue(skip.waitForNonExistence(timeout: 5), "The walkthrough stayed under the theme step.")
        continueButton.tap()
        XCTAssertTrue(continueButton.waitForNonExistence(timeout: 5), "Continue didn't close onboarding.")
        XCTAssertTrue(app.buttons["home.settings"].waitForExistence(timeout: 5))
    }

    /// The walkthrough's Skip goes straight to the theme step, from its
    /// first page.
    @MainActor
    func testWalkthroughSkipsToThemeStep() throws {
        let app = launch(environment: ["MYTEAMS_ONBOARDING": "1"])
        let skip = app.buttons["onboarding.walkthrough.skip"]
        XCTAssertTrue(skip.waitForExistence(timeout: 10), "The walkthrough never showed.")
        skip.tap()

        XCTAssertTrue(app.buttons["onboarding.theme.continue"].waitForExistence(timeout: 5), "Skip didn't go to the theme step.")
        XCTAssertFalse(element("onboarding.walkthrough.page.1", in: app).exists, "The walkthrough stayed up.")
    }

    /// Past the walkthrough, the theme step shows over Home, with every
    /// palette, Continue pinned below the grid; Skip closes it. (That it
    /// never comes back is `BrandThemeTests`'.)
    @MainActor
    func testThemeOnboardingSkips() throws {
        let app = launch(environment: ["MYTEAMS_ONBOARDING": "1"])
        let walkthroughSkip = app.buttons["onboarding.walkthrough.skip"]
        XCTAssertTrue(walkthroughSkip.waitForExistence(timeout: 10), "The walkthrough never showed.")
        walkthroughSkip.tap()

        let skip = app.buttons["onboarding.theme.skip"]
        XCTAssertTrue(skip.waitForExistence(timeout: 10), "The theme step never showed.")
        XCTAssertTrue(element("onboarding.theme.classic", in: app).waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["onboarding.theme.continue"].exists, "No Continue on the theme step.")

        // The grid's last tile: scrolled to only if it isn't in view.
        let graphite = element("onboarding.theme.graphite", in: app)
        for _ in 0..<4 where !graphite.exists || !graphite.isHittable {
            app.swipeUp()
            _ = graphite.waitForExistence(timeout: 2)
        }
        XCTAssertTrue(graphite.exists, "The theme step has no Graphite tile.")

        skip.tap()
        XCTAssertTrue(skip.waitForNonExistence(timeout: 5), "Skip didn't close the theme step.")
        XCTAssertTrue(app.buttons["home.settings"].waitForExistence(timeout: 5))
    }

    /// With no favorites Home is the only tab, and its empty state's "Add
    /// your first team" opens the team browser.
    @MainActor
    func testFirstRunAddsFirstTeam() throws {
        let app = launch(following: "none")

        let addTeams = app.buttons["home.addTeams"]
        XCTAssertTrue(addTeams.waitForExistence(timeout: 10), "No Add your first team on an empty Home.")
        XCTAssertFalse(app.tabBars.firstMatch.exists, "An empty Home shows a tab bar (H9).")

        let done = app.buttons["teamBrowser.done"]
        for _ in 0..<3 where !done.exists {
            addTeams.tap()
            _ = done.waitForExistence(timeout: 5)
        }
        XCTAssertTrue(done.exists, "Add your first team never opened the team browser.")
    }

    // MARK: Helpers

    /// Waits for `element` to carry the selected trait.
    @MainActor
    private func waitSelected(_ element: XCUIElement, timeout: TimeInterval = 5) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        repeat {
            if element.exists, element.isSelected {
                return true
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        } while Date() < deadline
        return false
    }

    /// Waits for `element`'s accessibility value to read `value`.
    @MainActor
    private func waitValue(of element: XCUIElement, _ value: String, timeout: TimeInterval = 5) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        repeat {
            if element.exists, element.value as? String == value {
                return true
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        } while Date() < deadline
        return false
    }

    /// Home's tab, by its identifier, or by its label on a launch whose bar
    /// lost its identifiers (as `myTeamsUITests.teamTabs` explains).
    @MainActor
    private func homeTab(_ app: XCUIApplication) -> XCUIElement {
        let byID = app.tabBars.buttons["teamPicker.home"]
        return byID.exists ? byID : app.tabBars.buttons["Home"]
    }

    @MainActor
    private func element(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)[identifier].firstMatch
    }

    /// Waits for `element` to be in view: centred in the window, not just
    /// in the hierarchy, as a paged view's neighbouring pages are.
    @MainActor
    private func waitOnScreen(_ element: XCUIElement, in app: XCUIApplication, timeout: TimeInterval = 5) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        repeat {
            if element.exists {
                let frame = element.frame
                if app.windows.firstMatch.frame.contains(CGPoint(x: frame.midX, y: frame.midY)) {
                    return true
                }
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        } while Date() < deadline
        return false
    }

    /// The app, following `favorites` in place of whatever an earlier test
    /// left stored (`FavoritesStore.launchFavoritesKey`, read by Debug
    /// builds).
    @MainActor
    private func launch(following favorites: String = bundledTeams, environment: [String: String] = [:]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["MYTEAMS_FAVORITES"] = favorites
        app.launchEnvironment.merge(environment) { _, new in new }
        app.launch()
        return app
    }

    /// The app, serving its ESPN requests from the unit tests' captured
    /// documents (`FixtureTransport`), so Home's feeds answer without the
    /// network. See `myTeamsUITests.launchWithFixtures`. `now`, in seconds
    /// since 1970, pins Home's clock (`HomeViewModel.launchNowKey`).
    @MainActor
    private func launchWithFixtures(following favorites: String = bundledTeams, now: String? = nil) -> XCUIApplication {
        let fixtures = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("myTeamsTests")
            .appendingPathComponent("Fixtures")
        XCTAssertTrue(FileManager.default.fileExists(atPath: fixtures.path), "No fixtures at \(fixtures.path)")
        var environment = ["MYTEAMS_FIXTURES_DIR": fixtures.path]
        if let now {
            environment["MYTEAMS_HOME_NOW"] = now
        }
        return launch(following: favorites, environment: environment)
    }
}
