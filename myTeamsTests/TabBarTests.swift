//
//  TabBarTests.swift
//  myTeamsTests
//
//  Created by Stephen Rector on 10/4/26.
//  Copyright © 2026 Stephen Rector. All rights reserved.
//

import Foundation
import Testing
import UIKit

@testable import myTeams

/// How many favorites the system tab bar shows before "More"
/// (`HomeTabs.barCount`). The bar holds teams only: adding teams is in
/// Settings (t_fa6748f4).
@Suite("Tab bar")
struct TabBarTests {
    @Test("Every team is in the bar while they all fit")
    func allInTheBarWhileTheyFit() {
        #expect(HomeTabs.barCount(teamCount: 0, barCapacity: HomeTabs.compactCapacity) == 0)
        #expect(HomeTabs.barCount(teamCount: 1, barCapacity: HomeTabs.compactCapacity) == 1)
        // No Teams tab taking a slot: five teams fill the bar.
        #expect(HomeTabs.barCount(teamCount: 5, barCapacity: HomeTabs.compactCapacity) == 5)
    }

    @Test("Past the bar's capacity the bar shows one fewer and More lists the rest")
    func restUnderMoreOnceTheyOverflow() {
        // Six favorites: four in the bar, then More with the other two.
        #expect(HomeTabs.barCount(teamCount: 6, barCapacity: HomeTabs.compactCapacity) == 4)
        #expect(HomeTabs.barCount(teamCount: 12, barCapacity: HomeTabs.compactCapacity) == 4)
    }

    @Test("With no limit on the bar every team is in it")
    func allInTheBarWithoutALimit() {
        #expect(HomeTabs.barCount(teamCount: 12, barCapacity: nil) == 12)
    }

    @Test("No tab bar until there's a team to switch to (H9)")
    func noBarWithoutTeams() {
        #expect(!HomeTabs.showsTabBar(teamCount: 0))
        #expect(HomeTabs.showsTabBar(teamCount: 1))
        #expect(HomeTabs.showsTabBar(teamCount: 6))
    }

    @Test("A grey theme's selected tab is drawn in label ink; colourful themes keep their accent (A4)")
    func graphiteSelectedTab() {
        #expect(HomeTabs.selectedTabUsesLabelInk(.graphite))
        #expect(!HomeTabs.selectedTabUsesLabelInk(.classic))
        for theme in BrandTheme.allCases where theme != .graphite {
            #expect(!HomeTabs.selectedTabUsesLabelInk(theme), "\(theme)")
        }
    }

    @Test("Where the bar floats over the pages' heroes the selected tab is in label ink, whatever the theme")
    func selectedTabOverAHero() {
        for theme in BrandTheme.allCases {
            #expect(HomeTabs.selectedTabUsesLabelInk(theme, floatsOverHero: true), "\(theme)")
            #expect(
                HomeTabs.selectedTabUsesLabelInk(theme, floatsOverHero: false) == HomeTabs.selectedTabUsesLabelInk(theme),
                "\(theme)"
            )
        }
    }

    @Test("Reduce Transparency, the system's or the launch stand-in, makes the bar opaque (A1)")
    func opaqueBarUnderReduceTransparency() {
        let off = Theme.LaunchAccessibility(environment: [:])
        let on = Theme.LaunchAccessibility(environment: [Theme.LaunchAccessibility.reduceTransparencyKey: "1"])
        #expect(!HomeTabs.opaqueBar(systemReduceTransparency: false, launch: off))
        #expect(HomeTabs.opaqueBar(systemReduceTransparency: true, launch: off))
        #expect(HomeTabs.opaqueBar(systemReduceTransparency: false, launch: on))
    }
}

/// Choosing a team from the bar's "More" list loads its page, as a tap on
/// its tab would (t_fa6748f4): both go through `HomeRouting.teamChosen`.
@Suite("Choosing a team")
struct TeamChosenTests {
    private let teams = [
        "football/nfl:12", "baseball/mlb:7", "soccer/usa.1:186",
        "basketball/mens-college-basketball:2305", "hockey/nhl:24", "football/nfl:13",
    ]

    /// A team the compact bar lists under "More".
    private var moreTeam: String {
        let barCount = HomeTabs.barCount(teamCount: teams.count, barCapacity: HomeTabs.compactCapacity)
        return teams[barCount]
    }

    @Test("A team picked from More is selected")
    func morePickSelectsTheTeam() {
        let start = HomeRouting.State(selection: teams[0], pendingLink: nil)
        let next = HomeRouting.teamChosen(start, team: moreTeam, teams: teams)
        #expect(next.selection == moreTeam)
    }

    @Test("A pick from More makes the same change as a tap on a bar tab")
    func morePickMatchesATabTap() {
        let start = HomeRouting.State(selection: teams[0], pendingLink: nil, showsSettings: false)
        let fromMore = HomeRouting.teamChosen(start, team: moreTeam, teams: teams)
        // What the tab view's selection would have been set to by a tap.
        var tapped = start
        tapped.selection = moreTeam
        #expect(fromMore == tapped)
        // And a bar tab goes the same way.
        let barTap = HomeRouting.teamChosen(start, team: teams[1], teams: teams)
        #expect(barTap.selection == teams[1])
        #expect(barTap.pendingLink == start.pendingLink)
        #expect(barTap.showsSettings == start.showsSettings)
    }

    @Test("Choosing the team already selected changes nothing")
    func choosingTheSelectedTeamIsANoOp() {
        let start = HomeRouting.State(selection: moreTeam, pendingLink: nil)
        #expect(HomeRouting.teamChosen(start, team: moreTeam, teams: teams) == start)
    }

    @Test("A team no longer followed isn't selected")
    func unknownTeamIsIgnored() {
        let start = HomeRouting.State(selection: teams[0], pendingLink: nil)
        #expect(HomeRouting.teamChosen(start, team: "football/nfl:99", teams: teams) == start)
    }

    @Test("Choosing a team leaves Settings and a pending link alone")
    func leavesTheRestAlone() {
        let start = HomeRouting.State(selection: teams[0], pendingLink: teams[2], showsSettings: true)
        let next = HomeRouting.teamChosen(start, team: moreTeam, teams: teams)
        #expect(next.selection == moreTeam)
        #expect(next.pendingLink == teams[2])
        #expect(next.showsSettings)
    }
}

/// Home's tab (t_0b94af11): first in the bar, where the app opens, and
/// always there to choose, whatever the favorites.
@Suite("Home tab")
struct HomeTabTests {
    private let chiefs = "football/nfl:12"
    private let royals = "baseball/mlb:7"
    /// Duke, which nobody here follows.
    private var duke: TeamRef {
        TeamRef.placeholder(id: "basketball/mens-college-basketball:150")!
    }

    @Test("Home stays selected as the favorites resolve and change")
    func homeSurvivesResolving() {
        let home = HomeRouting.State(selection: HomeTabs.homeID, pendingLink: nil)
        #expect(HomeRouting.favoritesResolved(home, teams: [chiefs, royals]) == home)
        #expect(HomeRouting.favoritesResolved(home, teams: []) == home)
    }

    @Test("A widget link still opens its team's tab over Home")
    func linkLeavesHome() {
        let linked = HomeRouting.State(selection: HomeTabs.homeID, pendingLink: royals)
        let next = HomeRouting.linkChanged(linked, teams: [chiefs, royals], favoriteIDs: [chiefs, royals])
        #expect(next.selection == royals)
        #expect(next.pendingLink == nil)
    }

    @Test("Home's tab can always be chosen")
    func homeChosen() {
        let onTeam = HomeRouting.State(selection: chiefs, pendingLink: nil)
        #expect(HomeRouting.teamChosen(onTeam, team: HomeTabs.homeID, teams: [chiefs]).selection == HomeTabs.homeID)
        #expect(HomeRouting.teamChosen(onTeam, team: HomeTabs.homeID, teams: []).selection == HomeTabs.homeID)
    }

    @Test("A tap on the selected tab pops what was pushed over it; a tap on another tab chooses it and keeps both stacks")
    func tabTappedAgain() {
        var visiting = HomeRouting.State(selection: HomeTabs.homeID, pendingLink: nil)
        visiting.visits[HomeTabs.homeID] = [TeamVisit(team: duke)]
        visiting.visits[chiefs] = [TeamVisit(team: duke)]

        let popped = HomeRouting.tabTapped(visiting, tab: HomeTabs.homeID, teams: [chiefs])
        #expect(popped.selection == HomeTabs.homeID)
        #expect(popped.visits[HomeTabs.homeID] == nil)
        #expect(popped.visits[chiefs] == [TeamVisit(team: duke)])

        let moved = HomeRouting.tabTapped(visiting, tab: chiefs, teams: [chiefs])
        #expect(moved.selection == chiefs)
        #expect(moved.visits == visiting.visits)
        // The same tab again: its own page.
        #expect(HomeRouting.tabTapped(moved, tab: chiefs, teams: [chiefs]).visits[chiefs] == nil)
        // A tab that isn't one of the bar's changes nothing.
        #expect(HomeRouting.tabTapped(visiting, tab: "football/nfl:99", teams: [chiefs]) == visiting)
    }

    @Test("From Home a favorite opens its tab, and another team's page is pushed over Home")
    func teamOpenedFromHome() {
        let home = HomeRouting.State(selection: HomeTabs.homeID, pendingLink: nil)
        #expect(HomeRouting.teamOpened(home, team: TeamRef.chiefs, teams: [chiefs]).selection == chiefs)
        let visiting = HomeRouting.teamOpened(home, team: duke, teams: [chiefs])
        #expect(visiting.selection == HomeTabs.homeID)
        #expect(visiting.visits[HomeTabs.homeID] == [TeamVisit(team: duke)])
        // Not pushed twice, and with no favorites at all Home still holds it.
        #expect(HomeRouting.teamOpened(visiting, team: duke, teams: [chiefs]) == visiting)
        #expect(HomeRouting.teamOpened(home, team: duke, teams: []).visits[HomeTabs.homeID] == [TeamVisit(team: duke)])
        // The favorites resolving again leaves Home's pushed page alone.
        #expect(HomeRouting.favoritesResolved(visiting, teams: [chiefs]).visits[HomeTabs.homeID] == [TeamVisit(team: duke)])
    }

    @Test("Home's id never names a team")
    func homeIsNotATeam() {
        #expect(TeamRef.parse(id: HomeTabs.homeID) == nil)
    }

    @Test("Search is a tab at regular width and a button in Home's bar at compact width")
    func searchPlacement() {
        #expect(HomeTabs.searchIsTab(isCompactWidth: false))
        #expect(!HomeTabs.searchIsTab(isCompactWidth: true))
        #expect(HomeTabs.fixedTabCount(searchIsTab: true) == 2)
        #expect(HomeTabs.fixedTabCount(searchIsTab: false) == 1)
    }

    @Test("At compact width Home and four teams fill the bar; a fifth brings More")
    func homeTakesOneSlot() {
        let teamRoom = HomeTabs.compactCapacity - HomeTabs.fixedTabCount(searchIsTab: false)
        // Home and four teams: every team in the bar, no "More".
        #expect(HomeTabs.barCount(teamCount: 3, barCapacity: teamRoom) == 3)
        #expect(HomeTabs.barCount(teamCount: 4, barCapacity: teamRoom) == 4)
        // A fifth team: Home, three teams and "More" listing the other two.
        #expect(HomeTabs.barCount(teamCount: 5, barCapacity: teamRoom) == 3)
        #expect(HomeTabs.barCount(teamCount: 12, barCapacity: teamRoom) == 3)
        // However many teams, the bar never holds more than its capacity:
        // Home, the teams in the bar, and "More" once needed.
        for count in 0...12 {
            let inBar = HomeTabs.barCount(teamCount: count, barCapacity: teamRoom)
            let more = inBar < count ? 1 : 0
            #expect(HomeTabs.fixedTabCount(searchIsTab: false) + inBar + more <= HomeTabs.compactCapacity)
            #expect(inBar <= count)
        }
    }

    @Test("With no limit on the bar (iPad) every team is in it beside Home and Search")
    func regularWidthHoldsEveryTeam() {
        #expect(HomeTabs.barCount(teamCount: 9, barCapacity: nil) == 9)
    }
}

/// Search: a tab (iOS 26's search role) at regular width, a button in
/// Home's bar at compact width, and never one favorite's.
@Suite("Search tab")
struct SearchTabTests {
    private let chiefs = "football/nfl:12"
    private let royals = "baseball/mlb:7"
    /// Duke, which nobody here follows.
    private var duke: TeamRef {
        TeamRef.placeholder(id: "basketball/mens-college-basketball:150")!
    }

    @Test("Search's id never names a team, nor Home's")
    func searchIsNotATeam() {
        #expect(TeamRef.parse(id: HomeTabs.searchID) == nil)
        #expect(HomeTabs.searchID != HomeTabs.homeID)
        #expect(HomeTabs.isFixedTab(HomeTabs.searchID))
        #expect(HomeTabs.isFixedTab(HomeTabs.homeID))
        #expect(!HomeTabs.isFixedTab(chiefs))
    }

    @Test("Search's tab can be chosen whatever the favorites")
    func searchChosen() {
        let onTeam = HomeRouting.State(selection: chiefs, pendingLink: nil)
        #expect(HomeRouting.teamChosen(onTeam, team: HomeTabs.searchID, teams: [chiefs]).selection == HomeTabs.searchID)
        let onSearch = HomeRouting.State(selection: HomeTabs.searchID, pendingLink: nil)
        #expect(HomeRouting.teamChosen(onSearch, team: chiefs, teams: [chiefs]).selection == chiefs)
    }

    @Test("Following a team from Search adds its tab and stays on Search")
    func searchSurvivesAFollow() {
        let onSearch = HomeRouting.State(selection: HomeTabs.searchID, pendingLink: nil)
        #expect(HomeRouting.favoritesResolved(onSearch, teams: [chiefs]) == onSearch)
        #expect(HomeRouting.favoritesResolved(onSearch, teams: [chiefs, royals]) == onSearch)
    }

    @Test("With the last team unfollowed, Search falls back to Home: no bar holds it (H9)")
    func searchFallsBackWithNoTeams() {
        let onSearch = HomeRouting.State(selection: HomeTabs.searchID, pendingLink: nil)
        #expect(HomeRouting.favoritesResolved(onSearch, teams: []).selection == HomeTabs.homeID)
    }

    @Test("A widget link still opens its team's tab over Search")
    func linkLeavesSearch() {
        let linked = HomeRouting.State(selection: HomeTabs.searchID, pendingLink: royals)
        let next = HomeRouting.linkChanged(linked, teams: [chiefs, royals], favoriteIDs: [chiefs, royals])
        #expect(next.selection == royals)
        #expect(next.pendingLink == nil)
    }

    @Test("No banner is skipped on Home or Search; a team's tab skips its own (C-8)")
    func alertTeam() {
        #expect(HomeTabs.alertTeamID(forTab: HomeTabs.homeID) == nil)
        #expect(HomeTabs.alertTeamID(forTab: HomeTabs.searchID) == nil)
        #expect(HomeTabs.alertTeamID(forTab: chiefs) == chiefs)
    }

    @Test("A page on Search's stack pushes any team's page there, once")
    func searchStackPushes() {
        var path: [TeamBrowserView.Route] = [.sport(.basketball), .league(.nba)]
        path = HomeRouting.searchPath(path, opening: duke)
        #expect(path == [.sport(.basketball), .league(.nba), .team(duke)])
        // A player on Duke's own page asks for Duke: nothing to push.
        #expect(HomeRouting.searchPath(path, opening: duke) == path)
        // A favorite is pushed too: the reader is browsing in Search.
        let followed = HomeRouting.searchPath(path, opening: .chiefs)
        #expect(followed.last == TeamBrowserView.Route.team(.chiefs))
        #expect(followed.count == 4)
    }

    @Test("Search stays open as the width moves it between the bar and Home's button")
    func searchFollowsTheWidth() {
        // Open over the tabs, then the bar gains Search's tab: on the tab.
        let widened = HomeRouting.searchPlaced(selection: HomeTabs.homeID, showsCover: true, isTab: true)
        #expect(widened.selection == HomeTabs.searchID)
        #expect(!widened.showsCover)
        // On Search's tab, then the bar loses it: open over Home.
        let narrowed = HomeRouting.searchPlaced(selection: HomeTabs.searchID, showsCover: false, isTab: false)
        #expect(narrowed.selection == HomeTabs.homeID)
        #expect(narrowed.showsCover)
        // Closed stays closed, on whatever tab.
        let onTeam = HomeRouting.searchPlaced(selection: chiefs, showsCover: false, isTab: true)
        #expect(onTeam.selection == chiefs)
        #expect(!onTeam.showsCover)
        let stillOnTeam = HomeRouting.searchPlaced(selection: chiefs, showsCover: false, isTab: false)
        #expect(stillOnTeam.selection == chiefs)
        #expect(!stillOnTeam.showsCover)
        // Open over a team's tab at compact width stays as it is.
        let open = HomeRouting.searchPlaced(selection: chiefs, showsCover: true, isTab: false)
        #expect(open.selection == chiefs)
        #expect(open.showsCover)
    }

    @Test("teamOpened never touches Search's state: Home pushes on its stack instead")
    func teamOpenedFromSearch() {
        let onSearch = HomeRouting.State(selection: HomeTabs.searchID, pendingLink: nil)
        #expect(HomeRouting.teamOpened(onSearch, team: duke, teams: [chiefs]) == onSearch)
    }
}

/// Settings belongs to `Home`, not to a team's page, so it outlives the
/// page (A-5): `HomeRouting` moves the selection but never closes it.
@Suite("Settings sheet lifecycle")
struct SettingsSheetLifecycleTests {
    private let chiefs = "football/nfl:12"
    private let royals = "baseball/mlb:7"
    private let sporting = "soccer/usa.1:186"

    @Test("Removing the team on screen in Manage Teams leaves Settings open")
    func survivesRemovingTheCurrentTeam() {
        let open = HomeRouting.State(selection: chiefs, pendingLink: nil, showsSettings: true)
        // Settings → Manage Teams unfollows the Chiefs; the favorites resolve
        // without them and the selection moves to the next team.
        let next = HomeRouting.favoritesResolved(open, teams: [royals, sporting])
        #expect(next.selection == royals)
        #expect(next.showsSettings)
    }

    @Test("Removing every team leaves Settings open")
    func survivesRemovingEveryTeam() {
        let open = HomeRouting.State(selection: chiefs, pendingLink: nil, showsSettings: true)
        let next = HomeRouting.favoritesResolved(open, teams: [])
        // Home, the one tab left.
        #expect(next.selection == HomeTabs.homeID)
        #expect(next.showsSettings)
    }

    @Test("A widget link arriving while Settings is open leaves it open")
    func survivesALink() {
        let open = HomeRouting.State(selection: chiefs, pendingLink: royals, showsSettings: true)
        let linked = HomeRouting.linkChanged(open, teams: [chiefs, royals], favoriteIDs: [chiefs, royals])
        #expect(linked.selection == royals)
        #expect(linked.showsSettings)
        // And one that resolves later, with the favorites.
        let pending = HomeRouting.State(selection: chiefs, pendingLink: sporting, showsSettings: true)
        let resolved = HomeRouting.favoritesResolved(pending, teams: [chiefs, sporting])
        #expect(resolved.selection == sporting)
        #expect(resolved.showsSettings)
    }

    @Test("Routing never opens Settings by itself")
    func closedStaysClosed() {
        let closed = HomeRouting.State(selection: chiefs, pendingLink: nil)
        #expect(!closed.showsSettings)
        #expect(!HomeRouting.favoritesResolved(closed, teams: [royals]).showsSettings)
    }
}

/// The tab crests' cache key (A-17) and the bar crest's contrast outline
/// (B-4, t_fa6748f4).
@Suite("Tab and bar crests")
@MainActor
struct CrestTests {
    @Test("A stored crest's key changes with its file's modification date")
    func sourceKeyFollowsTheFile() {
        let path = "/Logos/favorites/football.nfl_12.default.png"
        let before = Date(timeIntervalSinceReferenceDate: 1_000)
        let after = Date(timeIntervalSinceReferenceDate: 2_000)
        #expect(TabCrest.sourceKey(path: path, modified: before) == TabCrest.sourceKey(path: path, modified: before))
        #expect(TabCrest.sourceKey(path: path, modified: before) != TabCrest.sourceKey(path: path, modified: after))
        #expect(TabCrest.sourceKey(path: path, modified: before)
            != TabCrest.sourceKey(path: "/Logos/catalog/football.nfl_12.default.png", modified: before))
    }

    @Test("A crest close to the bar's colour gets an outline; one that stands out doesn't")
    func outlineOnLowContrast() throws {
        let red = try #require(TeamColors.relativeLuminance(hex: "E31837"))
        // A red crest on its own red bar.
        #expect(BarCrest.crestNeedsOutline(dominantLuminance: red, heroHex: "E31837"))
        // A white crest on a pale yellow bar.
        #expect(BarCrest.crestNeedsOutline(dominantLuminance: 1, heroHex: "FFF2A8"))
        // A navy crest on black.
        let navy = try #require(TeamColors.relativeLuminance(hex: "0B1F3A"))
        #expect(BarCrest.crestNeedsOutline(dominantLuminance: navy, heroHex: "000000"))
        // White on navy, black on gold: no outline.
        #expect(!BarCrest.crestNeedsOutline(dominantLuminance: 1, heroHex: "0B1F3A"))
        #expect(!BarCrest.crestNeedsOutline(dominantLuminance: 0, heroHex: "FFB612"))
    }

    @Test("The outline goes on below the minimum contrast and off above it")
    func outlineThreshold() {
        // On black (luminance 0) the contrast is (L + 0.05) / 0.05, so the
        // minimum falls at this luminance.
        let atMinimum = BarCrest.minimumContrast * 0.05 - 0.05
        #expect(!BarCrest.crestNeedsOutline(dominantLuminance: atMinimum + 0.01, heroHex: "000000"))
        #expect(BarCrest.crestNeedsOutline(dominantLuminance: atMinimum - 0.01, heroHex: "000000"))
        #expect(BarCrest.crestNeedsOutline(dominantLuminance: 0, heroHex: "000000"))
    }

    @Test("A bar colour that isn't hex never outlines")
    func outlineNeedsAHex() {
        #expect(!BarCrest.crestNeedsOutline(dominantLuminance: 0.5, heroHex: ""))
        #expect(!BarCrest.crestNeedsOutline(dominantLuminance: 0.5, heroHex: "red"))
    }

    @Test("A crest's dominant shade is its biggest opaque area, not the transparency around it")
    func dominantLuminance() throws {
        let size = CGSize(width: 48, height: 48)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        // Three quarters white, a quarter black, on a transparent corner.
        let image = UIGraphicsImageRenderer(size: size, format: format).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 48, height: 36))
            UIColor.black.setFill()
            context.fill(CGRect(x: 0, y: 36, width: 36, height: 12))
        }
        let luminance = try #require(BarCrest.dominantLuminance(of: image))
        #expect(luminance > 0.9)

        let clear = UIGraphicsImageRenderer(size: size, format: format).image { _ in }
        #expect(BarCrest.dominantLuminance(of: clear) == nil)
    }
}

/// What a team page's header says under the team's name
/// (`TeamHeaderSummary`).
@Suite("Team page header")
struct TeamHeaderSummaryTests {
    private let chiefs = TeamRef.chiefs

    private func game(
        pointer: Int,
        opponent: String = "Raiders",
        home: Bool = true,
        completed: Bool,
        date: Date = .now
    ) -> Game {
        Game(
            team: "Chiefs", opponent: opponent, score: "", opponentScore: "",
            time: "", date: "", dateAsDate: date, opponentLogo: "", channel: "",
            location: "", gameHome: home, gameID: "\(pointer)", pointer: pointer,
            gameWin: false, completed: completed, competitionName: "",
            cancelled: false, postponed: false, gameClock: "",
            gamePeriod: "", gameHalftime: false
        )
    }

    private func entry(_ teamID: String, rank: Int?) -> StandingsEntry {
        StandingsEntry(
            teamID: teamID, name: teamID, shortName: teamID, abbreviation: teamID,
            logoURL: nil, record: Record(wins: 0, losses: 0, format: .winLoss), rank: rank,
            gamesBehind: "", conferenceRecord: "", goalDifference: "", streak: "",
            note: "", noteColorHex: "", clincher: ""
        )
    }

    private func standings(_ kind: StandingsKind, rank: Int?, group name: String = "AFC West", shortName: String = "") -> Standings {
        Standings(kind: kind, seasonDisplayName: "", groups: [
            StandingsGroup(id: "1", name: name, abbreviation: "AFCW", entries: [
                entry("13", rank: 1), entry("12", rank: rank),
            ], shortName: shortName),
        ])
    }

    @Test("Nothing to say before the feeds load")
    func empty() {
        let summary = TeamHeaderSummary(
            team: chiefs, games: [], nextGame: 0,
            record: Record(wins: 0, losses: 0, format: .winLoss), standings: nil
        )
        #expect(summary == TeamHeaderSummary())
        #expect(summary.recordLine == nil)
    }

    @Test("The record and the table position share a line")
    func recordLine() {
        let summary = TeamHeaderSummary(
            team: chiefs, games: [game(pointer: 0, completed: true)], nextGame: 0,
            record: Record(wins: 10, losses: 6, format: .winLoss), standings: standings(.records, rank: 2)
        )
        #expect(summary.record == "10-6")
        #expect(summary.standing == "2nd AFC West")
        #expect(summary.recordLine == "10-6 · 2nd AFC West")
        #expect(TeamHeaderSummary(record: "4-1-0").recordLine == "4-1-0")
    }

    @Test("One template: record · short rank, a division bare and anything wider with \"in\" (T1)")
    func shortRank() {
        // "4-0 · 1st AFC West", "69-93 · 13th in AL", "6-4-19 · 15th in West".
        #expect(TeamHeaderSummary(record: "4-0", standing: TeamHeaderSummary.standing(of: "12", in: standings(.records, rank: 1)))
            .recordLine == "4-0 · 1st AFC West")
        #expect(TeamHeaderSummary.standing(of: "12", in: standings(.records, rank: 13, group: "American League")) == "13th in AL")
        #expect(TeamHeaderSummary.standing(of: "12", in: standings(.records, rank: 15, group: "Western Conference")) == "15th in West")
        #expect(TeamHeaderSummary.standing(of: "12", in: standings(.records, rank: 2, group: "AL Central")) == "2nd AL Central")
        #expect(TeamHeaderSummary.standing(of: "12", in: standings(.records, rank: 3, group: "American Football Conference")) == "3rd in AFC")
        // The feed's own short name wins: "Big 12" for "Big 12 Conference".
        #expect(TeamHeaderSummary.standing(of: "12", in: standings(.records, rank: 4, group: "Big 12 Conference", shortName: "Big 12")) == "4th in Big 12")
        #expect(TeamHeaderSummary.standing(of: "12", in: standings(.records, rank: 4, group: "Mountain West Conference")) == "4th in Mountain West")
    }

    @Test("The second line: the next game, else that the season is complete (T1, T8)")
    func detailLine() {
        #expect(TeamHeaderSummary(nextGame: "vs Chargers · Sun, Oct 18").detailLine == "Next vs Chargers · Sun, Oct 18")
        #expect(TeamHeaderSummary(seasonComplete: true).detailLine == "Season complete")
        #expect(TeamHeaderSummary(nextGame: "vs Chargers · Sun, Oct 18", seasonComplete: true).detailLine == "Next vs Chargers · Sun, Oct 18")
        #expect(TeamHeaderSummary().detailLine == nil)
    }

    @Test("A season is complete once every game is played and the last is two weeks past, or the schedule is empty after a season with a record (T8)")
    func seasonComplete() {
        let now = Date(timeIntervalSince1970: 1_792_000_000)
        let day: TimeInterval = 24 * 60 * 60
        let played = [
            game(pointer: 0, completed: true, date: now - 40 * day),
            game(pointer: 1, completed: true, date: now - 20 * day),
        ]
        #expect(TeamHeaderSummary.seasonComplete(games: played, nextGame: 1, standingsRecord: nil, scheduleLoaded: true, now: now))
        // A playoff team's wait for its next round is not the season's end.
        let recent = [game(pointer: 0, completed: true, date: now - 3 * day)]
        #expect(!TeamHeaderSummary.seasonComplete(games: recent, nextGame: 0, standingsRecord: nil, scheduleLoaded: true, now: now))
        // A game still to come.
        let upcoming = played + [game(pointer: 2, completed: false, date: now + 3 * day)]
        #expect(!TeamHeaderSummary.seasonComplete(games: upcoming, nextGame: 2, standingsRecord: nil, scheduleLoaded: true, now: now))
        // An empty schedule after a season with a record: the Royals in October.
        #expect(TeamHeaderSummary.seasonComplete(games: [], nextGame: 0, standingsRecord: "69-93", scheduleLoaded: true, now: now))
        #expect(!TeamHeaderSummary.seasonComplete(games: [], nextGame: 0, standingsRecord: nil, scheduleLoaded: true, now: now))
        // Nothing said before the schedule answers, or when it failed.
        #expect(!TeamHeaderSummary.seasonComplete(games: [], nextGame: 0, standingsRecord: "69-93", scheduleLoaded: false, now: now))

        let summary = TeamHeaderSummary(
            team: chiefs, games: played, nextGame: 1,
            record: Record(wins: 2, losses: 0, format: .winLoss), standings: nil, now: now
        )
        #expect(summary.seasonComplete)
        #expect(summary.detailLine == "Season complete")
    }

    @Test("A poll gives a rank; an unranked team or one not in the table gives nothing")
    func standing() {
        #expect(TeamHeaderSummary.standing(of: "12", in: standings(.rankings, rank: 5)) == "No. 5 in AFC West")
        #expect(TeamHeaderSummary.standing(of: "12", in: standings(.pointsTable, rank: 13)) == "13th AFC West")
        #expect(TeamHeaderSummary.standing(of: "12", in: standings(.records, rank: nil)) == nil)
        #expect(TeamHeaderSummary.standing(of: "12", in: standings(.records, rank: 0)) == nil)
        #expect(TeamHeaderSummary.standing(of: "99", in: standings(.records, rank: 2)) == nil)
    }

    @Test("The next game reads vs at home and at away, until the season is played out")
    func nextGame() throws {
        let home = try #require(TeamHeaderSummary.upcoming(games: [game(pointer: 0, completed: false)], nextGame: 0))
        #expect(home.hasPrefix("vs Raiders · "))
        let away = try #require(TeamHeaderSummary.upcoming(
            games: [game(pointer: 0, completed: true), game(pointer: 1, opponent: "Broncos", home: false, completed: false)],
            nextGame: 1
        ))
        #expect(away.hasPrefix("at Broncos · "))
        // `getNextGame` clamps to the last game once all are played.
        #expect(TeamHeaderSummary.upcoming(games: [game(pointer: 0, completed: true)], nextGame: 0) == nil)
        #expect(TeamHeaderSummary.upcoming(games: [], nextGame: 0) == nil)
    }
}

/// What the chip at the foot of a team page's hero says
/// (`TeamHeroChipContent`).
@Suite("Team page hero chip")
struct TeamHeroChipTests {
    /// Fixed so the labels don't depend on the machine running the tests.
    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        calendar.locale = Locale(identifier: "en_US")
        return calendar
    }()

    /// Sunday, Oct 4, 2026, 12:00 UTC.
    private static let now = Date(timeIntervalSince1970: 1_791_115_200)

    private func game(
        id: String = "1",
        opponent: String = "Seahawks",
        score: String = "",
        opponentScore: String = "",
        start: Date = TeamHeroChipTests.now.addingTimeInterval(86_400),
        date: String = "Oct 05, 2026",
        channel: String = "NBC",
        home: Bool = false,
        win: Bool = false,
        completed: Bool = false,
        cancelled: Bool = false,
        postponed: Bool = false,
        clock: String = "",
        period: String = ""
    ) -> Game {
        Game(
            team: "Chiefs", opponent: opponent, score: score, opponentScore: opponentScore,
            time: "", date: date, dateAsDate: start, opponentLogo: "", channel: channel,
            location: "", gameHome: home, gameID: id, pointer: 0,
            gameWin: win, completed: completed, competitionName: "",
            cancelled: cancelled, postponed: postponed, gameClock: clock,
            gamePeriod: period, gameHalftime: false
        )
    }

    private func chip(_ games: [Game], nextGame: Int = 0, liveScores: [String: LiveGameScore] = [:]) -> TeamHeroChipContent? {
        TeamHeroChipContent(
            games: games, nextGame: nextGame, liveScores: liveScores,
            league: .nfl, now: Self.now, calendar: Self.calendar
        )
    }

    @Test("The next game: where it is, then when and on what channel")
    func nextGame() throws {
        let tomorrow = Self.now.addingTimeInterval(86_400)
        let upcoming = try #require(chip([game()]))
        #expect(upcoming.phase == .next)
        #expect(upcoming.eyebrow == "Next")
        #expect(upcoming.title == "at Seahawks")
        let start = GameCardContent.startLabel(for: tomorrow, now: Self.now, calendar: Self.calendar)
        #expect(start.hasPrefix("Tomorrow "))
        #expect(upcoming.detail == "\(start) · NBC")
        #expect(upcoming.game.gameID == "1")
        #expect(upcoming.spokenLabel == "Next, at Seahawks, \(start) · NBC")

        // At home, and with no channel named, the start stands alone.
        let home = try #require(chip([game(opponent: "Chargers", channel: "TBD", home: true)]))
        #expect(home.title == "vs Chargers")
        #expect(home.detail == start)
    }

    @Test("Under way: the score leads, the team's first, over the period")
    func underWay() throws {
        let playing = game(start: Self.now.addingTimeInterval(-3_600), date: "Oct 04, 2026", clock: "14:14", period: "2")
        let live = try #require(chip([playing], liveScores: ["1": LiveGameScore(score: 14, opponentScore: 10)]))
        #expect(live.phase == .live)
        #expect(live.eyebrow == "Live")
        #expect(live.title == "14–10 at Seahawks")
        #expect(live.detail == GameCardContent.liveStage(of: playing, league: LeagueID.nfl.descriptor))

        // No score polled yet: the matchup alone.
        let unscored = try #require(chip([playing]))
        #expect(unscored.phase == .live)
        #expect(unscored.title == "at Seahawks")
    }

    @Test("Once the schedule has run out, the result it ended on")
    func lastResult() throws {
        let last = game(
            opponent: "Chargers", score: "22", opponentScore: "6",
            start: Self.now.addingTimeInterval(-86_400), date: "Oct 03, 2026",
            home: true, win: true, completed: true
        )
        let ended = try #require(chip([last]))
        #expect(ended.phase == .final)
        #expect(ended.eyebrow == "Final")
        #expect(ended.title == "vs Chargers")
        #expect(ended.detail == "W 22–6")
    }

    @Test("No chip with nothing to show: no games, a game called off, or no opponent named")
    func nothingToShow() {
        #expect(chip([]) == nil)
        #expect(chip([game()], nextGame: 3) == nil)
        #expect(chip([game(cancelled: true)]) == nil)
        #expect(chip([game(postponed: true)]) == nil)
        #expect(chip([game(opponent: "")]) == nil)
    }
}

/// How a team page's hero gives way to its bar as the page scrolls
/// (`TeamHeroCollapse`, `TeamPageChrome`).
@Suite("Team page hero collapse")
struct TeamHeroCollapseTests {
    @Test("The hero's own height is its travel: at rest 0, gone 1, a pull 0")
    func progress() {
        #expect(TeamHeroCollapse.progress(offset: 0, heroHeight: 240) == 0)
        #expect(TeamHeroCollapse.progress(offset: 120, heroHeight: 240) == 0.5)
        #expect(TeamHeroCollapse.progress(offset: 240, heroHeight: 240) == 1)
        #expect(TeamHeroCollapse.progress(offset: 900, heroHeight: 240) == 1)
        #expect(TeamHeroCollapse.progress(offset: -80, heroHeight: 240) == 0)
        // Before the hero is measured, any scroll counts as collapsed.
        #expect(TeamHeroCollapse.progress(offset: 0, heroHeight: 0) == 0)
        #expect(TeamHeroCollapse.progress(offset: 30, heroHeight: 0) == 1)
    }

    @Test("The offset the hero is drawn from stops at its own range, in whole points")
    func heldOffset() {
        #expect(TeamHeroCollapse.heldOffset(100.4, heroHeight: 240) == 100)
        #expect(TeamHeroCollapse.heldOffset(2_000, heroHeight: 240) == 240)
        #expect(TeamHeroCollapse.heldOffset(-60, heroHeight: 240) == -60)
        #expect(TeamHeroCollapse.heldOffset(-900, heroHeight: 240) == -TeamHeroCollapse.maximumPull)
        #expect(TeamHeroCollapse.heldOffset(50, heroHeight: 0) == 0)
    }

    @Test("The bar takes over in the last quarter of the collapse, and the team colour behind the hero is gone by its end")
    func barTakesOver() {
        #expect(!TeamHeroCollapse.showsBarTitle(progress: 0, reduceMotion: false))
        #expect(!TeamHeroCollapse.showsBarTitle(progress: 0.75, reduceMotion: false))
        #expect(TeamHeroCollapse.showsBarTitle(progress: 0.8, reduceMotion: false))
        #expect(TeamHeroCollapse.showsBarTitle(progress: 1, reduceMotion: false))

        // Whole while the hero is on show, then out as the title comes in.
        #expect(TeamHeroCollapse.backdropOpacity(progress: 0, reduceMotion: false) == 1)
        #expect(TeamHeroCollapse.backdropOpacity(progress: 0.75, reduceMotion: false) == 1)
        #expect(TeamHeroCollapse.backdropOpacity(progress: 0.875, reduceMotion: false) == 0.5)
        #expect(TeamHeroCollapse.backdropOpacity(progress: 1, reduceMotion: false) == 0)
        for step in 0...20 {
            let progress = CGFloat(step) / 20
            let title = Theme.heroCompactOpacity(progress: progress, reduceMotion: false)
            #expect(TeamHeroCollapse.backdropOpacity(progress: progress, reduceMotion: false) == 1 - title)
        }

        // Under Reduce Motion both switch together, near the end.
        #expect(!TeamHeroCollapse.showsBarTitle(progress: 0.85, reduceMotion: true))
        #expect(TeamHeroCollapse.backdropOpacity(progress: 0.85, reduceMotion: true) == 1)
        #expect(TeamHeroCollapse.showsBarTitle(progress: 0.9, reduceMotion: true))
        #expect(TeamHeroCollapse.backdropOpacity(progress: 0.9, reduceMotion: true) == 0)
    }

    @Test("A pull stretches the light; the watermark drifts at half the page's pace, and not under Reduce Motion")
    func pullAndDrift() {
        #expect(TeamHeroCollapse.pull(offset: -40) == 40)
        #expect(TeamHeroCollapse.pull(offset: 40) == 0)
        #expect(TeamHeroCollapse.watermarkShift(offset: 100, reduceMotion: false) == -50)
        #expect(TeamHeroCollapse.watermarkShift(offset: -40, reduceMotion: false) == 0)
        #expect(TeamHeroCollapse.watermarkShift(offset: 100, reduceMotion: true) == 0)
    }

    @Test("The hero fades as it scrolls under the bar, and the bar takes over in the last quarter")
    @MainActor
    func chromeFollowsTheScroll() {
        let chrome = TeamPageChrome(headerHeight: 240)
        #expect(chrome.heroContentOpacity == 1)
        #expect(!chrome.showsBarTitle)

        chrome.scrolled(to: 120, reduceMotion: false)
        #expect(chrome.heroContentOpacity == 0.5)
        #expect(!chrome.showsBarTitle)

        chrome.scrolled(to: 180, reduceMotion: false)
        #expect(!chrome.showsBarTitle)

        chrome.scrolled(to: 200, reduceMotion: false)
        #expect(chrome.showsBarTitle)

        // Well down the page: the hero is drawn as at its foot, and
        // nothing of it or its colour is left.
        chrome.scrolled(to: 1_500, reduceMotion: false)
        #expect(chrome.heroOffset == 240)
        #expect(chrome.collapseProgress == 1)
        #expect(chrome.heroContentOpacity == 0)
        #expect(TeamHeroCollapse.backdropOpacity(progress: chrome.collapseProgress, reduceMotion: false) == 0)
        #expect(chrome.showsBarTitle)

        // Pulled past the top: the hero is whole again.
        chrome.scrolled(to: -30, reduceMotion: false)
        #expect(chrome.heroOffset == -30)
        #expect(chrome.heroContentOpacity == 1)
        #expect(!chrome.showsBarTitle)
    }

    @Test("Under Reduce Motion the bar takes over near the end of the collapse")
    @MainActor
    func chromeReducedMotion() {
        let chrome = TeamPageChrome(headerHeight: 240)
        chrome.scrolled(to: 200, reduceMotion: true)
        #expect(!chrome.showsBarTitle)
        chrome.scrolled(to: 220, reduceMotion: true)
        #expect(chrome.showsBarTitle)
    }

    @Test("A page reopened where it was left knows its bar from its first frame; a hero measured late catches up")
    @MainActor
    func chromeRestored() {
        let reopened = TeamPageChrome(headerHeight: 240, offset: 800)
        #expect(reopened.showsBarTitle)
        #expect(reopened.heroContentOpacity == 0)

        let atTop = TeamPageChrome(headerHeight: 240, offset: 0)
        #expect(!atTop.showsBarTitle)

        // Scrolled a little before the hero was measured: the bar's until
        // the hero's height says otherwise.
        let unmeasured = TeamPageChrome()
        unmeasured.scrolled(to: 40, reduceMotion: false)
        #expect(unmeasured.showsBarTitle)
        unmeasured.headerHeight = 240
        unmeasured.update(reduceMotion: false)
        #expect(!unmeasured.showsBarTitle)
        #expect(unmeasured.heroOffset == 40)
    }
}

/// Any team's page opens from what's on a page (t_8d15e070): a favorite's
/// tab is selected, any other team's page is pushed over the selected
/// tab's (`HomeRouting.teamOpened`).
@Suite("Opening a team's page")
struct TeamOpenedTests {
    private let teams = [TeamRef.jayhawks.id, TeamRef.chiefs.id, TeamRef.royals.id]

    /// Duke, which nobody here follows.
    private var duke: TeamRef {
        TeamRef.placeholder(id: "basketball/mens-college-basketball:150")!
    }

    /// Michigan State, also not followed.
    private var michiganState: TeamRef {
        TeamRef.placeholder(id: "basketball/mens-college-basketball:127")!
    }

    @Test("A team that isn't followed is pushed over the selected tab's page")
    func nonFavoriteIsPushed() {
        let start = HomeRouting.State(selection: teams[0], pendingLink: nil)
        let next = HomeRouting.teamOpened(start, team: duke, teams: teams)
        // Still on the favorite's tab, with the visit over its page.
        #expect(next.selection == teams[0])
        #expect(next.visits[teams[0]] == [TeamVisit(team: duke)])
        #expect(next.visits[teams[1]] == nil)
    }

    @Test("Visits stack, and the page on top is not pushed again")
    func visitsStack() {
        var state = HomeRouting.State(selection: teams[0], pendingLink: nil)
        state = HomeRouting.teamOpened(state, team: duke, teams: teams)
        // A leader on Duke's own page asks for Duke: nothing to push.
        state = HomeRouting.teamOpened(state, team: duke, teams: teams)
        #expect(state.visits[teams[0]] == [TeamVisit(team: duke)])
        state = HomeRouting.teamOpened(state, team: michiganState, teams: teams)
        #expect(state.visits[teams[0]] == [TeamVisit(team: duke), TeamVisit(team: michiganState)])
    }

    @Test("A favorite is selected and shown at its own page")
    func favoriteIsSelected() {
        var state = HomeRouting.State(selection: teams[0], pendingLink: nil)
        state.visits[teams[1]] = [TeamVisit(team: duke)]
        let next = HomeRouting.teamOpened(state, team: .chiefs, teams: teams)
        #expect(next.selection == TeamRef.chiefs.id)
        // Anything pushed over the Chiefs' page is popped, so a player
        // sheet asked for with it opens on the page on screen.
        #expect(next.visits[TeamRef.chiefs.id] == nil)
    }

    @Test("Opening the favorite on screen pops the visits over it")
    func favoriteOnScreenPopsVisits() {
        var state = HomeRouting.State(selection: teams[0], pendingLink: nil)
        state = HomeRouting.teamOpened(state, team: duke, teams: teams)
        let next = HomeRouting.teamOpened(state, team: .jayhawks, teams: teams)
        #expect(next.selection == teams[0])
        #expect(next.visits.isEmpty)
    }

    @Test("Settings and a pending link are left alone")
    func settingsAndLinkUntouched() {
        let start = HomeRouting.State(selection: teams[0], pendingLink: teams[2], showsSettings: true)
        for team in [duke, TeamRef.chiefs] {
            let next = HomeRouting.teamOpened(start, team: team, teams: teams)
            #expect(next.showsSettings)
            #expect(next.pendingLink == teams[2])
        }
    }

    @Test("With no tab to push over, nothing happens")
    func noTabNoVisit() {
        let start = HomeRouting.State(selection: "", pendingLink: nil)
        #expect(HomeRouting.teamOpened(start, team: duke, teams: []) == start)
    }

    @Test("A tab that's unfollowed takes its visits with it")
    func unfollowedTabDropsVisits() {
        var state = HomeRouting.State(selection: teams[0], pendingLink: nil)
        state.visits[teams[0]] = [TeamVisit(team: duke)]
        state.visits[teams[1]] = [TeamVisit(team: michiganState)]
        let next = HomeRouting.favoritesResolved(state, teams: [teams[0], teams[2]])
        #expect(next.visits[teams[0]] == [TeamVisit(team: duke)])
        #expect(next.visits[teams[1]] == nil)
    }

    @Test("A visit followed from its page joins the tabs; opening it again selects its tab")
    func followedVisitBecomesATab() {
        var state = HomeRouting.State(selection: teams[0], pendingLink: nil)
        state = HomeRouting.teamOpened(state, team: duke, teams: teams)
        let followed = teams + [duke.id]
        state = HomeRouting.favoritesResolved(state, teams: followed)
        // The page stays where the reader followed it from.
        #expect(state.visits[teams[0]] == [TeamVisit(team: duke)])
        let next = HomeRouting.teamOpened(state, team: duke, teams: followed)
        #expect(next.selection == duke.id)
    }
}

/// The follow button on a visited team's page (t_8d15e070) follows the team
/// and, tapped again, undoes it: `FavoritesStore.toggle`.
@Suite("Following from a team's page")
@MainActor
struct FollowFromTeamPageTests {
    private func store() throws -> FavoritesStore {
        let defaults = try #require(UserDefaults(suiteName: "FollowFromTeamPageTests.\(UUID().uuidString)"))
        return FavoritesStore(
            defaults: defaults,
            cloud: nil,
            seedIDs: [TeamRef.jayhawks.id],
            reloadWidgets: {}
        )
    }

    @Test("A tap follows the team, at the end of the tabs; a second tap undoes it")
    func toggleFollowsAndUndoes() throws {
        let store = try store()
        let duke = try #require(TeamRef.placeholder(id: "basketball/mens-college-basketball:150"))
        #expect(!store.isFavorite(duke.id))

        store.toggle(duke)
        #expect(store.isFavorite(duke.id))
        #expect(store.teamIDs == [TeamRef.jayhawks.id, duke.id])

        store.toggle(duke)
        #expect(!store.isFavorite(duke.id))
        #expect(store.teamIDs == [TeamRef.jayhawks.id])
    }
}

/// A player asked for with a team's page (`TeamNavigator`, t_8d15e070):
/// held until that team's page is on screen with the player on its roster,
/// opened once, then forgotten.
@Suite("Opening a player on their team's page")
@MainActor
struct TeamNavigatorTests {
    private let bidunga = "5044426"

    @Test("Opening a team hands Home the request once, with the player pending")
    func requestHandedOnce() {
        let navigator = TeamNavigator()
        navigator.open(.jayhawks, playerID: bidunga)
        #expect(navigator.request == TeamRef.jayhawks)
        #expect(navigator.pendingPlayer == PendingPlayer(teamID: TeamRef.jayhawks.id, playerID: bidunga))

        #expect(navigator.takeRequest() == TeamRef.jayhawks)
        #expect(navigator.request == nil)
        #expect(navigator.takeRequest() == nil)
        // The player waits for the page, not for Home.
        #expect(navigator.pendingPlayer != nil)
    }

    @Test("Opening a team without a player forgets an earlier player")
    func plainOpenClearsPlayer() {
        let navigator = TeamNavigator()
        navigator.open(.jayhawks, playerID: bidunga)
        navigator.open(.chiefs)
        #expect(navigator.pendingPlayer == nil)
        #expect(navigator.request == TeamRef.chiefs)
    }

    @Test("Another team's page leaves the player for the right one")
    func otherTeamsPageWaits() {
        let navigator = TeamNavigator()
        navigator.open(.jayhawks, playerID: bidunga)
        #expect(navigator.takePlayer(for: TeamRef.chiefs.id, rosterIDs: [bidunga], rosterState: .loaded) == nil)
        #expect(navigator.pendingPlayer != nil)
    }

    @Test("The player waits for the roster, then opens once")
    func opensOnceTheRosterLoads() {
        let navigator = TeamNavigator()
        navigator.open(.jayhawks, playerID: bidunga)
        let team = TeamRef.jayhawks.id

        // The page came on screen before its roster.
        #expect(navigator.takePlayer(for: team, rosterIDs: [], rosterState: .loading) == nil)
        #expect(navigator.pendingPlayer != nil)

        #expect(navigator.takePlayer(for: team, rosterIDs: ["1", bidunga], rosterState: .loaded) == bidunga)
        // Consumed: the page coming back, or the roster reloading, doesn't
        // open the sheet again.
        #expect(navigator.pendingPlayer == nil)
        #expect(navigator.takePlayer(for: team, rosterIDs: ["1", bidunga], rosterState: .loaded) == nil)
    }

    @Test("Already on the team's page with its roster, the sheet opens at once")
    func alreadyOnThePage() {
        let navigator = TeamNavigator()
        navigator.open(.jayhawks, playerID: bidunga)
        #expect(navigator.takePlayer(for: TeamRef.jayhawks.id, rosterIDs: [bidunga], rosterState: .loaded) == bidunga)
    }

    @Test("A roster that answers without the player drops the request")
    func missingPlayerIsDropped() {
        for state in [SectionLoadState.loaded, .failed] {
            let navigator = TeamNavigator()
            navigator.open(.jayhawks, playerID: bidunga)
            #expect(navigator.takePlayer(for: TeamRef.jayhawks.id, rosterIDs: ["1"], rosterState: state) == nil)
            #expect(navigator.pendingPlayer == nil)
        }
    }

    @Test("A roster still refreshing that already lists the player opens them")
    func refreshingRosterWithThePlayer() {
        let pending = PendingPlayer(teamID: TeamRef.jayhawks.id, playerID: bidunga)
        #expect(pending.outcome(teamID: TeamRef.jayhawks.id, rosterIDs: [bidunga], rosterState: .loading) == .present(bidunga))
        #expect(pending.outcome(teamID: TeamRef.chiefs.id, rosterIDs: [bidunga], rosterState: .loaded) == .wait)
    }
}

/// The teams a story is tagged with, which its news card offers to open
/// (t_8d15e070).
@Suite("Teams in a story")
struct NewsTeamsTests {
    @Test("A story's team categories become its teams, each once, by short name")
    func storyTeams() throws {
        let articles = parseNews(from: try Fixture.json("chiefs_news"))
        let first = try #require(articles.first)
        #expect(first.teams.first == NewsTeam(espnID: "22", name: "Cardinals"))
        #expect(Set(first.teams.map(\.espnID)).count == first.teams.count)
    }

    @Test("Only team categories count, and a name falls back to the description")
    func onlyTeams() {
        let categories = JSON.array([
            .object(["type": .string("league"), "description": .string("NFL")]),
            .object(["type": .string("team"), "teamId": .number(12), "description": .string("Kansas City Chiefs")]),
            .object(["type": .string("team"), "team": .object(["id": .number(12)]), "description": .string("Chiefs again")]),
            .object(["type": .string("athlete"), "description": .string("Patrick Mahomes")]),
        ])
        #expect(parseNewsTeams(from: categories) == [NewsTeam(espnID: "12", name: "Kansas City Chiefs")])
    }
}

/// A crest as a link to its team's page (`TeamLink`).
@Suite("Crest links")
struct TeamLinkTests {
    private func team(_ league: LeagueID, _ espnID: String) -> TeamRef {
        TeamRef(
            league: league, espnID: espnID,
            displayName: "Team", shortName: "Team", abbreviation: "TM", location: "",
            colorHex: "", alternateColorHex: "",
            logoURL: nil, logoDarkURL: nil, logoAsset: nil
        )
    }

    @Test("A team ESPN has a page for opens it, except from its own page")
    func opens() {
        let chiefs = TeamRef.chiefs
        #expect(TeamLink.opens(chiefs, onPage: nil))
        #expect(TeamLink.opens(chiefs, onPage: TeamRef.jayhawks.id))
        #expect(!TeamLink.opens(chiefs, onPage: chiefs.id))
        // The same ESPN id in another league is another team.
        #expect(TeamLink.opens(team(.womensCollegeBasketball, "2305"), onPage: TeamRef.jayhawks.id))
    }

    @Test("A stand-in named for an opponent the feed gave no id opens nothing")
    func standInsOpenNothing() {
        #expect(!TeamLink.opens(team(.nfl, ""), onPage: nil))
        #expect(!TeamLink.opens(team(.nfl, "TBD"), onPage: nil))
        #expect(!TeamLink.opens(team(.premierLeague, "Winner SF1"), onPage: nil))
        #expect(TeamLink.opens(team(.premierLeague, "359"), onPage: nil))
    }

    @Test("Small crests are tapped through a wider square, large ones as drawn")
    func outset() {
        #expect(TeamLink.outset(forSize: 24) == TeamLink.maximumOutset)
        #expect(TeamLink.outset(forSize: 32) == 6)
        #expect(TeamLink.outset(forSize: 44) == 0)
        #expect(TeamLink.outset(forSize: 96) == 0)
    }

    @Test("A cup tie's opponent opens under the cup, a league game's under the league")
    func opponentLinkLeague() {
        var game = Game(
            team: "Arsenal", opponent: "Real Madrid", score: "", opponentScore: "",
            time: "", date: "", dateAsDate: .now, opponentLogo: "", channel: "",
            location: "", gameHome: true, gameID: "1", pointer: 0,
            gameWin: false, completed: false, competitionName: "",
            cancelled: false, postponed: false, gameClock: "",
            gamePeriod: "", gameHalftime: false
        )
        game.opponentID = "86"
        game.competition = nil
        #expect(HomeFeed.opponentLinkTeam(of: game, league: .premierLeague).id == TeamRef.id(league: .premierLeague, espnID: "86"))
        game.competition = .championsLeague
        #expect(HomeFeed.opponentLinkTeam(of: game, league: .premierLeague).id == TeamRef.id(league: .championsLeague, espnID: "86"))
        // Drawn as before: the league's team.
        #expect(HomeFeed.opponentStandIn(of: game, league: .premierLeague).league == .premierLeague)
    }
}

/// Two followed teams under one name and crest are told apart by a code
/// (`TeamTags`).
@Suite("Team tags")
struct TeamTagsTests {
    private func team(_ league: LeagueID, _ espnID: String, _ displayName: String, short: String, abbreviation: String = "") -> TeamRef {
        TeamRef(
            league: league, espnID: espnID,
            displayName: displayName, shortName: short, abbreviation: abbreviation, location: "",
            colorHex: "", alternateColorHex: "",
            logoURL: nil, logoDarkURL: nil, logoAsset: nil
        )
    }

    @Test("A school's teams in two leagues each carry their league's code; a team alone under its name carries none")
    func tags() {
        let men = team(.mensCollegeBasketball, "2305", "Kansas Jayhawks", short: "Jayhawks", abbreviation: "KU")
        let women = team(.womensCollegeBasketball, "2305", "Kansas Jayhawks", short: "Kansas", abbreviation: "KU")
        let football = team(.collegeFootball, "2305", "Kansas Jayhawks", short: "Jayhawks", abbreviation: "KU")
        let chiefs = TeamRef.chiefs

        #expect(TeamTags.tags(for: [men, chiefs]).isEmpty)
        #expect(TeamTags.tags(for: []).isEmpty)
        #expect(TeamTags.tags(for: [men, women, chiefs]) == [men.id: "MBB", women.id: "WBB"])
        #expect(TeamTags.tags(for: [football, chiefs, men]) == [men.id: "MBB", football.id: "FB"])
        #expect(TeamTags.tags(for: [men, women, football]).count == 3)
        // The name is compared whole, and without regard to case.
        let lower = team(.womensCollegeBasketball, "2305", "kansas jayhawks", short: "Kansas")
        #expect(TeamTags.tags(for: [men, lower])[lower.id] == "WBB")
        let state = team(.womensCollegeBasketball, "2306", "Kansas State Wildcats", short: "Wildcats")
        #expect(TeamTags.tags(for: [men, state]).isEmpty)
    }

    @Test("A league without a college code goes by its badge")
    func codes() {
        #expect(TeamTags.code(for: .mensCollegeBasketball) == "MBB")
        #expect(TeamTags.code(for: .womensCollegeBasketball) == "WBB")
        #expect(TeamTags.code(for: .collegeFootball) == "FB")
        #expect(TeamTags.code(for: .premierLeague) == LeagueID.premierLeague.badge)
        #expect(TeamTags.code(for: .championsLeague) == "UCL")
        #expect(TeamTags.spoken(for: .womensCollegeBasketball) == "women's basketball")
        #expect(TeamTags.spoken(for: .nfl) == "NFL")
    }

    @Test("The code follows the name; a tab takes the abbreviation and the code")
    func names() {
        #expect(TeamTags.name("Jayhawks", tag: "WBB") == "Jayhawks WBB")
        #expect(TeamTags.name("Jayhawks", tag: nil) == "Jayhawks")
        #expect(TeamTags.name("Jayhawks", tag: "") == "Jayhawks")

        let men = team(.mensCollegeBasketball, "2305", "Kansas Jayhawks", short: "Jayhawks", abbreviation: "KU")
        #expect(TeamTags.tabLabel(for: men, tag: nil) == "Jayhawks")
        #expect(TeamTags.tabLabel(for: men, tag: "") == "Jayhawks")
        // The same shape for each of the school's teams, whatever short
        // name its feed gives it.
        #expect(TeamTags.tabLabel(for: men, tag: "MBB") == "KU MBB")
        let women = team(.womensCollegeBasketball, "2305", "Kansas Jayhawks", short: "Kansas", abbreviation: "KU")
        #expect(TeamTags.tabLabel(for: women, tag: "WBB") == "KU WBB")
        // No abbreviation to go by: the short name and the code.
        let unnamed = team(.collegeFootball, "1", "Long Name Mountaineers", short: "Mountaineers")
        #expect(TeamTags.tabLabel(for: unnamed, tag: "FB") == "Mountaineers FB")
        // An untagged team's long name is left alone.
        #expect(TeamTags.tabLabel(for: unnamed, tag: nil) == "Mountaineers")
    }
}

