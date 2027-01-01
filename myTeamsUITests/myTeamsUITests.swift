//
//  myTeamsUITests.swift
//  myTeamsUITests
//
//  Created by Stephen Rector on 1/23/20.
//  Copyright © 2020 Stephen Rector. All rights reserved.
//

import XCTest

final class myTeamsUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// Switches teams from the crest bar. Keyed on accessibility
    /// identifiers and the selected trait rather than team names, so it
    /// holds whichever teams are followed, as long as there are two.
    @MainActor
    func testCrestBarSwitchesTeams() throws {
        let app = launchWithFixtures()

        // The system tab bar: Home, then a tab per favorite; teams are
        // added from Settings (t_fa6748f4).
        let crests = teamTabs(app)
        XCTAssertTrue(crests.firstMatch.waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["teamPicker.edit"].exists, "The tab bar still has a Teams tab.")
        XCTAssertTrue(
            crests.element(boundBy: 1).waitForExistence(timeout: 10),
            "Needs two followed teams; the launch follows four."
        )
        let first = pinnedTab(crests.element(boundBy: 0), in: app)
        let second = pinnedTab(crests.element(boundBy: 1), in: app)

        // The app opens on Home (t_0b94af11), no team selected.
        XCTAssertTrue(homeTab(app).isSelected)
        XCTAssertFalse(first.isSelected)
        XCTAssertFalse(second.isSelected)

        first.tap()
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        XCTAssertTrue(first.isSelected)
        XCTAssertFalse(homeTab(app).isSelected)

        second.tap()

        XCTAssertTrue(second.waitForExistence(timeout: 5))
        XCTAssertTrue(second.isSelected)
        XCTAssertFalse(first.isSelected)
    }

    /// Drills the team browser from a sport to a league to its teams and
    /// back, keyed on row identifiers. Basketball lists the NBA.
    @MainActor
    func testBrowserDrillsDownSportToLeague() throws {
        let app = launch()
        openTeamBrowser(app)

        let basketball = app.buttons["teamBrowser.sport.basketball"]
        XCTAssertTrue(basketball.waitForExistence(timeout: 5))
        basketball.tap()

        let nba = app.buttons["teamBrowser.league.NBA"]
        XCTAssertTrue(nba.waitForExistence(timeout: 5))
        nba.tap()

        // The league's teams; with no network and no cache the league can
        // be empty, so the toggle is checked only when a row loads.
        let teams = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "teamBrowser.team."))
        let team = teams.firstMatch
        if team.waitForExistence(timeout: 15) {
            let row = app.buttons[team.identifier]
            let wasFollowed = row.isSelected
            row.tap()
            dismissNotificationPrompt()
            XCTAssertTrue(row.wait(for: \.isSelected, toEqual: !wasFollowed, timeout: 5))
            // Put the favorites back as they were.
            row.tap()
            dismissNotificationPrompt()
            XCTAssertTrue(row.wait(for: \.isSelected, toEqual: wasFollowed, timeout: 5))
        }

        // Back to the leagues, then the sports.
        app.teamBrowserBackButton.tap()
        XCTAssertTrue(nba.waitForExistence(timeout: 5))
        app.teamBrowserBackButton.tap()
        XCTAssertTrue(basketball.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["teamBrowser.done"].exists)
    }

    /// Searches every sport from the browser's first page. The league
    /// catalogs are served from fixtures, so the NBA's always lists the
    /// Lakers.
    @MainActor
    func testBrowserSearchFindsTeams() throws {
        let app = launchWithFixtures()
        openTeamBrowser(app)

        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5), "No search field on screen.")
        field.tap()
        field.typeText("Lakers")

        // Search replaces the sports list.
        let lakers = app.buttons["teamBrowser.team.basketball/nba:13"].firstMatch
        XCTAssertTrue(lakers.waitForExistence(timeout: 20), "The NBA catalog fixture's Lakers never showed.")
        XCTAssertFalse(app.buttons["teamBrowser.sport.basketball"].exists)
    }

    /// Search finds a team nobody follows and opens its full page, with
    /// the Follow button in its bar. The league catalogs are served from
    /// fixtures, so the NBA's always lists the Lakers; the launch follows
    /// the four bundled teams, none of them the Lakers.
    ///
    /// Search is a button in Home's bar on an iPhone, where the tab bar's
    /// five slots go to Home and the four teams with no "More", and the
    /// search tab on an iPad.
    @MainActor
    func testSearchTabOpensTeamPage() throws {
        let app = launchWithFixtures()
        XCTAssertTrue(teamTabs(app).firstMatch.waitForExistence(timeout: 10), "No tab bar: the launch follows four teams.")

        let fromHomeBar = app.buttons["home.search"].waitForExistence(timeout: 5)
        if fromHomeBar {
            XCTAssertEqual(teamTabs(app).count, 4, "Not every followed team has a tab in the bar.")
            XCTAssertFalse(app.tabBars.buttons[Self.moreTabLabel].exists, "Four teams still leave a More tab in the bar.")
        }

        // On a cold launch the bar can redraw under the first tap.
        let field = app.searchFields.firstMatch
        for _ in 0..<3 where !field.exists {
            let tab = searchTab(app)
            XCTAssertTrue(tab.waitForExistence(timeout: 5), "No way to Search: no button in Home's bar, no search tab.")
            tab.tap()
            _ = field.waitForExistence(timeout: 5)
        }
        XCTAssertTrue(field.exists, "Search has no search field.")
        if fromHomeBar {
            XCTAssertTrue(app.buttons["search.close"].exists, "Search over the tabs has no close button.")
        }
        // Before typing: the sports to browse, as the team browser has.
        XCTAssertTrue(app.buttons["teamBrowser.sport.basketball"].waitForExistence(timeout: 5), "No Browse by Sport on the search tab.")

        field.tap()
        field.typeText("Lakers")

        let lakersID = "basketball/nba:13"
        let result = app.buttons["search.result.\(lakersID)"].firstMatch
        XCTAssertTrue(result.waitForExistence(timeout: 20), "The NBA catalog fixture's Lakers never showed.")
        // Its follow control, unfollowed: the Lakers aren't followed.
        let rowFollow = app.buttons["search.follow.\(lakersID)"].firstMatch
        XCTAssertTrue(rowFollow.exists, "The result has no follow control.")
        XCTAssertTrue(rowFollow.label.hasPrefix("Follow "), "The Lakers read as followed: \(rowFollow.label)")

        result.tap()

        let header = app.descendants(matching: .any)["teamPage.header"].firstMatch
        XCTAssertTrue(header.waitForExistence(timeout: 10), "The Lakers' page never opened.")
        XCTAssertTrue(header.label.contains("Lakers"), "Another team's page opened: \(header.label)")
        let follow = app.buttons["teamPage.follow"].firstMatch
        XCTAssertTrue(follow.waitForExistence(timeout: 5), "No Follow button on a team that isn't followed.")
        XCTAssertTrue(follow.label.hasPrefix("Follow "), "The page's button doesn't offer to follow: \(follow.label)")
        XCTAssertTrue(app.buttons["home.settings"].exists, "No Settings beside the Follow button.")
    }

    /// A first launch shows no teams, only Home's "Add your first team"
    /// (t_afe5c297, t_0b94af11): no favorites are followed by default, and
    /// no sheet opens over the home screen. Its button opens the team
    /// browser.
    @MainActor
    func testFreshLaunchShowsAddTeams() throws {
        let app = launch(following: Self.noTeams)

        let addTeams = app.buttons["home.addTeams"]
        XCTAssertTrue(addTeams.waitForExistence(timeout: 10), "No Add Teams on the empty home screen.")
        XCTAssertFalse(app.buttons["teamBrowser.done"].exists, "A sheet opened over the home screen at launch.")
        XCTAssertEqual(teamTabs(app).count, 0, "A fresh launch follows a team.")

        // On a cold launch the screen can redraw under the first tap.
        for _ in 0..<3 where !app.buttons["teamBrowser.done"].exists {
            addTeams.tap()
            _ = app.buttons["teamBrowser.done"].waitForExistence(timeout: 5)
        }
        XCTAssertTrue(app.buttons["teamBrowser.done"].exists, "Add Teams never opened the team browser.")
        XCTAssertTrue(app.buttons["teamBrowser.sport.basketball"].waitForExistence(timeout: 5))
    }

    /// A first launch that follows no team ends onboarding on Pick Your
    /// Teams (O5), after the theme step: its Done is disabled until a team
    /// is picked, the sports are there to browse, and Skip lands on Home's
    /// empty state. (With teams followed, the theme step ends it, as
    /// `HomeUITests`' onboarding tests show.)
    @MainActor
    func testOnboardingEndsOnTeamsStep() throws {
        let app = launch(following: Self.noTeams, environment: ["MYTEAMS_ONBOARDING": "1"])

        let walkthroughSkip = app.buttons["onboarding.walkthrough.skip"]
        XCTAssertTrue(walkthroughSkip.waitForExistence(timeout: 10), "The walkthrough never showed.")
        walkthroughSkip.tap()

        let themeContinue = app.buttons["onboarding.theme.continue"]
        XCTAssertTrue(themeContinue.waitForExistence(timeout: 5), "Skip didn't go to the theme step.")
        themeContinue.tap()

        let done = app.buttons["onboarding.teams.done"]
        XCTAssertTrue(done.waitForExistence(timeout: 5), "Following no team, the theme step didn't hand off to Pick Your Teams.")
        XCTAssertFalse(done.isEnabled, "Done is enabled with no team picked.")
        XCTAssertTrue(app.buttons["teamBrowser.sport.basketball"].waitForExistence(timeout: 5), "Pick Your Teams has no sports to browse.")
        XCTAssertFalse(app.buttons["teamBrowser.done"].exists, "Pick Your Teams kept the browser's checkmark.")

        let skip = app.buttons["onboarding.teams.skip"]
        XCTAssertTrue(skip.exists, "No Skip on Pick Your Teams.")
        skip.tap()
        XCTAssertTrue(done.waitForNonExistence(timeout: 5), "Skip didn't close onboarding.")
        XCTAssertTrue(app.buttons["home.addTeams"].waitForExistence(timeout: 5), "Skip didn't land on Home's empty state.")
    }

    /// The four bundled teams, as `TeamRef.id`s: they resolve from the app
    /// bundle, with no catalog to load. A fresh install follows none, so
    /// launches that need teams name them.
    private static let bundledTeams = [
        "basketball/mens-college-basketball:2305",
        "football/nfl:12",
        "baseball/mlb:7",
        "soccer/usa.1:186",
    ].joined(separator: ",")

    /// A favorites value naming no team: a launch following none.
    private static let noTeams = "none"

    /// The app, following `favorites` in place of whatever an earlier test
    /// left stored (`FavoritesStore.launchFavoritesKey`, read by Debug
    /// builds; iCloud is left out of the run).
    @MainActor
    private func launch(
        following favorites: String = bundledTeams,
        environment: [String: String] = [:],
        arguments: [String] = []
    ) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["MYTEAMS_FAVORITES"] = favorites
        app.launchEnvironment.merge(environment) { _, new in new }
        app.launchArguments += arguments
        app.launch()
        return app
    }

    /// The app, serving its ESPN requests from the unit tests' captured
    /// documents (`FixtureTransport`) instead of the network, so the tests
    /// that read feeds assert rather than skip when ESPN doesn't answer
    /// (A-20). Crests still load from the network.
    ///
    /// The simulator shares the Mac's file system, so the app reads
    /// `myTeamsTests/Fixtures` straight from the checkout, found from this
    /// file's path.
    @MainActor
    private func launchWithFixtures() -> XCUIApplication {
        let fixtures = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("myTeamsTests")
            .appendingPathComponent("Fixtures")
        XCTAssertTrue(FileManager.default.fileExists(atPath: fixtures.path), "No fixtures at \(fixtures.path)")

        // `FixtureTransport.directoryKey`, read by Debug builds of the app.
        return launch(environment: ["MYTEAMS_FIXTURES_DIR": fixtures.path])
    }

    /// Declines the notification prompt a first follow raises on a fresh
    /// install, if it shows.
    @MainActor
    private func dismissNotificationPrompt() {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let alert = springboard.alerts.firstMatch
        guard alert.waitForExistence(timeout: 2) else { return }
        alert.buttons.element(boundBy: 0).tap()
    }

    /// Opens the team browser from Settings' "Add Teams" row, the tab bar
    /// holding Home and teams only (t_fa6748f4). The gear is in Home's bar,
    /// where the app opens, as in each team page's.
    ///
    /// On a cold launch the page redraws as the favorites and their crests
    /// resolve, and a tap located before a redraw can miss. So each step is
    /// retried until the next screen shows.
    @MainActor
    private func openTeamBrowser(_ app: XCUIApplication) {
        let done = app.buttons["teamBrowser.done"]
        let gear = app.buttons["home.settings"]
        let addTeams = app.buttons["settings.addTeams"]
        let settingsClose = app.buttons["settings.done"]
        XCTAssertTrue(gear.waitForExistence(timeout: 10), "No Settings button on the team page.")
        for _ in 0..<3 where !settingsClose.exists && !addTeams.exists {
            gear.tap()
            _ = settingsClose.waitForExistence(timeout: 5)
        }
        // Scrolled to only if the row is below the sheet's fold, which the
        // list's length decides (t_e30988b7; the brand settings live on
        // the Theme screen since t_a3f40a9e).
        for _ in 0..<4 where settingsClose.exists && !addTeams.exists {
            app.swipeUp()
            _ = addTeams.waitForExistence(timeout: 2)
        }
        XCTAssertTrue(addTeams.exists, "Settings never opened.")
        for _ in 0..<3 {
            addTeams.tap()
            if done.waitForExistence(timeout: 5) { return }
        }
        XCTFail("The team browser never opened from Settings' Add Teams.")
    }

    /// The system's "More" tab, which lists the favorites past the bar's
    /// room; not a team's tab.
    private static let moreTabLabel = "More"

    /// Home's tab, first in the bar (t_0b94af11); not a team's tab.
    private static let homeTabLabel = "Home"

    /// The search tab, at the bar's trailing end; not a team's tab.
    private static let searchTabLabel = "Search"

    /// The way to Search: the button in Home's bar on an iPhone, or the
    /// search tab on an iPad, by its identifier, or its label on a launch
    /// whose bar lost its identifiers (`teamTabs`). iOS 26 draws a
    /// search-role tab apart from the others, so it's looked for anywhere
    /// as well as in the tab bar.
    @MainActor
    private func searchTab(_ app: XCUIApplication) -> XCUIElement {
        let candidates = [
            app.buttons["home.search"],
            app.tabBars.buttons["search.tab"],
            app.tabBars.buttons[Self.searchTabLabel],
            app.buttons["search.tab"],
        ]
        return candidates.first { $0.exists } ?? app.tabBars.buttons[Self.searchTabLabel]
    }

    /// Home's tab, by its identifier, or its label on a launch whose bar
    /// lost its identifiers (`teamTabs`).
    @MainActor
    private func homeTab(_ app: XCUIApplication) -> XCUIElement {
        let byID = app.tabBars.buttons["teamPicker.home"]
        return byID.exists ? byID : app.tabBars.buttons[Self.homeTabLabel]
    }

    /// The first favorite's tab chosen, from Home where the app opens
    /// (t_0b94af11), for the tests of a team's page.
    @MainActor
    private func openFirstTeam(_ app: XCUIApplication) {
        let first = teamTabs(app).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 10), "No team's tab in the bar.")
        let tab = pinnedTab(first, in: app)
        // On a cold launch the bar can redraw under the first tap.
        for _ in 0..<3 where !tab.isSelected {
            tab.tap()
            _ = tab.wait(for: \.isSelected, toEqual: true, timeout: 3)
        }
        XCTAssertTrue(tab.isSelected, "The first team's tab never opened.")
    }

    /// The favorites' tabs, in bar order: those with a `teamPicker.team.`
    /// identifier, or, on a launch whose bar lost its identifiers, every
    /// tab but Home, Search and "More".
    ///
    /// SwiftUI copies a `Tab`'s accessibility identifier onto the system tab
    /// bar's button only some of the time on the iOS 26 simulator: on the
    /// launches that miss it, every tab still has its label but none has an
    /// identifier, for as long as the test waits.
    @MainActor
    private func teamTabs(_ app: XCUIApplication) -> XCUIElementQuery {
        app.tabBars.buttons.matching(NSPredicate(
            format: "identifier BEGINSWITH %@ OR (identifier == '' AND label != %@ AND label != %@ AND label != %@)",
            "teamPicker.team.", Self.moreTabLabel, Self.homeTabLabel, Self.searchTabLabel
        ))
    }

    /// `tab` found again by its identifier, or its label without one, so it
    /// stays the same tab whatever the bar's order does.
    @MainActor
    private func pinnedTab(_ tab: XCUIElement, in app: XCUIApplication) -> XCUIElement {
        tab.identifier.isEmpty ? app.tabBars.buttons[tab.label] : app.buttons[tab.identifier]
    }

    /// The team's name opens the page in its hero, under the navigation
    /// bar, and hands off to the bar once the hero has scrolled beneath
    /// it: one header at a time, in the hero at rest and inside the bar
    /// with the page scrolled down, and back in the hero at the top.
    @MainActor
    func testTeamPageHeaderHandsOffToBar() throws {
        let app = launch()
        openFirstTeam(app)

        let header = app.descendants(matching: .any)["teamPage.header"].firstMatch
        XCTAssertTrue(header.waitForExistence(timeout: 10))
        let bar = app.navigationBars.firstMatch
        XCTAssertTrue(bar.waitForExistence(timeout: 5))

        func assertInHero(_ moment: String) {
            XCTAssertTrue(header.waitForExistence(timeout: 5), "No header \(moment).")
            XCTAssertTrue(header.isHittable, "Header not visible \(moment).")
            XCTAssertFalse(header.frame.isEmpty, "Header not laid out \(moment).")
            XCTAssertGreaterThanOrEqual(header.frame.minY, bar.frame.maxY - 1, "Header in the bar \(moment): the hero holds it.")
        }

        assertInHero("at rest")
        let name = header.label
        XCTAssertFalse(name.isEmpty, "The hero's header has no name.")

        // The page is at least a screen tall, so it always scrolls well
        // past the hero, down towards the news.
        app.swipeUp()
        app.swipeUp()
        XCTAssertTrue(header.waitForExistence(timeout: 5), "No header with the page scrolled down.")
        XCTAssertTrue(header.isHittable, "Header not visible with the page scrolled down.")
        XCTAssertGreaterThanOrEqual(header.frame.minY, bar.frame.minY - 1, "Header above the bar, scrolled down.")
        XCTAssertLessThanOrEqual(header.frame.maxY, bar.frame.maxY + 1, "Header below the bar, over the page, scrolled down.")
        XCTAssertEqual(header.label, name, "The bar's title names another team.")
        // The record and the next game scroll away with the hero.
        let summary = app.descendants(matching: .any)["teamPage.summary"].firstMatch
        XCTAssertFalse(summary.exists && summary.isHittable)

        // Back to the top: the hero has its name again.
        for _ in 0..<4 {
            app.swipeDown()
        }
        assertInHero("back at the top")
        XCTAssertEqual(header.label, name)
    }

    /// At the larger text sizes the hero is taller, and the page still
    /// opens with it under the navigation bar: the team colour's ground
    /// behind a tall hero is taller than the screen, and once sized the
    /// page past it, which slid the hero up under the bar and the status
    /// bar. Every favorite's page, as the heroes differ in height.
    @MainActor
    func testTeamPageOpensUnderBarAtLargeText() throws {
        for size in ["UICTContentSizeCategoryXXXL", "UICTContentSizeCategoryAccessibilityXL"] {
            let app = launch(arguments: ["-UIPreferredContentSizeCategoryName", size])
            let first = teamTabs(app).firstMatch
            XCTAssertTrue(first.waitForExistence(timeout: 10), "No team's tab in the bar at \(size).")
            let count = min(teamTabs(app).count, 4)
            for index in 0..<count {
                let tab = pinnedTab(teamTabs(app).element(boundBy: index), in: app)
                for _ in 0..<3 where !tab.isSelected {
                    tab.tap()
                    _ = tab.wait(for: \.isSelected, toEqual: true, timeout: 3)
                }
                let header = app.descendants(matching: .any)["teamPage.header"].firstMatch
                XCTAssertTrue(header.waitForExistence(timeout: 10), "No header on team \(index + 1) at \(size).")
                let bar = app.navigationBars.firstMatch
                XCTAssertTrue(bar.waitForExistence(timeout: 5))
                XCTAssertGreaterThanOrEqual(
                    header.frame.minY, bar.frame.maxY,
                    "Team \(index + 1)'s name opens under the bar at \(size)."
                )
            }
            app.terminate()
        }
    }

    /// At rest a team page's bar holds only its buttons: no title, which
    /// the hero under it carries, and no brand mark; on a favorite's own
    /// page the gear alone.
    @MainActor
    func testTeamPageBarHoldsOnlyItsButtonsAtRest() throws {
        let app = launch()
        openFirstTeam(app)

        let header = app.descendants(matching: .any)["teamPage.header"].firstMatch
        XCTAssertTrue(header.waitForExistence(timeout: 10))
        let bar = app.navigationBars.firstMatch
        XCTAssertTrue(bar.waitForExistence(timeout: 5))

        let gear = app.buttons["home.settings"].firstMatch
        XCTAssertTrue(gear.waitForExistence(timeout: 5), "No Settings in the team page's bar.")
        XCTAssertGreaterThanOrEqual(gear.frame.midY, bar.frame.minY, "Settings above the bar.")
        XCTAssertLessThanOrEqual(gear.frame.midY, bar.frame.maxY, "Settings below the bar.")
        XCTAssertGreaterThanOrEqual(header.frame.minY, bar.frame.maxY - 1, "The team's name is in the bar at rest.")
        XCTAssertFalse(app.descendants(matching: .any)["home.brandLogo"].exists, "The brand mark is still in the team page's bar.")
        XCTAssertFalse(app.buttons["teamPage.follow"].exists, "A favorite's own page offers to follow it.")
    }

    /// The schedule cards (UI-3) speak a whole game, never a placeholder
    /// such as "nil" or "Optional(…)" for a field the feed left out. The
    /// first team's schedule is served from fixtures, so cards always load.
    @MainActor
    func testScheduleCardsReadWithoutPlaceholders() throws {
        let app = launchWithFixtures()
        openFirstTeam(app)

        var cards = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "schedule.game."))
        // A finished season shows "Season complete" in place of the cards
        // (T8); its games are in the full schedule behind it.
        let complete = app.descendants(matching: .any)["schedule.seasonComplete"].firstMatch
        for _ in 0..<15 where !cards.firstMatch.exists && !complete.exists {
            _ = cards.firstMatch.waitForExistence(timeout: 1)
        }
        if !cards.firstMatch.exists, complete.exists {
            let full = app.buttons["schedule.full"].firstMatch
            XCTAssertTrue(full.waitForExistence(timeout: 5), "A finished season offers no full schedule.")
            full.tap()
            cards = app.descendants(matching: .any)
                .matching(NSPredicate(format: "identifier BEGINSWITH %@", "schedule.full.game."))
        }
        XCTAssertTrue(cards.firstMatch.waitForExistence(timeout: 15), "The schedule fixture never loaded.")
        for card in cards.allElementsBoundByIndex.prefix(8) {
            let label = card.label
            XCTAssertFalse(label.isEmpty, card.identifier)
            // Whole words, so "Manila" passes and "nil" doesn't.
            let words = label.lowercased().components(separatedBy: CharacterSet.letters.inverted)
            XCTAssertFalse(words.contains("nil"), label)
            XCTAssertFalse(words.contains("optional"), label)
        }
    }

    /// A cold launch shows the brand splash over the first frames, then
    /// clears it for the app: it never stays up. The earliest screenshot
    /// is attached; whether it caught the splash depends on how fast the
    /// first frame came.
    @MainActor
    func testSplashLogoOnLaunch() throws {
        let app = launch()

        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "splash-launch"
        attachment.lifetime = .keepAlways
        add(attachment)
        XCTAssertEqual(app.state, .runningForeground)

        // Gone, and the app under it reachable: the tab bar.
        let splash = app.images["splash.logo"]
        expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: splash)
        waitForExpectations(timeout: 5)
        XCTAssertTrue(teamTabs(app).firstMatch.waitForExistence(timeout: 10))
    }

    /// Tapping a leader on the league's boards opens their team's page and
    /// their player sheet on it (t_8d15e070). Flory Bidunga leads in blocks
    /// in the served men's college basketball leaders and is on the served
    /// Kansas roster, so from Kansas's page the boards close and his sheet
    /// opens over the same page.
    @MainActor
    func testLeaderOpensPlayerSheetOnTeamPage() throws {
        let app = launchWithFixtures()
        openKansasLeagueLeaders(app)

        let bidunga = app.buttons["leagueLeaders.row.5044426"].firstMatch
        for _ in 0..<12 where !(bidunga.exists && bidunga.isHittable) {
            app.swipeUp()
        }
        XCTAssertTrue(bidunga.isHittable, "Bidunga's row never showed on the leaders fixture's boards.")
        bidunga.tap()

        // The boards close, then the player sheet opens on Kansas's page.
        let sheetClose = app.descendants(matching: .any)["playerDetail.close"].firstMatch
        XCTAssertTrue(sheetClose.waitForExistence(timeout: 15), "The player sheet never opened.")
        XCTAssertFalse(app.buttons["leagueLeaders.close"].exists, "The leaders sheet is still up.")
        XCTAssertTrue(app.descendants(matching: .any)["playerDetail.section"].exists)
        // A favorite's own page: no follow button behind the sheet.
        XCTAssertFalse(app.buttons["teamPage.follow"].exists)

        // Closed, it stays closed: the request was used up.
        sheetClose.tap()
        XCTAssertTrue(sheetClose.waitForNonExistence(timeout: 5))
        XCTAssertFalse(sheetClose.waitForExistence(timeout: 2), "The player sheet opened again.")
    }

    /// A leader on a team nobody follows opens that team's page over the
    /// favorite's, with the follow button beside the gear (t_8d15e070). The
    /// button follows the team and, tapped again, undoes it; back returns
    /// to the favorite's page.
    @MainActor
    func testLeaderOfAnotherTeamOpensTheirTeamPage() throws {
        let app = launchWithFixtures()
        openKansasLeagueLeaders(app)

        // AJ Dybantsa, BYU: first on the points board.
        let dybantsa = app.buttons["leagueLeaders.row.5142718"].firstMatch
        for _ in 0..<6 where !(dybantsa.exists && dybantsa.isHittable) {
            app.swipeUp()
        }
        XCTAssertTrue(dybantsa.isHittable, "Dybantsa's row never showed on the leaders fixture's boards.")
        dybantsa.tap()

        let follow = app.buttons["teamPage.follow"]
        XCTAssertTrue(follow.waitForExistence(timeout: 15), "BYU's page never opened with a follow button.")
        XCTAssertTrue(app.buttons["home.settings"].exists, "No Settings beside the follow button.")

        // A bar button doesn't carry the selected trait to XCUITest, so the
        // flip is read from its label: "Follow …" to "Following …" and back.
        let unfollowed = follow.label
        follow.tap()
        XCTAssertTrue(waitForLabel(of: follow, toDifferFrom: unfollowed), "Following didn't flip the button.")
        // Undo: the same button unfollows.
        follow.tap()
        XCTAssertTrue(follow.wait(for: \.label, toEqual: unfollowed, timeout: 5), "A second tap didn't undo the follow.")

        // Back to Kansas's page, which has no follow button.
        app.navigationBars.containing(.button, identifier: "teamPage.follow")
            .firstMatch.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(follow.waitForNonExistence(timeout: 5), "Still on BYU's page.")
        XCTAssertTrue(app.descendants(matching: .any)["teamPage.header"].firstMatch.waitForExistence(timeout: 5))
    }

    /// A team's crest is a link to its page. On a game's sheet the
    /// opponent's crest closes the sheet (and the full schedule under it,
    /// when the game was opened from there) and opens the opponent's page
    /// over the one on screen, with the follow button a team that isn't
    /// followed gets; the page's own team's crest only closes the sheet.
    ///
    /// The crests aren't accessibility elements, so each is tapped where
    /// the sheet's hero draws it: the away side's at its leading edge and
    /// the home side's at its trailing edge, level with the score. One of
    /// the two is the opponent's.
    @MainActor
    func testOpponentCrestOpensItsTeam() throws {
        let app = launchWithFixtures()
        openFirstTeam(app)

        let follow = app.buttons["teamPage.follow"].firstMatch
        let hero = app.descendants(matching: .any)["gameDetail.hero"].firstMatch
        let cards = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "schedule.game."))
        let fullCards = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "schedule.full.game."))
        let complete = app.descendants(matching: .any)["schedule.seasonComplete"].firstMatch
        let full = app.buttons["schedule.full"].firstMatch

        for side in [0.1, 0.9] where !follow.exists {
            // A game's sheet: from the page's cards, or, for a finished
            // season, from the full schedule behind "Season complete".
            for _ in 0..<15 where !cards.firstMatch.exists && !complete.exists {
                _ = cards.firstMatch.waitForExistence(timeout: 1)
            }
            var card = cards.firstMatch
            if !card.exists {
                XCTAssertTrue(full.waitForExistence(timeout: 5), "A finished season offers no full schedule.")
                for _ in 0..<8 where !full.isHittable {
                    app.swipeUp()
                }
                full.tap()
                card = fullCards.firstMatch
            }
            XCTAssertTrue(card.waitForExistence(timeout: 15), "The schedule fixture never loaded.")
            for _ in 0..<8 where !card.isHittable {
                app.swipeUp()
            }
            card.tap()
            XCTAssertTrue(hero.waitForExistence(timeout: 10), "The game's sheet never opened.")

            hero.coordinate(withNormalizedOffset: CGVector(dx: side, dy: 0.5)).tap()
            XCTAssertTrue(hero.waitForNonExistence(timeout: 8), "A tap on a crest left the game's sheet open.")
            _ = follow.waitForExistence(timeout: 8)
        }

        XCTAssertTrue(follow.exists, "Neither crest on the game's sheet opened the opponent's page.")
        XCTAssertTrue(follow.label.hasPrefix("Follow "), "The opened page isn't a team to follow: \(follow.label)")
        XCTAssertFalse(fullCards.firstMatch.exists, "The full schedule stayed open over the opponent's page.")
        XCTAssertTrue(app.descendants(matching: .any)["teamPage.header"].firstMatch.waitForExistence(timeout: 5))
    }

    /// Another team's page is pushed over the selected tab's page. A
    /// second tap on that tab goes back to the tab's own page, as it does
    /// in the system's apps; the back button isn't the only way.
    @MainActor
    func testSecondTapOnTabLeavesAPushedTeamPage() throws {
        let app = launchWithFixtures()
        openKansasLeagueLeaders(app)

        // AJ Dybantsa, BYU: first on the points board.
        let dybantsa = app.buttons["leagueLeaders.row.5142718"].firstMatch
        for _ in 0..<6 where !(dybantsa.exists && dybantsa.isHittable) {
            app.swipeUp()
        }
        XCTAssertTrue(dybantsa.isHittable, "Dybantsa's row never showed on the leaders fixture's boards.")
        dybantsa.tap()

        let follow = app.buttons["teamPage.follow"]
        XCTAssertTrue(follow.waitForExistence(timeout: 15), "BYU's page never opened with a follow button.")
        // The leader's sheet opens on the page: closed first.
        let sheetClose = app.descendants(matching: .any)["playerDetail.close"].firstMatch
        if sheetClose.waitForExistence(timeout: 8) {
            sheetClose.tap()
            XCTAssertTrue(sheetClose.waitForNonExistence(timeout: 5))
        }

        // Kansas's tab, already selected: by identifier, or by label on a
        // launch whose bar lost its identifiers (`teamTabs`).
        let byID = app.tabBars.buttons["teamPicker.team.basketball/mens-college-basketball:2305"]
        let kansas = byID.exists
            ? byID
            : app.tabBars.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Jayhawks")).firstMatch
        XCTAssertTrue(kansas.waitForExistence(timeout: 5), "Kansas's tab isn't in the bar.")
        for _ in 0..<3 where !kansas.isHittable {
            // The bar shrinks as the page scrolls; a pull brings it back.
            app.swipeDown()
        }
        kansas.tap()
        XCTAssertTrue(follow.waitForNonExistence(timeout: 8), "A second tap on the tab left BYU's page up.")
        XCTAssertTrue(app.descendants(matching: .any)["teamPage.header"].firstMatch.waitForExistence(timeout: 5))
    }

    /// Whether `element`'s label changes from `label` within `timeout`.
    @MainActor
    private func waitForLabel(of element: XCUIElement, toDifferFrom label: String, timeout: TimeInterval = 5) -> Bool {
        let changed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@", label), object: element)
        return XCTWaiter.wait(for: [changed], timeout: timeout) == .completed
    }

    /// Past onboarding, on Kansas's page, opens the league's leaderboards
    /// from the leaders section's link.
    @MainActor
    private func openKansasLeagueLeaders(_ app: XCUIApplication) {
        let done = app.buttons["teamBrowser.done"]
        if done.waitForExistence(timeout: 5) {
            done.tap()
        }

        // Kansas, the first seed team: its tab by identifier, or by label
        // on a launch whose bar lost its identifiers (`teamTabs`).
        XCTAssertTrue(teamTabs(app).firstMatch.waitForExistence(timeout: 10))
        let byID = app.tabBars.buttons["teamPicker.team.basketball/mens-college-basketball:2305"]
        let kansas = byID.exists
            ? byID
            : app.tabBars.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Jayhawks")).firstMatch
        XCTAssertTrue(kansas.waitForExistence(timeout: 5), "Kansas isn't followed.")
        if !kansas.isSelected {
            kansas.tap()
        }

        // Down the page to the leaders section, which may not be laid out
        // until it's near the screen.
        XCTAssertTrue(app.descendants(matching: .any)["teamPage.header"].firstMatch.waitForExistence(timeout: 10))
        let league = app.buttons["leaders.league"].firstMatch
        for _ in 0..<12 where !(league.exists && league.isHittable) {
            app.swipeUp()
        }
        XCTAssertTrue(league.exists && league.isHittable, "Couldn't scroll to the leaders card on Kansas's page.")
        league.tap()
        XCTAssertTrue(app.buttons["leagueLeaders.close"].waitForExistence(timeout: 5), "The league's leaders never opened.")
    }

    @MainActor
    func testLaunchPerformance() throws {
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication().launch()
        }
    }
}

extension XCUIApplication {
    /// The team browser's back button: the first button of the navigation
    /// bar holding the browser's Done. Opened from Settings, the browser is
    /// a sheet over the Settings sheet, whose bar is still in the tree, so
    /// the app's first bar button can be Settings' Done (t_fa6748f4).
    var teamBrowserBackButton: XCUIElement {
        navigationBars
            .containing(.button, identifier: "teamBrowser.done")
            .firstMatch
            .buttons
            .element(boundBy: 0)
    }
}
