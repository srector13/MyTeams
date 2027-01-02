//
//  GUIAuditScreenshotTests.swift
//  myTeamsUITests
//
//  A best-effort screenshot tour for a GUI audit: every reachable screen,
//  written as PNGs to `AUDIT_SHOTS_DIR` (and kept as attachments). Opt-in:
//  runs only with `AUDIT_SHOTS=1` in the runner's environment
//  (TEST_RUNNER_AUDIT_SHOTS=1 via xcodebuild). Nothing here asserts; a
//  screen that can't be reached is skipped and logged in `_missed.txt`.
//
//  The pages are walked a step at a time, a shot a step, until they stop
//  moving. What is on screen is read from one snapshot of the app a step
//  (`scan`), rather than a query an element, and tapped where the
//  snapshot found it.
//

import XCTest

final class GUIAuditScreenshotTests: XCTestCase {

    /// The four bundled teams, as `TeamRef.id`s, in bar order.
    static let bundledIDs = [
        "basketball/mens-college-basketball:2305",
        "football/nfl:12",
        "baseball/mlb:7",
        "soccer/usa.1:186",
    ]

    static let bundledTeams = bundledIDs.joined(separator: ",")

    /// The bundled teams' short names, as their tabs and tiles read.
    static let bundledNames = ["Jayhawks", "Chiefs", "Royals", "Sporting"]

    /// The bundled teams in a file's name.
    static let bundledSlugs = ["ku", "chiefs", "royals", "skc"]

    /// Arsenal: a Premier League club, which no launch here follows but
    /// the one that adds it.
    static let arsenal = "soccer/eng.1:359"

    /// More favorites than the bar holds, so the overflow shows.
    static let manyTeams = [
        "basketball/mens-college-basketball:2305",
        "football/nfl:12",
        "baseball/mlb:7",
        "soccer/usa.1:186",
        "football/nfl:16",
        "basketball/nba:13",
        "hockey/nhl:21",
        "football/college-football:2305",
    ].joined(separator: ",")

    /// What a finished game's card or row says of its result
    /// (`Game.accessibilitySummary`).
    static let finalWords = ["Win, ", "Loss, ", "Draw, ", "Tie, "]

    enum TypeSize: String {
        case large = "UICTContentSizeCategoryL"
        case accessibility3 = "UICTContentSizeCategoryAccessibilityXL"
        case extraSmall = "UICTContentSizeCategoryXS"
    }

    /// What a team's page offers on the way down it, in page order.
    private enum TeamStage: String, CaseIterable {
        case finalGame = "finished game"
        case fullSchedule = "full schedule"
        case standings = "full standings"
        case leagueLeaders = "league leaders"
        case leaderPlayer = "player from the leaders"
        case news = "news article"
        case rosterPlayer = "player from the roster"
    }

    /// One element of the screen, as a snapshot found it.
    private struct Found {
        let identifier: String
        let label: String
        let value: String
        let frame: CGRect
        let isSelected: Bool
    }

    /// Everything on screen that has an identifier, from one snapshot of
    /// the app, and a fingerprint of where every element is: two scans
    /// with the same fingerprint mean nothing moved between them.
    private struct Scan {
        var found: [Found] = []
        var signature = 0
        var screen = CGRect.zero
        /// False when the app gave no snapshot.
        var isValid = false

        /// Whether `frame`'s centre is clear of the bars: in the middle
        /// three quarters of the screen's height, and on it from side to
        /// side. What is there can be tapped at its centre.
        func inBand(_ frame: CGRect) -> Bool {
            guard screen.height > 0, screen.width > 0, frame.width > 0, frame.height > 0 else { return false }
            let top = screen.minY + screen.height * 0.12
            let bottom = screen.minY + screen.height * 0.86
            let leading = screen.minX + screen.width * 0.04
            let trailing = screen.maxX - screen.width * 0.04
            return frame.midY > top && frame.midY < bottom && frame.midX > leading && frame.midX < trailing
        }

        /// The first element with `identifier`, wherever it is.
        func first(_ identifier: String) -> Found? {
            found.first { $0.identifier == identifier }
        }

        /// Every element whose identifier starts with `prefix`.
        func all(prefix: String) -> [Found] {
            found.filter { $0.identifier.hasPrefix(prefix) }
        }

        /// The first element clear of the bars with one of `identifiers`.
        func target(_ identifiers: [String]) -> Found? {
            found.first { identifiers.contains($0.identifier) && inBand($0.frame) }
        }

        /// The first element clear of the bars whose identifier starts
        /// with `prefix` and, with `words`, whose label has one of them.
        func target(prefix: String, words: [String] = []) -> Found? {
            found.first { item in
                item.identifier.hasPrefix(prefix)
                    && inBand(item.frame)
                    && (words.isEmpty || words.contains { item.label.contains($0) })
            }
        }
    }

    private var run = "run"
    private var counter = 0

    /// Set when a sheet wouldn't close: what is on screen is no longer what
    /// the tour thinks it is, so it taps and scrolls nothing more until the
    /// app is launched again.
    private var stuck = false

    override func setUpWithError() throws {
        continueAfterFailure = true
        guard ProcessInfo.processInfo.environment["AUDIT_SHOTS"] == "1" else {
            throw XCTSkip("Set AUDIT_SHOTS=1 to run the GUI audit tour.")
        }
    }

    // MARK: Runs (alphabetical = execution order)

    /// Onboarding from its first page to its last step: the three
    /// walkthrough pages, the theme step, Pick Your Teams (following no
    /// team, so the flow reaches it), and the empty Home it ends on.
    @MainActor
    func test01_Onboarding() {
        for dark in [false, true] {
            run = "01-onboarding-\(dark ? "dark" : "light")"
            counter = 0
            let app = launch(dark: dark, favorites: "none", environment: ["MYTEAMS_ONBOARDING": "1"])
            let skip = app.buttons["onboarding.walkthrough.skip"]
            guard skip.waitForExistence(timeout: 15) else {
                shot("walkthrough-never-appeared")
                miss("walkthrough")
                app.terminate()
                continue
            }
            pause(1.5)
            shot("walkthrough-page1")
            let next = app.buttons["onboarding.walkthrough.next"]
            for page in 2...3 {
                guard next.exists, next.isHittable else { miss("walkthrough page \(page)"); break }
                next.tap()
                pause(1.2)
                shot("walkthrough-page\(page)")
            }
            let getStarted = app.buttons["onboarding.walkthrough.getStarted"]
            if getStarted.waitForExistence(timeout: 3), getStarted.isHittable {
                getStarted.tap()
            } else if skip.exists, skip.isHittable {
                skip.tap()
            }

            let themeContinue = app.buttons["onboarding.theme.continue"]
            guard themeContinue.waitForExistence(timeout: 8) else {
                shot("theme-step-never-appeared")
                miss("theme step")
                app.terminate()
                continue
            }
            pause(1.5)
            shot("theme-step")
            walk(app, "theme-step-scroll", steps: 2)
            if themeContinue.exists, themeContinue.isHittable {
                themeContinue.tap()
            } else {
                app.buttons["onboarding.theme.skip"].tapIfExists()
            }
            dismissAlerts(app)

            let teamsDone = app.buttons["onboarding.teams.done"]
            if teamsDone.waitForExistence(timeout: 8) {
                pause(1.5)
                shot("teams-step")
                walk(app, "teams-step-scroll", steps: 1)
                let teamsSkip = app.buttons["onboarding.teams.skip"]
                if teamsSkip.exists, teamsSkip.isHittable {
                    teamsSkip.tap()
                } else {
                    miss("teams step's Skip")
                }
            } else {
                miss("teams step")
            }

            if app.buttons["home.addTeams"].waitForExistence(timeout: 8) {
                pause(1.5)
                shot("home-empty")
            } else {
                shot("after-onboarding")
                miss("empty Home after onboarding")
            }
            app.terminate()
        }
    }

    /// Home with no favorites, and the team browser its button opens.
    @MainActor
    func test02_EmptyState() {
        for dark in [false, true] {
            run = "02-empty-\(dark ? "dark" : "light")"
            counter = 0
            let app = launch(dark: dark, favorites: "none")
            let add = app.buttons["home.addTeams"]
            guard add.waitForExistence(timeout: 15) else {
                shot("home-empty-never-appeared")
                miss("empty home")
                app.terminate()
                continue
            }
            pause(2)
            shot("home-empty")
            let done = app.buttons["teamBrowser.done"]
            // On a cold launch the screen can redraw under the first tap.
            for _ in 0..<3 where !done.exists {
                guard add.exists, add.isHittable else { break }
                add.tap()
                _ = done.waitForExistence(timeout: 5)
            }
            if done.exists {
                pause(2)
                shot("team-browser-first-run")
                walk(app, "team-browser-first-run-scroll", steps: 1)
            } else {
                miss("team browser from the empty Home")
            }
            app.terminate()
        }
    }

    @MainActor
    func test03_LiveTourLight() { liveTour(dark: false) }

    @MainActor
    func test04_LiveTourDark() { liveTour(dark: true) }

    @MainActor
    func test05_DynamicTypeAX3() {
        typeTour(name: "05-ax3", size: .accessibility3)
    }

    @MainActor
    func test06_DynamicTypeXS() {
        typeTour(name: "06-xs", size: .extraSmall)
    }

    /// Home on a fixed day of the Chiefs' fixture season, so This Week
    /// holds the same games whenever it runs: the page top to bottom, and
    /// tomorrow's game opened from its row.
    @MainActor
    func test07_FixtureHomeMidSeason() {
        for dark in [false, true] {
            run = "07-fixtures-\(dark ? "dark" : "light")"
            counter = 0
            let app = launch(dark: dark, favorites: "football/nfl:12", environment: [
                "MYTEAMS_FIXTURES_DIR": fixturesPath,
                "MYTEAMS_HOME_NOW": "1790424000",
            ])
            guard waitForHome(app) else { app.terminate(); continue }
            pause(4)
            shot("home-midseason-top")
            // Sep 27's game (401872952), a row of This Week.
            if let row = reach("home.upcoming.401872952", in: app, steps: 2) {
                tap(row, in: app)
                gameSheetTour(app, "home-midseason-game", steps: 2, wantsTimeline: false)
            } else {
                miss("This Week's row home.upcoming.401872952")
            }
            walk(app, "home-midseason-scroll", steps: 6)
            app.terminate()
        }
    }

    @MainActor
    func test08_ManyTeamsOverflow() {
        run = "08-many-teams"
        counter = 0
        let app = launch(dark: false, favorites: Self.manyTeams)
        guard waitForHome(app) else { app.terminate(); return }
        pause(5)
        shot("home-many-teams")
        let more = app.tabBars.buttons["More"].firstMatch
        if more.waitForExistence(timeout: 3), more.isHittable {
            more.tap()
            pause(2)
            shot("more-list")
        } else {
            shot("tabbar-no-more")
            miss("More tab")
        }
        app.terminate()
    }

    /// Increase Contrast (light) and Reduce Transparency (dark), stood in
    /// by the app from the launch environment (`Theme.LaunchAccessibility`).
    @MainActor
    func test09_Accessibility() {
        let variants: [(String, [String: String], Bool)] = [
            ("hc-light", ["GLASSUI_INCREASE_CONTRAST": "1"], false),
            ("rt-dark", ["GLASSUI_REDUCE_TRANSPARENCY": "1"], true),
        ]
        for (name, env, dark) in variants {
            run = "09-a11y-\(name)"
            counter = 0
            let app = launch(dark: dark, environment: env)
            if waitForHome(app) {
                pause(5)
                variantTour(app)
            }
            app.terminate()
        }
    }

    /// The Theme screen with a palette picked at a time (Classic last, so
    /// the stored palette ends as it began), then the app in Graphite,
    /// light and dark, asked for in the launch arguments.
    @MainActor
    func test10_ThemePalette() {
        run = "10-theme"
        counter = 0
        // No palette in the arguments: the tiles have to be able to change it.
        let app = launch(dark: false, theme: nil)
        if waitForHome(app), openSettings(app) {
            if let row = reach("settings.theme", in: app, steps: 4) {
                tap(row, in: app)
                if element("settings.theme.current", in: app).waitForExistence(timeout: 5) {
                    pause(1.2)
                    shot("settings-theme")
                    for palette in ["red", "graphite", "classic"] {
                        // Classic leads the grid, back up it from Graphite.
                        let upward = palette == "classic"
                        guard let tile = reach("settings.theme.\(palette)", upward: upward, in: app, steps: 6) else {
                            miss("theme tile \(palette)")
                            continue
                        }
                        tap(tile, in: app)
                        pause(1.5)
                        // iOS confirms a change of app icon with an alert.
                        dismissAlerts(app)
                        shot("settings-theme-\(palette)")
                    }

                    // Purple is refused: the magic word, then classic again.
                    if let purple = reach("settings.theme.purple", in: app, steps: 6) {
                        tap(purple, in: app)
                        pause(1)
                        shot("magic-word-opening")
                        pause(3)
                        shot("magic-word")
                        // It goes by itself; a tap hurries it.
                        let word = element("magicWord", in: app)
                        if word.exists {
                            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.9)).tap()
                        }
                        pause(2)
                        shot("after-magic-word")
                    } else {
                        miss("theme tile purple")
                    }

                    // The followed teams' icons, under the themes.
                    if let teamIcons = reach("settings.teamIcons", in: app, steps: 8) {
                        _ = teamIcons
                        pause(1)
                        shot("team-icons")
                        let tiles = app.descendants(matching: .any)
                            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "settings.teamIcon."))
                        stepDown(app)
                        pause(1)
                        shot("team-icons-all")
                        let first = tiles.firstMatch
                        if first.exists, first.isHittable {
                            first.tap()
                            pause(1)
                            shot("team-icon-picked")
                            // Leaving the screen asks iOS for the icon,
                            // whose alert shows the icon it changed to.
                            app.navigationBars.buttons.firstMatch.tapIfExists()
                            let alert = app.alerts.firstMatch
                            let alerted = alert.waitForExistence(timeout: 6)
                            shot(alerted ? "team-icon-alert" : "team-icon-no-alert")
                            if !alerted {
                                miss("iOS's alert for the team icon")
                            }
                            dismissAlerts(app)
                            pause(1)
                            shot("team-icon-after-alert")
                            // Back on the Theme screen: it says so if iOS
                            // refused the icon.
                            if let row = reach("settings.theme", in: app, steps: 4) {
                                tap(row, in: app)
                                pause(2)
                                if element("settings.theme.iconFailed", in: app).exists {
                                    miss("the team icon: iOS refused it")
                                }
                                shot("theme-after-team-icon")
                            }
                        } else {
                            miss("a team icon tile in view")
                        }
                    } else {
                        miss("team icons section")
                    }
                } else {
                    miss("theme screen")
                }
            } else {
                miss("settings row settings.theme")
            }
        }
        app.terminate()

        for dark in [false, true] {
            run = "10-graphite-\(dark ? "dark" : "light")"
            counter = 0
            let graphite = launch(dark: dark, theme: "graphite")
            if waitForHome(graphite) {
                pause(5)
                variantTour(graphite)
            }
            graphite.terminate()
        }
    }

    /// Home with the four bundled favorites, on live data: the hero for
    /// each favorite by its chip, the hero's game, the bar once the hero
    /// has collapsed, the page to its foot a step at a time, Around Your
    /// Leagues' scope menu, This Week and a league's whole list, a story,
    /// Customize Home, and a My Teams tile opening its team.
    @MainActor
    func test11_HomeRedesign() {
        for dark in [false, true] {
            run = "11-home-\(dark ? "dark" : "light")"
            counter = 0
            let app = launch(dark: dark)
            guard waitForHome(app) else { app.terminate(); continue }
            pause(6)
            let chips = Array(zip(Self.bundledSlugs, Self.bundledIDs))
            let sawLeagues = homeTour(app, chips: chips, extras: true)

            // A team tile opens its tab.
            if let tile = reach("home.myTeams.football/nfl:12", upward: true, in: app, steps: 10) {
                tap(tile, in: app)
                if element("teamPage.header", in: app).waitForExistence(timeout: 8) {
                    pause(4)
                    shot("team-from-tile")
                } else {
                    miss("team page from its My Teams tile")
                }
            } else {
                miss("home.myTeams.football/nfl:12")
            }
            app.terminate()

            if !sawLeagues {
                leaguesThisWeek(dark: dark, favorites: Self.bundledTeams)
            }
        }
    }

    /// Player sheets, top to bottom, two players a team: the first card of
    /// the roster and one further along it.
    @MainActor
    func test12_PlayerSheetsLight() { playerSheets(dark: false) }

    @MainActor
    func test12_PlayerSheetsDark() { playerSheets(dark: true) }

    /// Sporting KC's roster and a player sheet with each soccer photo
    /// source: FotMob on (experimental), then the default (TheSportsDB
    /// only).
    @MainActor
    func test13_SoccerPhotos() {
        for (name, fotmob) in [("fotmob", true), ("default", false)] {
            run = "13-soccer-\(name)"
            counter = 0
            // Booleans in the argument domain as plist values: a bare "YES" is a
            // string, which a Bool @AppStorage ignores.
            let app = launch(
                dark: false,
                favorites: "soccer/usa.1:186",
                arguments: ["-settings.fotmob.enabled", fotmob ? "<true/>" : "<false/>"]
            )
            guard waitForHome(app) else { app.terminate(); continue }
            pause(2)
            guard openTeam(app, index: 3) else { app.terminate(); continue }
            pause(8)
            shot("team-top")
            guard let first = reachRoster(app) else {
                shot("roster-not-found")
                miss("soccer roster")
                app.terminate()
                continue
            }
            // The roster's rail scrolled across, photos loading in.
            pause(3)
            shot("roster1")
            for index in 2...4 {
                slideRail(app, at: first.frame.midY)
                pause(3)
                shot("roster\(index)")
            }
            if let card = scan(app).target(prefix: "roster.player.") {
                tap(card, in: app)
                sheetTour(app, close: "playerDetail.close", label: "player", settle: 5, steps: 2)
            } else {
                miss("soccer player card")
            }
            app.terminate()
        }
    }

    /// The Search tab (its root, results for "Arsenal", and the page of a
    /// team nobody follows), then Home with an English Premier League
    /// favorite beside the bundled four: its chip, Around Your Leagues and
    /// its settings in Customize Home.
    @MainActor
    func test14_SearchAndLeagues() {
        for dark in [false, true] {
            run = "14-search-\(dark ? "dark" : "light")"
            counter = 0
            let app = launch(dark: dark)
            if waitForHome(app) {
                pause(3)
                searchTour(app)
            }
            app.terminate()
        }

        for dark in [false, true] {
            run = "14-leagues-\(dark ? "dark" : "light")"
            counter = 0
            let favorites = Self.bundledTeams + "," + Self.arsenal
            let app = launch(dark: dark, favorites: favorites)
            var sawLeagues = true
            if waitForHome(app) {
                pause(6)
                sawLeagues = homeTour(app, chips: [("arsenal", Self.arsenal)], extras: false)
            }
            app.terminate()
            if !sawLeagues {
                leaguesThisWeek(dark: dark, favorites: favorites)
            }
        }
    }

    /// A crest is a link to its team's page: the two in Home's hero (the
    /// opponent's page pushed over Home, a favorite's tab), then, on a
    /// team's page, the opponent's on a game's sheet. Then a search for
    /// "Kansas", where a college's men's and women's teams are rows of
    /// their own. The crests aren't accessibility elements, so the hero's
    /// are tapped where a 402 pt wide iPhone draws them.
    @MainActor
    func test15_CrestLinks() {
        run = "15-crests-light"
        counter = 0
        let app = launch(dark: false)
        defer { app.terminate() }
        guard waitForHome(app) else { return }
        pause(6)
        shot("home")

        let screen = app.windows.firstMatch.frame
        let home = app.buttons["teamPicker.home"].firstMatch
        if abs(screen.width - 402) < 2 {
            for (name, x) in [("away", 93.0), ("home", 335.0)] {
                app.coordinate(withNormalizedOffset: .zero)
                    .withOffset(CGVector(dx: x, dy: 156))
                    .tap()
                pause(5)
                shot("hero-\(name)-crest-tapped")
                // Home again: a second tap on its tab pops a pushed page.
                if home.exists {
                    home.tap()
                    pause(2)
                    shot("hero-\(name)-home-tab-tapped")
                    home.tap()
                    pause(1.5)
                }
            }
        } else {
            miss("hero crests (not a 402 pt screen)")
        }

        // A team's page, a game's sheet, each side's crest.
        if openTeam(app, index: 1) {
            pause(4)
            for dx in [0.1, 0.9] {
                guard let card = reach("schedule.game.", isPrefix: true, in: app, steps: 6) else {
                    miss("a schedule card for crest links")
                    break
                }
                tap(card, in: app)
                let hero = element("gameDetail.hero", in: app)
                guard hero.waitForExistence(timeout: 10) else {
                    miss("game sheet for crest links")
                    break
                }
                pause(3)
                if dx < 0.5 { shot("game-sheet") }
                hero.coordinate(withNormalizedOffset: CGVector(dx: dx, dy: 0.5)).tap()
                pause(5)
                shot("sheet-crest-\(dx < 0.5 ? "away" : "home")-tapped")
                // The opponent's page: back to the team's own.
                if element("teamPage.follow", in: app).exists {
                    app.navigationBars.buttons.firstMatch.tapIfExists()
                    pause(2)
                }
            }
        }

        // The Standings card's switch: the team's own table, then the
        // whole league, on a professional team's page and a college's.
        for index in [1, 0] where openTeam(app, index: index) {
            pause(3)
            guard let scope = reach("standings.scope", in: app, steps: 10) else {
                miss("standings.scope on team \(index + 1)")
                continue
            }
            _ = scope
            pause(1)
            shot("standings-team\(index + 1)-own")
            let segments = app.segmentedControls["standings.scope"].buttons
            if segments.count > 1 {
                segments.element(boundBy: 1).tap()
                pause(2)
                shot("standings-team\(index + 1)-overall")
                let full = element("standings.seeAll", in: app)
                if full.exists, full.isHittable {
                    full.tap()
                    pause(2)
                    shot("standings-team\(index + 1)-overall-sheet")
                    element("standings.full.close", in: app).tapIfExists()
                    pause(1)
                }
                segments.element(boundBy: 0).tap()
                pause(1)
            } else {
                miss("standings.scope segments on team \(index + 1)")
            }
        }

        // Home, then Search.
        for _ in 0..<2 where home.exists {
            home.tap()
            pause(1.5)
        }

        // Search: men's and women's teams apart, Kansas before Arkansas.
        let open = app.buttons["home.search"].firstMatch
        if !open.exists {
            tapTab(at: 0, in: app)
            pause(2)
        }
        if open.waitForExistence(timeout: 5), open.isHittable {
            open.tap()
            let field = app.searchFields.firstMatch
            if field.waitForExistence(timeout: 5), field.isHittable {
                field.tap()
                pause(0.8)
                field.typeText("Kansas")
                pause(8)
                shot("search-kansas")
                app.keyboards.buttons["Search"].firstMatch.tapIfExists()
                app.keyboards.buttons["search"].firstMatch.tapIfExists()
                pause(1)
                shot("search-kansas-list")
                walk(app, "search-kansas-scroll", steps: 2)
            } else {
                miss("search field for Kansas")
            }
        } else {
            miss("home.search")
        }
    }

    /// PROBE: a game sheet's opponent crest on a fresh launch, captured
    /// as it goes, then the same page by the card's menu and from the
    /// full schedule. The app logs each step (`LinkTrace`).
    @MainActor
    func test17_LinkProbe() {
        run = "17-probe"
        counter = 0
        let app = launch(dark: false)
        defer { app.terminate() }
        guard waitForHome(app) else { return }
        pause(5)
        guard openTeam(app, index: 1) else { return }
        pause(4)
        shot("team")
        let follow = element("teamPage.follow", in: app)
        let hero = element("gameDetail.hero", in: app)

        func back() {
            if follow.exists {
                app.navigationBars.buttons.firstMatch.tapIfExists()
                pause(2)
            }
        }

        // 1. The card's sheet, each side's crest.
        for dx in [0.1, 0.9] {
            guard let card = reach("schedule.game.", isPrefix: true, in: app, steps: 6) else {
                miss("probe: a schedule card")
                break
            }
            miss("probe: card \(card.identifier) at \(card.frame)")
            tap(card, in: app)
            guard hero.waitForExistence(timeout: 10) else {
                miss("probe: the card's sheet")
                break
            }
            pause(3)
            miss("probe: hero frame \(hero.frame), window \(app.windows.firstMatch.frame)")
            shot("card-sheet-\(dx)")
            hero.coordinate(withNormalizedOffset: CGVector(dx: dx, dy: 0.5)).tap()
            pause(0.5)
            shot("card-sheet-\(dx)-tapped-0s5")
            pause(1.2)
            shot("card-sheet-\(dx)-tapped-2s")
            pause(4)
            shot("card-sheet-\(dx)-tapped-6s")
            miss("probe: card sheet \(dx): follow=\(follow.exists) sheet=\(hero.exists)")
            back()
        }

        // 2. The card's menu: the opponent's page with no sheet at all.
        if let card = reach("schedule.game.", isPrefix: true, in: app, steps: 6) {
            app.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: card.frame.midX, dy: card.frame.midY))
                .press(forDuration: 1.3)
            pause(1.5)
            shot("card-menu")
            let item = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "schedule.opponent.")).firstMatch
            if item.waitForExistence(timeout: 4) {
                item.tap()
                pause(6)
                shot("card-menu-opponent")
                miss("probe: card menu: follow=\(follow.exists)")
                back()
            } else {
                miss("probe: the card menu's opponent item")
                app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.08)).tap()
                pause(1)
            }
        }

        // 3. From the full schedule: a sheet over a sheet.
        let full = app.buttons["schedule.full"].firstMatch
        if full.waitForExistence(timeout: 4), full.isHittable {
            full.tap()
            pause(3)
            let fullCard = app.descendants(matching: .any)
                .matching(NSPredicate(format: "identifier BEGINSWITH %@", "schedule.full.game.")).firstMatch
            if fullCard.waitForExistence(timeout: 6), fullCard.isHittable {
                fullCard.tap()
                if hero.waitForExistence(timeout: 10) {
                    pause(3)
                    shot("full-sheet")
                    for dx in [0.1, 0.9] where hero.exists {
                        hero.coordinate(withNormalizedOffset: CGVector(dx: dx, dy: 0.5)).tap()
                        pause(6)
                        shot("full-sheet-\(dx)-tapped")
                        miss("probe: full schedule \(dx): follow=\(follow.exists) sheet=\(hero.exists)")
                    }
                    back()
                } else {
                    miss("probe: the full schedule's game sheet")
                }
            } else {
                miss("probe: a full schedule card")
            }
        } else {
            miss("probe: schedule.full")
        }
    }

    /// Two favorites under one name and crest, the Jayhawks' men's and
    /// women's basketball teams, told apart by their codes: on Home's
    /// chips, rows and tiles, under their tabs, and on the women's page.
    @MainActor
    func test16_TeamTags() {
        let favorites = [
            "basketball/mens-college-basketball:2305",
            "basketball/womens-college-basketball:2305",
            "football/nfl:12",
            "baseball/mlb:7",
        ].joined(separator: ",")
        for dark in [false, true] {
            run = "16-tags-\(dark ? "dark" : "light")"
            counter = 0
            let app = launch(dark: dark, favorites: favorites)
            if waitForHome(app) {
                pause(8)
                shot("home-top")
                walk(app, "home-scroll", steps: 3)
                let womenByID = app.buttons["teamPicker.team.basketball/womens-college-basketball:2305"].firstMatch
                // By its label on a launch whose bar lost its identifiers.
                let women = womenByID.exists
                    ? womenByID
                    : app.tabBars.buttons.matching(NSPredicate(format: "label CONTAINS %@", "WBB")).firstMatch
                if women.exists {
                    women.tap()
                    pause(6)
                    shot("womens-page")
                } else {
                    // The second team's tab, by its place in the bar.
                    tapTab(at: 2, in: app)
                    pause(6)
                    shot("womens-page-by-place")
                }
                let menByID = app.buttons["teamPicker.team.basketball/mens-college-basketball:2305"].firstMatch
                let men = menByID.exists
                    ? menByID
                    : app.tabBars.buttons.matching(NSPredicate(format: "label CONTAINS %@", "MBB")).firstMatch
                if men.exists {
                    men.tap()
                    pause(5)
                    shot("mens-page")
                } else {
                    tapTab(at: 1, in: app)
                    pause(5)
                    shot("mens-page-by-place")
                }
            }
            app.terminate()
        }
    }

    // MARK: Tours

    /// Each bundled team's page from its hero to its roster, with every
    /// sheet it opens, then Settings and everything under it. Home in
    /// depth is `test11_HomeRedesign`'s.
    @MainActor
    private func liveTour(dark: Bool) {
        // A run a part, so each run's count stays in two digits and the
        // files sort in the order they were taken.
        let tour = dark ? "04-live-dark" : "03-live-light"
        run = "\(tour)-0-home"
        counter = 0
        let app = launch(dark: dark)
        guard waitForHome(app) else { app.terminate(); return }
        pause(5)
        shot("home-top")

        for index in Self.bundledIDs.indices {
            run = "\(tour)-\(index + 1)-\(Self.bundledSlugs[index])"
            counter = 0
            // From a fresh launch each time: on Home, at its top, with the
            // tab bar whole (scrolling a page minimizes it).
            if index > 0 {
                relaunch(app)
                guard waitForHome(app) else { continue }
            }
            pause(2)
            guard openTeam(app, index: index) else { continue }
            pause(5)
            teamTour(app, team: index + 1)
        }

        run = "\(tour)-5-settings"
        counter = 0
        relaunch(app)
        if waitForHome(app) {
            pause(2)
            settingsTour(app)
        }
        app.terminate()
    }

    @MainActor
    private func typeTour(name: String, size: TypeSize) {
        run = "\(name)-light"
        counter = 0
        let app = launch(dark: false, typeSize: size)
        guard waitForHome(app) else { app.terminate(); return }
        pause(5)
        variantTour(app)

        // Settings' list at this size.
        relaunch(app)
        if waitForHome(app), openSettings(app) {
            pause(1.5)
            shot("settings-top")
            walk(app, "settings-scroll", steps: 2)
        }
        app.terminate()
    }

    /// The short tour each variant (text size, contrast, transparency,
    /// palette) gets: Home and a step down it, then the Chiefs' page and a
    /// step down it, a game sheet and a player sheet.
    @MainActor
    private func variantTour(_ app: XCUIApplication) {
        shot("home-top")
        walk(app, "home-scroll", steps: 1)

        relaunch(app)
        guard waitForHome(app) else { return }
        pause(2)
        guard openTeam(app, index: 1) else { return }
        pause(5)
        shot("team-top")

        // A game: the next one, from the hero's chip, or else a card of
        // the schedule on the way down.
        var needsGame = true
        let chip = element("team.hero.chip", in: app)
        if chip.waitForExistence(timeout: 2), chip.isHittable {
            chip.tap()
            gameSheetTour(app, "game", steps: 1, wantsTimeline: false)
            needsGame = false
        }

        // A player: the team's leader, or else the roster's first card.
        var needsPlayer = true
        var triedLeader = false
        var view = scan(app)
        var step = 0
        while step < 14, needsGame || needsPlayer {
            if needsGame, let card = view.target(prefix: "schedule.game.") {
                needsGame = false
                tap(card, in: app)
                gameSheetTour(app, "game", steps: 1, wantsTimeline: false)
                view = scan(app)
            }
            if needsPlayer {
                let leader = triedLeader ? nil : view.target(prefix: "leaders.card.")
                if let card = leader ?? view.target(prefix: "roster.player.") {
                    tap(card, in: app)
                    let opened = sheetTour(app, close: "playerDetail.close", label: "player", settle: 4, steps: 1)
                    if opened || leader == nil {
                        needsPlayer = false
                    } else {
                        // A leader the roster doesn't list opens no sheet.
                        triedLeader = true
                    }
                    view = scan(app)
                }
            }
            guard needsGame || needsPlayer, let next = advance(app, from: view) else { break }
            step += 1
            if step == 1 { shot("team-scroll1") }
            view = next
        }
        if step == 0 {
            walk(app, "team-scroll", steps: 1)
        }
        if needsGame { miss("a game sheet") }
        if needsPlayer { miss("a player sheet") }
    }

    /// Home, top to bottom. `chips` are the favorites whose chip is tapped
    /// for the hero; `extras` adds the hero's game and a story. Whether
    /// Around Your Leagues was on the page (it isn't drawn on a day none
    /// of the leagues has a game).
    @MainActor
    private func homeTour(_ app: XCUIApplication, chips: [(String, String)], extras: Bool) -> Bool {
        shot("home-top")

        // The favorite the hero opened on: the one with the most pressing
        // game, whose page the rest of the tour is taken on.
        let opening = scan(app).found.first { $0.identifier.hasPrefix("home.chip.") && $0.isSelected }?.identifier

        // The hero, a favorite at a time, by its chip.
        var tapped = 0
        for (slug, id) in chips {
            let chip = element("home.chip.\(id)", in: app)
            if chip.waitForExistence(timeout: 2), !chip.isHittable,
               let shown = scan(app).target(prefix: "home.chip.") {
                // Past the end of the chips' rail: slid along to it.
                slideRail(app, at: shown.frame.midY)
                pause(0.8)
            }
            guard chip.exists, chip.isHittable else {
                miss("hero chip \(slug) (home.chip.\(id))")
                continue
            }
            chip.tap()
            pause(1.5)
            shot("home-chip-\(slug)")
            tapped += 1
        }
        // Back on the page the hero opened on, or else the first favorite's.
        if tapped > 0, let back = opening ?? Self.bundledIDs.first.map({ "home.chip.\($0)" }) {
            let chip = element(back, in: app)
            if chip.exists, !chip.isHittable, let shown = scan(app).target(prefix: "home.chip.") {
                // Back along the rail, slid the other way.
                slideRail(app, at: shown.frame.midY, back: true)
                pause(0.8)
            }
            chip.tapIfExists()
            pause(1.2)
        }

        if extras {
            if let details = scan(app).target(["home.hero.details"]) {
                tap(details, in: app)
                gameSheetTour(app, "home-hero-game", steps: 0, wantsTimeline: false)
            } else {
                miss("home.hero.details (the hero's favorite has no game)")
            }
        }

        collapseBar(app, "home-bar-collapsed", marker: "home.hero.compact", inBar: false)

        var pending: Set<String> = extras ? ["leagues", "news"] : ["leagues"]
        var view = scan(app)
        var step = 0
        while step < 8 {
            view = homeStages(app, view, &pending)
            guard let next = advance(app, from: view) else { break }
            step += 1
            shot("home-scroll\(step)")
            view = next
        }
        _ = homeStages(app, view, &pending)
        let sawLeagues = !pending.contains("leagues")
        if !sawLeagues { miss("Around Your Leagues (not on the page: no league has a game today)") }
        if pending.contains("news") { miss("home.news.row") }

        // Customize Home, at the page's foot.
        if let customize = reach("home.customize", in: app, steps: 6) {
            tap(customize, in: app)
            if element("home.customize.done", in: app).waitForExistence(timeout: 6) {
                pause(1.5)
                shot("home-customize")
                walk(app, "home-customize-scroll", steps: 2)
                closeSheet(app, "home.customize.done", what: "Customize Home")
            } else {
                miss("Customize Home sheet")
            }
        } else {
            miss("home.customize")
        }
        return sawLeagues
    }

    /// What Home offers at this point of the walk down it: Around Your
    /// Leagues once its scope menu is in view, a story once a row is. The
    /// screen as it is afterwards.
    @MainActor
    private func homeStages(_ app: XCUIApplication, _ start: Scan, _ pending: inout Set<String>) -> Scan {
        var view = start
        guard !stuck else { return view }
        if pending.contains("leagues"), let scope = view.target(["home.leagues.scope"]) {
            pending.remove("leagues")
            leaguesStage(app, scope: scope, screen: view.screen)
            view = scan(app)
        }
        if !stuck, pending.contains("news"), let row = view.target(["home.news.row"]) {
            pending.remove("news")
            tap(row, in: app)
            pause(4)
            shot("home-news-article")
            dismissArticle(app)
            view = scan(app)
        }
        return view
    }

    /// Around Your Leagues: on Today, its scope menu open, on This Week,
    /// and a league's whole list from its "All N" link, if a league has
    /// one; then back on Today, as the scope is stored.
    @MainActor
    private func leaguesStage(_ app: XCUIApplication, scope: Found, screen: CGRect) {
        // The section's header near the top, its leagues beneath it.
        bring(scope.frame.midY, to: 0.24, in: app, screen: screen)
        pause(0.8)
        shot("home-leagues-today")
        let listed = leagueList(app)

        guard let menu = scan(app).target(["home.leagues.scope"]) else {
            miss("home.leagues.scope after scrolling to it")
            return
        }
        tap(menu, in: app)
        guard let week = menuItem(app, "This Week") else {
            shot("home-leagues-menu-not-found")
            miss("scope menu's This Week item")
            dismissMenu(app)
            return
        }
        pause(0.5)
        shot("home-leagues-menu")
        week.tap()
        pause(4)
        shot("home-leagues-week")
        if !listed { _ = leagueList(app) }

        // Today again, the default, for the runs after.
        guard let again = scan(app).target(["home.leagues.scope"]) else {
            miss("home.leagues.scope to put Today back")
            return
        }
        if again.value != "This Week" { miss("scope reads '\(again.value)' after picking This Week") }
        tap(again, in: app)
        if let today = menuItem(app, "Today") {
            today.tap()
            pause(1.5)
        } else {
            miss("scope menu's Today item")
            dismissMenu(app)
        }
    }

    /// A league's whole list, from its "All N" link, if a league on screen
    /// has one. Whether it opened.
    @MainActor
    private func leagueList(_ app: XCUIApplication) -> Bool {
        guard let link = scan(app).target(prefix: "home.leagues.all.") else { return false }
        tap(link, in: app)
        return sheetTour(app, close: "home.leagues.list.close", label: "home-leagues-all", settle: 1.5, steps: 2)
    }

    /// Around Your Leagues on This Week when Today drew no section to
    /// switch it from: the scope asked for in the launch arguments
    /// (`HomeLeaguesSettings.scopeKey`), so nothing stored changes.
    @MainActor
    private func leaguesThisWeek(dark: Bool, favorites: String) {
        let app = launch(dark: dark, favorites: favorites, arguments: ["-home.leagues.scope", "week"])
        defer { app.terminate() }
        guard waitForHome(app) else { return }
        pause(6)
        guard let scope = reach("home.leagues.scope", in: app, steps: 8) else {
            miss("Around Your Leagues on This Week either")
            return
        }
        bring(scope.frame.midY, to: 0.24, in: app, screen: scan(app).screen)
        pause(0.8)
        shot("home-leagues-week-forced")
        walk(app, "home-leagues-week-forced-scroll", steps: 1)
        _ = leagueList(app)
    }

    /// A team's page: the hero at rest, the next game from its chip, the
    /// bar once the hero has collapsed, then the page to its foot a step
    /// at a time, opening what each section offers as it comes into view.
    @MainActor
    private func teamTour(_ app: XCUIApplication, team number: Int) {
        let name = "team\(number)"
        shot("\(name)-top")

        // The next game, from the hero's chip.
        let chip = element("team.hero.chip", in: app)
        if chip.waitForExistence(timeout: 3), chip.isHittable {
            chip.tap()
            gameSheetTour(app, "\(name)-game-next", steps: 4, wantsTimeline: false)
        } else {
            miss("\(name) team.hero.chip (no game to come)")
        }

        // The Schedule header sits right under the hero: what is in view
        // at rest is opened before the bar collapses over it.
        var pending = Set(TeamStage.allCases)
        _ = teamStages(app, name, scan(app), &pending)

        collapseBar(app, "\(name)-bar-collapsed", marker: "teamPage.header", inBar: true)

        var view = scan(app)
        var step = 0
        // Roster is the last section, some ten steps down.
        while step < 14 {
            view = teamStages(app, name, view, &pending)
            guard let next = advance(app, from: view) else { break }
            step += 1
            shot("\(name)-scroll\(step)")
            view = next
        }
        _ = teamStages(app, name, view, &pending)
        for stage in TeamStage.allCases where pending.contains(stage) {
            miss("\(name) \(stage.rawValue)")
        }
    }

    /// Opens, shoots and closes whatever of `pending` is in view on a
    /// team's page. The screen as it is afterwards.
    @MainActor
    private func teamStages(
        _ app: XCUIApplication,
        _ name: String,
        _ start: Scan,
        _ pending: inout Set<TeamStage>
    ) -> Scan {
        var view = start
        var acted = true
        while acted, !stuck {
            acted = false
            for stage in TeamStage.allCases where pending.contains(stage) {
                guard let target = teamTarget(stage, in: view) else { continue }
                pending.remove(stage)
                tap(target, in: app)
                switch stage {
                case .finalGame:
                    gameSheetTour(app, "\(name)-game-final", steps: 8, wantsTimeline: true)
                case .fullSchedule:
                    guard element("schedule.full.close", in: app).waitForExistence(timeout: 8) else {
                        miss("\(name) full schedule sheet")
                        break
                    }
                    pause(1.5)
                    shot("\(name)-schedule-full")
                    // A finished season has no rail of cards: its last
                    // result is a row here.
                    if pending.contains(.finalGame),
                       let row = scan(app).target(prefix: "schedule.full.game.", words: Self.finalWords) {
                        pending.remove(.finalGame)
                        tap(row, in: app)
                        gameSheetTour(app, "\(name)-game-final", steps: 8, wantsTimeline: true)
                    }
                    walk(app, "\(name)-schedule-full-scroll", steps: 1)
                    closeSheet(app, "schedule.full.close", what: "\(name) full schedule")
                case .standings:
                    sheetTour(app, close: "standings.full.close", label: "\(name)-standings-full", settle: 1.5, steps: 2)
                case .leagueLeaders:
                    sheetTour(app, close: "leagueLeaders.close", label: "\(name)-leaders-league", settle: 3, steps: 2)
                case .leaderPlayer:
                    sheetTour(app, close: "playerDetail.close", label: "\(name)-leader-player", settle: 4, steps: 2)
                case .news:
                    pause(4)
                    shot("\(name)-news-article")
                    dismissArticle(app)
                case .rosterPlayer:
                    sheetTour(app, close: "playerDetail.close", label: "\(name)-roster-player", settle: 4, steps: 8)
                }
                view = scan(app)
                acted = true
                break
            }
        }
        return view
    }

    /// Where `stage` is tapped from, if that is in view.
    private func teamTarget(_ stage: TeamStage, in view: Scan) -> Found? {
        switch stage {
        case .finalGame: view.target(prefix: "schedule.game.", words: Self.finalWords)
        case .fullSchedule: view.target(["schedule.seeAll", "schedule.full"])
        case .standings: view.target(["standings.seeAll", "standings.full"])
        case .leagueLeaders: view.target(["leaders.league"])
        case .leaderPlayer: view.target(prefix: "leaders.card.")
        case .news: view.target(["news.article"])
        case .rosterPlayer: view.target(prefix: "roster.player.")
        }
    }

    /// Two player sheets a team, each to its foot: the roster's first card
    /// and one further along the rail. (Nothing on a card says whether it
    /// has a photo, so the two are picked by place.)
    @MainActor
    private func playerSheets(dark: Bool) {
        run = "12-players-\(dark ? "dark" : "light")"
        counter = 0
        let app = launch(dark: dark)
        guard waitForHome(app) else { app.terminate(); return }
        for index in Self.bundledIDs.indices {
            if index > 0 {
                relaunch(app)
                guard waitForHome(app) else { continue }
            }
            pause(2)
            guard openTeam(app, index: index) else { continue }
            pause(5)
            let name = "team\(index + 1)"
            guard let first = reachRoster(app) else {
                shot("\(name)-roster-not-found")
                miss("\(name) roster")
                continue
            }
            pause(2)
            shot("\(name)-roster")
            tap(first, in: app)
            sheetTour(app, close: "playerDetail.close", label: "\(name)-player1", settle: 4, steps: 8)

            slideRail(app, at: first.frame.midY)
            pause(2)
            let view = scan(app)
            let others = view.all(prefix: "roster.player.").filter { card in
                view.inBand(card.frame) && card.identifier != first.identifier
            }
            if let second = others.last {
                shot("\(name)-roster-along")
                tap(second, in: app)
                sheetTour(app, close: "playerDetail.close", label: "\(name)-player2", settle: 4, steps: 8)
            } else {
                miss("\(name) second player")
            }
        }
        app.terminate()
    }

    /// The Search tab's first page, results for "Arsenal", and the page of
    /// the team they open: one nobody here follows.
    @MainActor
    private func searchTour(_ app: XCUIApplication) {
        let field = app.searchFields.firstMatch
        // On a cold launch the bar can redraw under the first tap.
        for _ in 0..<3 where !field.exists {
            // The button in Home's bar on an iPhone; the tab on an iPad.
            let tabs = [
                app.buttons["home.search"].firstMatch,
                app.tabBars.buttons["search.tab"].firstMatch,
                app.tabBars.buttons["Search"].firstMatch,
                app.buttons["search.tab"].firstMatch,
                app.buttons["Search"].firstMatch,
            ]
            guard let tab = tabs.first(where: { $0.exists && $0.isHittable }) else {
                pause(1)
                continue
            }
            tab.tap()
            _ = field.waitForExistence(timeout: 5)
        }
        guard field.exists else {
            shot("search-not-found")
            miss("search tab")
            return
        }
        pause(2)
        shot("search-root")

        guard field.isHittable else { miss("search field"); return }
        field.tap()
        pause(0.8)
        field.typeText("Arsenal")
        let anyResult = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "search.result."))
            .firstMatch
        guard anyResult.waitForExistence(timeout: 15) else {
            shot("search-no-results")
            miss("search results for Arsenal")
            return
        }
        pause(2)
        shot("search-results")

        let arsenal = element("search.result.\(Self.arsenal)", in: app)
        let result = arsenal.exists ? arsenal : anyResult
        if !result.isHittable {
            // Under the keyboard: its Search key puts it away.
            app.keyboards.buttons["Search"].firstMatch.tapIfExists()
            app.keyboards.buttons["search"].firstMatch.tapIfExists()
            pause(1)
        }
        guard result.exists, result.isHittable else { miss("a search result in view"); return }
        result.tap()
        guard element("teamPage.header", in: app).waitForExistence(timeout: 12) else {
            shot("search-team-not-opened")
            miss("searched team's page")
            return
        }
        pause(6)
        shot("search-team-top")
        walk(app, "search-team-scroll", steps: 2)
    }

    /// Settings from Home's gear: its list, then each screen under it in
    /// list order, then the two team browsers (sheets over Settings).
    @MainActor
    private func settingsTour(_ app: XCUIApplication) {
        guard openSettings(app) else { return }
        pause(1.5)
        shot("settings-top")
        settingsScreen(app, row: "settings.alerts", name: "alerts")
        walk(app, "settings-scroll", steps: 2)
        let screens = [
            ("settings.theme", "theme"),
            ("settings.home", "home"),
            ("settings.advanced", "advanced"),
            ("settings.photoCredits", "photo-credits"),
        ]
        for (row, name) in screens {
            settingsScreen(app, row: row, name: name)
        }
        editTeams(app)
        addTeams(app)
        closeSheet(app, "settings.done", what: "Settings")
    }

    /// The identifiers of Settings' own rows: one of them on screen means
    /// its list is, and no screen pushed over it.
    private static let settingsRows: Set<String> = [
        "settings.addTeams", "settings.teams", "settings.alerts", "settings.appearance", "settings.theme",
        "settings.home", "settings.advanced", "settings.photoCredits", "settings.version",
    ]

    /// Whether Settings is showing its list, not a screen pushed from it.
    @MainActor
    private func settingsListShowing(_ app: XCUIApplication) -> Bool {
        scan(app).found.contains { Self.settingsRows.contains($0.identifier) }
    }

    /// One screen pushed from Settings' list: its top, up to two steps
    /// down it, and back.
    @MainActor
    private func settingsScreen(_ app: XCUIApplication, row: String, name: String) {
        guard !stuck else { return }
        guard settingsListShowing(app) else { miss("settings-\(name): Settings' list isn't on screen"); return }
        var pushed = false
        // The list can redraw under the first tap: asked twice if need be.
        for _ in 0..<2 where !pushed {
            guard let found = reach(row, in: app, steps: 4) else { break }
            tap(found, in: app)
            pause(1.5)
            pushed = !settingsListShowing(app)
        }
        guard pushed else { miss("settings-\(name) (row \(row)) never opened"); return }
        shot("settings-\(name)")
        walk(app, "settings-\(name)-scroll", steps: 2)
        settingsBack(app, from: name)
    }

    /// Back to Settings' list from a screen pushed on it.
    @MainActor
    private func settingsBack(_ app: XCUIApplication, from name: String) {
        if settingsListShowing(app) { return }
        // The gear under the sheet is a bar button labelled Settings too.
        let titled = NSPredicate(format: "label == %@ AND identifier != %@", "Settings", "home.settings")
        let backs = [
            app.navigationBars.buttons.matching(titled).firstMatch,
            app.navigationBars.buttons["BackButton"].firstMatch,
            app.navigationBars.buttons["Back"].firstMatch,
        ]
        for back in backs {
            guard back.exists, back.isHittable else { continue }
            back.tap()
            pause(1.2)
            if settingsListShowing(app) { return }
        }
        // The edge swipe.
        drag(app, from: CGVector(dx: 0.0, dy: 0.5), to: CGVector(dx: 0.8, dy: 0.5))
        pause(1.2)
        if settingsListShowing(app) { return }
        miss("back to Settings from \(name): nothing more of this launch is captured")
        stuck = true
    }

    /// Edit My Teams: the favorites to reorder or remove, and in its edit
    /// mode.
    @MainActor
    private func editTeams(_ app: XCUIApplication) {
        guard !stuck, settingsListShowing(app) else { miss("Edit My Teams: Settings' list isn't on screen"); return }
        guard let row = reach("settings.teams", upward: true, in: app, steps: 6) else { miss("settings row settings.teams"); return }
        tap(row, in: app)
        guard element("teamBrowser.done", in: app).waitForExistence(timeout: 8) else {
            miss("Edit My Teams sheet")
            return
        }
        pause(1.5)
        shot("settings-my-teams")
        let edit = app.navigationBars
            .containing(.button, identifier: "teamBrowser.done")
            .firstMatch
            .buttons["Edit"]
            .firstMatch
        if edit.exists, edit.isHittable {
            edit.tap()
            pause(1.2)
            shot("settings-my-teams-editing")
        }
        closeSheet(app, "teamBrowser.done", what: "Edit My Teams")
    }

    /// The team browser from Add Teams: its sports, a sport's leagues, a
    /// league's teams, and a search.
    @MainActor
    private func addTeams(_ app: XCUIApplication) {
        guard !stuck, settingsListShowing(app) else { miss("Add Teams: Settings' list isn't on screen"); return }
        guard let row = reach("settings.addTeams", upward: true, in: app, steps: 6) else { miss("settings row settings.addTeams"); return }
        tap(row, in: app)
        guard element("teamBrowser.done", in: app).waitForExistence(timeout: 8) else {
            miss("team browser sheet")
            return
        }
        pause(1.5)
        shot("browser-top")

        let sportRows = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "teamBrowser.sport."))
        var view = scan(app)
        let sports = view.all(prefix: "teamBrowser.sport.").filter { view.inBand($0.frame) }
        if let sport = sports.count > 1 ? sports[1] : sports.first {
            tap(sport, in: app)
            let leagues = app.descendants(matching: .any)
                .matching(NSPredicate(format: "identifier BEGINSWITH %@", "teamBrowser.league."))
            if leagues.firstMatch.waitForExistence(timeout: 6) {
                pause(1.2)
                shot("browser-sport")
                view = scan(app)
                if let league = view.target(prefix: "teamBrowser.league.") {
                    tap(league, in: app)
                    pause(4)
                    shot("browser-league")
                    walk(app, "browser-league-scroll", steps: 1)
                } else {
                    miss("browser league row")
                }
            } else {
                miss("browser leagues")
            }
            // Back to the sports: at most the two pages pushed.
            for _ in 0..<2 where !sportRows.firstMatch.exists {
                let back = app.teamBrowserBackButton
                guard back.exists, back.isHittable, back.identifier != "teamBrowser.done" else { break }
                back.tap()
                pause(1)
            }
        } else {
            miss("browser sports")
        }

        let field = app.searchFields.firstMatch
        if field.waitForExistence(timeout: 3), field.isHittable {
            field.tap()
            pause(0.8)
            field.typeText("Lakers")
            pause(4)
            shot("browser-search")
            for label in ["Cancel", "Close"] {
                let cancel = app.buttons[label].firstMatch
                if cancel.exists, cancel.isHittable {
                    cancel.tap()
                    pause(0.8)
                    break
                }
            }
        } else {
            miss("browser search field")
        }
        closeSheet(app, "teamBrowser.done", what: "team browser")
    }

    // MARK: Sheets

    /// A game's sheet, just asked for: as it opens (the medium detent on
    /// an iPhone), dragged to the large detent, then `steps` steps down
    /// it, with the timeline expanded where it has more to show; closed
    /// after. `steps` of zero shoots it as it opens and no more.
    @MainActor
    private func gameSheetTour(_ app: XCUIApplication, _ label: String, steps: Int, wantsTimeline: Bool) {
        guard !stuck else { return }
        guard element("gameDetail.close", in: app).waitForExistence(timeout: 8) else {
            miss("\(label) sheet")
            return
        }
        // The summary loads after the sheet opens.
        pause(3)
        var view = scan(app)
        var isMedium = false
        if let close = view.first("gameDetail.close"), view.screen.height > 0 {
            isMedium = close.frame.minY > view.screen.height * 0.3
        }
        if isMedium {
            shot("\(label)-medium")
        }
        if isMedium, steps > 0, let close = view.first("gameDetail.close") {
            // The sheet pulled up by its header, just under its buttons, as
            // far as the large detent and no further.
            let grip = min(close.frame.midY / view.screen.height + 0.08, 0.9)
            drag(app, from: CGVector(dx: 0.5, dy: grip), to: CGVector(dx: 0.5, dy: 0.17))
            pause(1.5)
            view = scan(app)
            if let moved = view.first("gameDetail.close"), moved.frame.minY > view.screen.height * 0.3 {
                app.swipeUp()
                pause(1.5)
                view = scan(app)
            }
        }
        if !isMedium || steps > 0 {
            shot("\(label)-large")
        }

        var expanded = false
        var step = 0
        while step < steps {
            if !expanded, let toggle = view.target(["gameDetail.timeline.toggle"]) {
                expanded = true
                tap(toggle, in: app)
                pause(1.5)
                shot("\(label)-timeline-expanded")
                view = scan(app)
            }
            guard let next = advance(app, from: view) else { break }
            step += 1
            shot("\(label)-scroll\(step)")
            view = next
        }
        if !expanded, steps > 0, let toggle = view.target(["gameDetail.timeline.toggle"]) {
            expanded = true
            tap(toggle, in: app)
            pause(1.5)
            shot("\(label)-timeline-expanded")
        }
        if wantsTimeline, !expanded {
            miss("\(label) gameDetail.timeline.toggle (a short timeline, or none)")
        }
        closeSheet(app, "gameDetail.close", what: label)
    }

    /// A sheet that has just been asked for: waits for its close button,
    /// shoots it and up to `steps` steps down it, and closes it. Whether
    /// it opened.
    @MainActor
    @discardableResult
    private func sheetTour(
        _ app: XCUIApplication,
        close identifier: String,
        label: String,
        settle: TimeInterval,
        steps: Int
    ) -> Bool {
        guard !stuck else { return false }
        guard element(identifier, in: app).waitForExistence(timeout: 8) else {
            miss("\(label) sheet")
            return false
        }
        pause(settle)
        shot(label)
        walk(app, "\(label)-scroll", steps: steps)
        closeSheet(app, identifier, what: label)
        return true
    }

    /// Closes the sheet whose close button has `identifier`: by the
    /// button, or pulled down if the button can't be tapped. Whether it
    /// has gone.
    @MainActor
    @discardableResult
    private func closeSheet(_ app: XCUIApplication, _ identifier: String, what: String) -> Bool {
        let close = element(identifier, in: app)
        for attempt in 0..<3 {
            guard close.exists else { return true }
            if attempt < 2, close.isHittable {
                close.tap()
            } else {
                // From the button's own height, which is the sheet's top.
                let height = app.frame.height
                let top = height > 0 ? min(max(close.frame.midY / height, 0.05), 0.85) : 0.09
                pullDown(app, from: top)
            }
            if close.waitForNonExistence(timeout: 3) {
                pause(0.7)
                return true
            }
        }
        miss("\(what) did not close: nothing more of this launch is captured")
        stuck = true
        return false
    }

    /// Closes a story: Safari's Done, or the app's own close button where
    /// the link wasn't a web page, or the sheet pulled down.
    @MainActor
    private func dismissArticle(_ app: XCUIApplication) {
        let buttons = [
            element("newsDetail.close", in: app),
            app.buttons["Done"].firstMatch,
            app.buttons["Close"].firstMatch,
        ]
        // Back on the page, its gear can be tapped again.
        let gear = app.buttons["home.settings"].firstMatch
        var tapped = false
        for _ in 0..<2 {
            guard let button = buttons.first(where: { $0.exists && $0.isHittable }) else { break }
            button.tap()
            tapped = true
            pause(1.2)
        }
        if tapped, !buttons.contains(where: { $0.exists && $0.isHittable }) { return }
        if gear.exists, gear.isHittable { return }
        pullDown(app, from: 0.09)
        pause(1.2)
        if gear.exists, gear.isHittable { return }
        miss("news article did not close: nothing more of this launch is captured")
        stuck = true
    }

    // MARK: Helpers

    private var fixturesPath: String {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("myTeamsTests")
            .appendingPathComponent("Fixtures")
            .path
    }

    /// The app, following `favorites`, in the appearance and text size
    /// asked for. `theme` is the brand palette for this launch
    /// (`BrandTheme.storageKey`), Classic unless told otherwise, so a
    /// palette an earlier run left stored never colours another's shots;
    /// `nil` leaves the stored one in charge.
    @MainActor
    private func launch(
        dark: Bool,
        favorites: String = bundledTeams,
        typeSize: TypeSize = .large,
        theme: String? = "classic",
        arguments: [String] = [],
        environment: [String: String] = [:]
    ) -> XCUIApplication {
        XCUIDevice.shared.appearance = dark ? .dark : .light
        let app = XCUIApplication()
        app.launchEnvironment["MYTEAMS_FAVORITES"] = favorites
        app.launchEnvironment.merge(environment) { _, new in new }
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", typeSize.rawValue]
        // The app's own Appearance setting (`AppAppearance.storageKey`), as
        // the device appearance alone doesn't reach a relaunched app here.
        app.launchArguments += ["-settings.appearance", dark ? "dark" : "light"]
        if let theme {
            app.launchArguments += ["-settings.theme", theme]
        }
        app.launchArguments += arguments
        stuck = false
        app.launch()
        return app
    }

    /// The app again, from cold, as it was launched: on Home, at its top,
    /// with nothing over it.
    @MainActor
    private func relaunch(_ app: XCUIApplication) {
        app.terminate()
        stuck = false
        app.launch()
    }

    @MainActor
    private func waitForHome(_ app: XCUIApplication) -> Bool {
        let gear = app.buttons["home.settings"]
        if gear.waitForExistence(timeout: 20) { return true }
        shot("home-never-appeared")
        miss("home")
        return false
    }

    /// Opens the bundled team at `index`, from Home: by its tab where the
    /// bar has room for it, else by its tile in Home's My Teams (an
    /// iPhone's bar holds two of the four; the rest are under "More"),
    /// else from the More list. Whether its page showed.
    @MainActor
    private func openTeam(_ app: XCUIApplication, index: Int) -> Bool {
        guard Self.bundledIDs.indices.contains(index) else {
            miss("team \(index + 1)")
            return false
        }
        let id = Self.bundledIDs[index]
        let name = Self.bundledNames[index]
        let header = element("teamPage.header", in: app)
        let named = NSPredicate(format: "label CONTAINS[c] %@", name)

        // By identifier, or by label on a launch whose bar lost its
        // identifiers.
        let tabs = [
            app.tabBars.buttons.matching(identifier: "teamPicker.team.\(id)").firstMatch,
            app.tabBars.buttons.matching(named).firstMatch,
        ]
        for tab in tabs where tab.exists && tab.isHittable {
            tab.tap()
            if header.waitForExistence(timeout: 8) { return true }
        }

        if let tile = reach("home.myTeams.\(id)", in: app, steps: 5) {
            tap(tile, in: app)
            if header.waitForExistence(timeout: 8) { return true }
        }

        let more = app.tabBars.buttons["More"].firstMatch
        if more.exists, more.isHittable {
            more.tap()
            pause(1)
            let rows = [
                app.cells.matching(named).firstMatch,
                app.staticTexts.matching(named).firstMatch,
            ]
            for row in rows where row.exists && row.isHittable {
                row.tap()
                if header.waitForExistence(timeout: 8) { return true }
            }
        }

        // Where the bar draws the tab, when it names none of them. The
        // header alone can't tell this team's page from the one before,
        // so the caller's captures are the check.
        tapTab(at: index + 1, in: app)
        pause(3)
        if header.waitForExistence(timeout: 8) {
            miss("team \(index + 1) (\(name)): opened by a tap at its tab's place, not by name")
            return true
        }

        shot("team\(index + 1)-not-found")
        miss("team \(index + 1) (\(name)): no tab, tile or More row opened its page")
        return false
    }

    @MainActor
    private func openSettings(_ app: XCUIApplication) -> Bool {
        let gear = app.buttons["home.settings"].firstMatch
        guard gear.waitForExistence(timeout: 5) else { miss("settings gear"); return false }
        let done = element("settings.done", in: app)
        // On a cold launch the bar can redraw under the first tap.
        for _ in 0..<3 where !done.exists {
            guard gear.exists, gear.isHittable else { break }
            gear.tap()
            _ = done.waitForExistence(timeout: 4)
        }
        if !done.exists { miss("settings"); return false }
        return true
    }

    /// Down a team's page to its roster, the last section: the first card
    /// clear of the bars.
    @MainActor
    private func reachRoster(_ app: XCUIApplication) -> Found? {
        // Most of the way in a few flicks, then a step at a time.
        for _ in 0..<4 {
            app.swipeUp(velocity: .fast)
        }
        pause(1)
        return reach("roster.player.", isPrefix: true, in: app, steps: 12)
    }

    /// A rail (the roster's cards, the hero's chips), at `y` points down
    /// the screen, slid most of a screen along; with `back`, back again.
    @MainActor
    private func slideRail(_ app: XCUIApplication, at y: CGFloat, back: Bool = false) {
        let height = app.frame.height
        guard !stuck, height > 0, y > 0, y < height else { return }
        let leading = CGVector(dx: 0.15, dy: y / height)
        let trailing = CGVector(dx: 0.85, dy: y / height)
        drag(app, from: back ? leading : trailing, to: back ? trailing : leading)
    }

    /// Scrolls the hero under the bar a quarter of the screen at a time,
    /// and shoots the bar once `marker` shows it has taken over: there at
    /// all, or with `inBar` up in the bar (a team page's name has the
    /// same identifier in its hero).
    @MainActor
    private func collapseBar(_ app: XCUIApplication, _ label: String, marker: String, inBar: Bool) {
        var collapsed = false
        for _ in 0..<3 {
            drag(app, from: CGVector(dx: 0.5, dy: 0.70), to: CGVector(dx: 0.5, dy: 0.44))
            pause(0.8)
            let view = scan(app)
            if let title = view.first(marker), !inBar || title.frame.midY < view.screen.height * 0.13 {
                collapsed = true
                break
            }
        }
        shot(label)
        if !collapsed { miss("\(label): \(marker) never took over the bar") }
    }

    /// Steps down whatever scrolls on screen, a shot a step ("<label>1",
    /// "<label>2", ...), until it stops moving or `steps` steps. How many
    /// it took.
    @MainActor
    @discardableResult
    private func walk(_ app: XCUIApplication, _ label: String, steps: Int) -> Int {
        guard steps > 0 else { return 0 }
        var view = scan(app)
        var taken = 0
        for step in 1...steps {
            guard let next = advance(app, from: view) else { break }
            shot("\(label)\(step)")
            taken = step
            view = next
        }
        return taken
    }

    /// One step down, and the screen after it; `nil` when nothing moved:
    /// the foot of the page.
    @MainActor
    private func advance(_ app: XCUIApplication, from view: Scan) -> Scan? {
        guard !stuck else { return nil }
        stepDown(app)
        pause(0.8)
        var next = scan(app)
        // Without a snapshot there's no telling: on, up to the caller's limit.
        guard view.isValid, next.isValid else { return next }
        if next.signature == view.signature {
            // A swallowed drag reads the same: asked once more, as a swipe.
            app.swipeUp()
            pause(0.8)
            next = scan(app)
            if !next.isValid { return next }
            if next.signature == view.signature { return nil }
        }
        return next
    }

    /// A step down the page: a drag of over half the screen, held at its
    /// end so nothing coasts. Shorter than the band `Scan.inBand` taps in,
    /// so nothing on the page passes through it between two steps.
    @MainActor
    private func stepDown(_ app: XCUIApplication) {
        drag(app, from: CGVector(dx: 0.5, dy: 0.78), to: CGVector(dx: 0.5, dy: 0.22))
    }

    /// A drag between two points of the screen, as fractions of it, held
    /// where it ends.
    @MainActor
    private func drag(_ app: XCUIApplication, from start: CGVector, to end: CGVector) {
        let from = app.coordinate(withNormalizedOffset: start)
        let to = app.coordinate(withNormalizedOffset: end)
        from.press(forDuration: 0.05, thenDragTo: to, withVelocity: .default, thenHoldForDuration: 0.25)
    }

    /// Pulls a sheet down from `top`, a fraction of the screen's height,
    /// to the screen's foot.
    @MainActor
    private func pullDown(_ app: XCUIApplication, from top: CGFloat) {
        let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: top))
        let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.97))
        from.press(forDuration: 0.05, thenDragTo: to)
    }

    /// Scrolls so that what is now `y` points down the screen comes to
    /// `fraction` of its height: at most three fifths of a screen a go.
    @MainActor
    private func bring(_ y: CGFloat, to fraction: CGFloat, in app: XCUIApplication, screen: CGRect) {
        guard screen.height > 0, y.isFinite else { return }
        let delta = y - screen.height * fraction
        guard abs(delta) > 24 else { return }
        let travel = min(abs(delta), screen.height * 0.6) / screen.height
        // Up the screen to bring up what is below; down it for what is above.
        let start: CGFloat = delta > 0 ? 0.5 + travel / 2 : 0.5 - travel / 2
        let end: CGFloat = delta > 0 ? 0.5 - travel / 2 : 0.5 + travel / 2
        drag(app, from: CGVector(dx: 0.5, dy: start), to: CGVector(dx: 0.5, dy: end))
    }

    /// Scrolls until the element with `identifier` (with `isPrefix`, one
    /// whose identifier starts with it) is clear of the bars, and returns
    /// it as found there; `nil` after `steps` tries. An element the
    /// snapshot has is scrolled straight to; one it hasn't (a lazy list's
    /// row, not made yet) is looked for down the page, or with `upward`
    /// back up it.
    @MainActor
    private func reach(
        _ identifier: String,
        isPrefix: Bool = false,
        upward: Bool = false,
        in app: XCUIApplication,
        steps: Int
    ) -> Found? {
        for attempt in 0...max(steps, 0) {
            guard !stuck else { return nil }
            let view = scan(app)
            let matches = view.found.filter { item in
                isPrefix ? item.identifier.hasPrefix(identifier) : item.identifier == identifier
            }
            if let hit = matches.first(where: { view.inBand($0.frame) }) { return hit }
            guard attempt < steps else { break }
            if let near = matches.first(where: { $0.frame.height > 0 && $0.frame.midY.isFinite }) {
                // Above the band: down to just inside it. Below: up to the middle.
                let above = near.frame.midY < view.screen.midY
                bring(near.frame.midY, to: above ? 0.3 : 0.55, in: app, screen: view.screen)
            } else if upward {
                // A short step: past the top of a sheet's list, a long one
                // would pull the sheet down with it.
                drag(app, from: CGVector(dx: 0.5, dy: 0.35), to: CGVector(dx: 0.5, dy: 0.65))
            } else {
                stepDown(app)
            }
            pause(0.7)
        }
        return nil
    }

    /// One snapshot of the app: every element with an identifier, and the
    /// fingerprint of every element's frame.
    @MainActor
    private func scan(_ app: XCUIApplication) -> Scan {
        var snapshot = try? app.snapshot()
        if snapshot == nil {
            pause(0.5)
            snapshot = try? app.snapshot()
        }
        guard let root = snapshot else { return Scan() }

        var view = Scan()
        view.isValid = true
        view.screen = root.frame
        var hasher = Hasher()
        var stack: [any XCUIElementSnapshot] = [root]
        while let node = stack.popLast() {
            let frame = node.frame
            hasher.combine(frame.minX.rounded())
            hasher.combine(frame.minY.rounded())
            hasher.combine(frame.width.rounded())
            hasher.combine(frame.height.rounded())
            let identifier = node.identifier
            if !identifier.isEmpty {
                view.found.append(Found(
                    identifier: identifier,
                    label: node.label,
                    value: node.value as? String ?? "",
                    frame: frame,
                    isSelected: node.isSelected
                ))
            }
            stack.append(contentsOf: node.children.reversed())
        }
        view.signature = hasher.finalize()
        if view.screen.width <= 0 || view.screen.height <= 0 {
            view.screen = app.frame
        }
        return view
    }

    /// Taps where a scan found an element: its centre.
    @MainActor
    private func tap(_ found: Found, in app: XCUIApplication) {
        guard !stuck else { return }
        app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0))
            .withOffset(CGVector(dx: found.frame.midX, dy: found.frame.midY))
            .tap()
    }

    /// An open menu's item by its label, once it can be tapped: a menu
    /// item, or a button, as the system's menus list theirs.
    @MainActor
    private func menuItem(_ app: XCUIApplication, _ label: String, timeout: TimeInterval = 4) -> XCUIElement? {
        let deadline = Date().addingTimeInterval(timeout)
        repeat {
            let candidates = [
                app.menuItems[label].firstMatch,
                app.collectionViews.buttons[label].firstMatch,
                app.buttons[label].firstMatch,
            ]
            if let item = candidates.first(where: { $0.exists && $0.isHittable }) { return item }
            pause(0.3)
        } while Date() < deadline
        return nil
    }

    /// Puts away a menu that may be open: a tap at the screen's leading
    /// edge, under the bar, outside any menu.
    @MainActor
    private func dismissMenu(_ app: XCUIApplication) {
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.14)).tap()
        pause(0.8)
    }

    /// Answers an alert over the app, if one shows: OK where it has one
    /// (iOS confirming a changed app icon), else its first button (the
    /// notification prompt's "Don't Allow").
    @MainActor
    private func dismissAlerts(_ app: XCUIApplication) {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for alert in [app.alerts.firstMatch, springboard.alerts.firstMatch] {
            guard alert.waitForExistence(timeout: 1) else { continue }
            let confirm = alert.buttons["OK"].firstMatch
            if confirm.exists, confirm.isHittable {
                confirm.tap()
            } else {
                alert.buttons.element(boundBy: 0).tapIfExists()
            }
            pause(0.8)
        }
    }

    @MainActor
    private func element(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)[identifier].firstMatch
    }

    private func pause(_ seconds: TimeInterval) {
        RunLoop.current.run(until: Date().addingTimeInterval(seconds))
    }

    /// A tap where an iPhone's floating bar draws its tab at `position`
    /// of `count` (Home is 0): for a launch whose bar gives the tests
    /// neither identifiers nor labels. Measured from the captures of a bar
    /// of five.
    @MainActor
    private func tapTab(at position: Int, of count: Int = 5, in app: XCUIApplication) {
        // An iPad's bar is elsewhere, and names its tabs.
        guard count > 1, app.windows.firstMatch.frame.width < 600 else { return }
        let first = 0.187, last = 0.87
        let x = first + (last - first) * Double(position) / Double(count - 1)
        app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: 0.94)).tap()
    }

    private var outputDirectory: URL? {
        guard let path = ProcessInfo.processInfo.environment["AUDIT_SHOTS_DIR"], !path.isEmpty else { return nil }
        let url = URL(fileURLWithPath: path)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @MainActor
    private func shot(_ screen: String) {
        counter += 1
        let name = String(format: "%@__%02d-%@", run, counter, screen)
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        if let dir = outputDirectory {
            try? screenshot.pngRepresentation.write(to: dir.appendingPathComponent("\(name).png"))
        }
    }

    private func miss(_ what: String) {
        guard let dir = outputDirectory else { return }
        let line = "\(run): missed \(what)\n"
        let file = dir.appendingPathComponent("_missed.txt")
        if let handle = try? FileHandle(forWritingTo: file) {
            handle.seekToEndOfFile()
            handle.write(Data(line.utf8))
            try? handle.close()
        } else {
            try? Data(line.utf8).write(to: file)
        }
    }
}

@MainActor
private extension XCUIElement {
    func tapIfExists() {
        if exists && isHittable { tap() }
    }
}
