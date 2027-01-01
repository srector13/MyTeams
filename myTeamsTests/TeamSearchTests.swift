//
//  TeamSearchTests.swift
//  myTeamsTests
//
//  Created by Stephen Rector on 9/27/26.
//  Copyright © 2026 Stephen Rector. All rights reserved.
//

import Foundation
import Testing

@testable import myTeams

private func team(
    _ league: LeagueID,
    _ espnID: String,
    displayName: String,
    shortName: String,
    abbreviation: String,
    location: String
) -> TeamRef {
    TeamRef(
        league: league,
        espnID: espnID,
        displayName: displayName,
        shortName: shortName,
        abbreviation: abbreviation,
        location: location,
        colorHex: "",
        alternateColorHex: "",
        logoURL: nil,
        logoDarkURL: nil,
        logoAsset: nil
    )
}

private let chiefs = team(.nfl, "12", displayName: "Kansas City Chiefs", shortName: "Chiefs", abbreviation: "KC", location: "Kansas City")
private let sporting = team(.mls, "186", displayName: "Sporting Kansas City", shortName: "Sporting KC", abbreviation: "SKC", location: "Sporting Kansas City")
private let realSaltLake = team(.mls, "4771", displayName: "Real Salt Lake", shortName: "Salt Lake", abbreviation: "RSL", location: "Real Salt Lake")
private let malmo = team(LeagueID(sport: "soccer", league: "swe.1"), "2720", displayName: "Malmö FF", shortName: "Malmö", abbreviation: "MFF", location: "Malmö")
private let dodgers = team(.mlb, "19", displayName: "Los Angeles Dodgers", shortName: "Dodgers", abbreviation: "LAD", location: "Los Angeles")

@Suite("Team search")
struct TeamSearchTests {
    @Test("\"kansas\" finds both Kansas City teams, and not the Dodgers")
    func kansas() {
        #expect(TeamSearch.matches(chiefs, query: "kansas"))
        #expect(TeamSearch.matches(sporting, query: "kansas"))
        #expect(TeamSearch.matches(sporting, query: "skc"))
        #expect(!TeamSearch.matches(dodgers, query: "kansas"))
    }

    @Test("Matching folds case and diacritics")
    func folding() {
        #expect(TeamSearch.matches(realSaltLake, query: "real salt lake"))
        #expect(TeamSearch.matches(realSaltLake, query: "  REAL SALT  ") == true)
        #expect(TeamSearch.matches(malmo, query: "malmo"))
        #expect(TeamSearch.matches(malmo, query: "MALMÖ"))
    }

    @Test("The nickname after the location is searchable")
    func nickname() {
        #expect(TeamSearch.searchableFields(of: dodgers).contains("Dodgers"))
        #expect(TeamSearch.matches(chiefs, query: "chie"))
    }

    @Test("An empty query matches everything")
    func emptyQuery() {
        #expect(TeamSearch.matches(dodgers, query: ""))
        #expect(TeamSearch.matches(dodgers, query: "   "))
    }

    @Test("League badges tell the Kansas City teams apart")
    func badges() {
        #expect(chiefs.league.badge == "NFL")
        #expect(sporting.league.badge == "MLS")
        #expect(LeagueID(sport: "football", league: "college-football").badge == "NCAAF")
        #expect(malmo.league.badge == "SWE.1")  // not listed: the league component
    }

    // MARK: Ids

    @Test("Team ids split back into league and ESPN id, as the widget and catalog read them")
    func idRoundTrip() throws {
        for original in [chiefs, sporting, malmo, team(LeagueID(sport: "football", league: "college-football"), "2583", displayName: "", shortName: "", abbreviation: "", location: "")] {
            let parsed = try #require(TeamRef.parse(id: original.id))
            #expect(parsed.league == original.league)
            #expect(parsed.espnID == original.espnID)
            #expect(TeamRef.id(league: parsed.league, espnID: parsed.espnID) == original.id)
        }
        #expect(TeamRef.parse(id: "football/college-football:2583")?.espnID == "2583")
        #expect(TeamRef.parse(id: "jayhawk") == nil)
        #expect(TeamRef.parse(id: "football/nfl:") == nil)
        #expect(TeamRef.parse(id: "nfl:12") == nil)  // a league path has two components
    }

    // MARK: ESPN search

    @Test("ESPN search hits become teams; other result types and malformed hits are dropped")
    func remoteParse() {
        let document = JSON(data: Data(#"""
        {"results": [
          {"type": "player", "contents": [{"displayName": "Patrick Mahomes", "sport": "football", "defaultLeagueSlug": "nfl", "uid": "s:20~l:28~a:3139477"}]},
          {"type": "team", "contents": [
            {"displayName": "Kansas City Current", "sport": "soccer", "defaultLeagueSlug": "usa.nwsl",
             "uid": "s:600~l:2323~t:20907", "image": {"default": "https://a.espncdn.com/i/teamlogos/soccer/500/20907.png"}},
            {"displayName": "Kansas City Current", "sport": "soccer", "defaultLeagueSlug": "usa.nwsl", "uid": "s:600~l:2323~t:20907"},
            {"displayName": "No League", "sport": "soccer", "uid": "s:600~t:1"},
            {"displayName": "Bad Id", "sport": "soccer", "defaultLeagueSlug": "usa.1", "id": "abc"}
          ]}
        ]}
        """#.utf8))
        let teams = TeamSearch.parseSearchResults(document)
        #expect(teams.map(\.id) == ["soccer/usa.nwsl:20907"])
        #expect(teams.first?.displayName == "Kansas City Current")
        #expect(teams.first?.logoURL?.absoluteString == "https://a.espncdn.com/i/teamlogos/soccer/500/20907.png")
    }

    @Test("An ESPN search document of another shape yields no teams")
    func remoteParseGuard() {
        #expect(TeamSearch.parseSearchResults(JSON(data: Data(#"{"items": [{"name": "Chiefs"}]}"#.utf8))).isEmpty)
        #expect(TeamSearch.parseSearchResults(JSON(data: Data(#"{"results": "none"}"#.utf8))).isEmpty)
        #expect(TeamSearch.parseSearchResults(JSON(data: Data("<html>".utf8))).isEmpty)
    }
}

// MARK: - Club search

private let royals = team(.mlb, "7", displayName: "Kansas City Royals", shortName: "Royals", abbreviation: "KC", location: "Kansas City")

/// A `UserDefaults` suite of its own, so tests never touch the App Group.
private func scratchDefaults() throws -> UserDefaults {
    try #require(UserDefaults(suiteName: "ClubSearchTests.\(UUID().uuidString)"))
}

/// Search grouping a club listed in its league and a cup into one result,
/// over the captured `bundes_teams` and `uclleague_teams` documents (both
/// list Bayern Munich, 132, and Borussia Dortmund, 124). See FIXTURES.md.
@Suite("Club search")
struct ClubSearchTests {
    private func teams(_ fixture: String, league: LeagueID) throws -> [TeamRef] {
        RemoteTeamCatalog.parseTeams(try Fixture.json(fixture), league: league)
    }

    /// The Bundesliga and UCL catalogs, as the picker holds them.
    private func europeanCatalogs() throws -> [LeagueID: [TeamRef]] {
        [
            .bundesliga: try teams("bundes_teams", league: .bundesliga),
            .championsLeague: try teams("uclleague_teams", league: .championsLeague),
        ]
    }

    /// A store holding only `ids`, writing nowhere shared.
    @MainActor
    private func makeStore(following ids: [TeamRef.ID]) throws -> FavoritesStore {
        FavoritesStore(defaults: try scratchDefaults(), cloud: nil, seedIDs: ids, reloadWidgets: {})
    }

    @Test("1. \"bayern\" is one row, the Bundesliga's, with the UCL as its other league")
    func bayern() throws {
        let clubs = TeamSearch.localClubs(in: try europeanCatalogs(), query: "bayern", current: nil)
        #expect(clubs.map { $0.id } == ["soccer/ger.1:132"])
        #expect(clubs.first?.members.map { $0.id } == ["soccer/ger.1:132", "soccer/uefa.champions:132"])
        #expect(clubs.first?.otherLeagues == [LeagueID.championsLeague])
        #expect(clubs.first?.canonical.league.badge == "Bundesliga")
    }

    @Test("2. A UCL club with no listed league is one row, the UCL's, with no other league")
    func aek() throws {
        let clubs = TeamSearch.localClubs(in: try europeanCatalogs(), query: "aek", current: nil)
        #expect(clubs.map { $0.id } == ["soccer/uefa.champions:887"])
        #expect(clubs.first?.otherLeagues.isEmpty == true)
    }

    @Test("3. \"kansas city\" is still four teams in four leagues")
    func kansasCity() throws {
        let catalogs: [LeagueID: [TeamRef]] = [
            .nfl: try teams("nfl_teams", league: .nfl),
            .nwsl: try teams("nwsl_teams", league: .nwsl),
            .mlb: [royals],
            .mls: [sporting],
        ]
        let clubs = TeamSearch.localClubs(in: catalogs, query: "kansas city", current: nil)
        #expect(Set(clubs.map { $0.id }) == ["football/nfl:12", "soccer/usa.nwsl:20907", "baseball/mlb:7", "soccer/usa.1:186"])
        #expect(clubs.count == 4)
        #expect(clubs.allSatisfy { $0.members.count == 1 && $0.otherLeagues.isEmpty })
    }

    @Test("4. A league with no club elsewhere searches exactly as before", arguments: ["a", "kansas", "new york", "chiefs", "zzz"])
    func nflUnchanged(_ query: String) throws {
        let nfl = try teams("nfl_teams", league: .nfl)
        let before = TeamSearch.ranked(nfl.filter { TeamSearch.matches($0, query: query) }, query: query)
        let clubs = TeamSearch.localClubs(in: [.nfl: nfl], query: query, current: nil)
        #expect(clubs.map { $0.canonical } == before)
        #expect(TeamSearch.canonicalClubs(from: nfl) == nfl)
        #expect(clubs.allSatisfy { $0.otherLeagues.isEmpty })
    }

    @MainActor
    @Test("5. A club followed under its cup shows as followed on its league's row")
    func siblingCheckmark() throws {
        // An existing UCL favorite, not migrated.
        let store = try makeStore(following: ["soccer/uefa.champions:132", "football/nfl:12"])
        let bayern = try #require(TeamSearch.localClubs(in: try europeanCatalogs(), query: "bayern", current: nil).first)
        #expect(!store.isFavorite(bayern.id))
        #expect(store.followedClubIDs(of: bayern.canonical) == ["soccer/uefa.champions:132"])
        #expect(store.teamIDs == ["soccer/uefa.champions:132", "football/nfl:12"])

        let dortmund = try #require(TeamSearch.localClubs(in: try europeanCatalogs(), query: "dortmund", current: nil).first)
        #expect(store.followedClubIDs(of: dortmund.canonical).isEmpty)
    }

    @MainActor
    @Test("6. Toggling a club follows its canonical row, and unfollows it under every league")
    func siblingToggle() throws {
        let catalogs = try europeanCatalogs()
        let bayern = try #require(TeamSearch.localClubs(in: catalogs, query: "bayern", current: nil).first).canonical
        let store = try makeStore(following: ["football/nfl:12"])

        store.toggleClub(bayern)
        #expect(store.teamIDs == ["football/nfl:12", "soccer/ger.1:132"])
        store.toggleClub(bayern)
        #expect(store.teamIDs == ["football/nfl:12"])

        // Followed under both before the change: one tap clears both.
        let both = try makeStore(following: ["soccer/uefa.champions:132", "football/nfl:12", "soccer/ger.1:132"])
        both.toggleClub(bayern)
        #expect(both.teamIDs == ["football/nfl:12"])
    }

    @Test("7. The widget's search offers one entity per club")
    func widgetEntities() throws {
        // The widget searches the favorites' leagues first: the UCL here.
        let catalogs = try europeanCatalogs()
        let matches = (catalogs[.championsLeague] ?? []) + (catalogs[.bundesliga] ?? [])
        let clubs = TeamSearch.canonicalClubs(from: matches.filter { TeamSearch.matches($0, query: "bayern") })
        #expect(clubs.map { $0.id } == ["soccer/ger.1:132"])
    }

    @Test("8. A league's own page keeps every team: the UCL catalog is not grouped")
    func leaguePagesUnchanged() throws {
        let catalogs = try europeanCatalogs()
        let ucl = try #require(catalogs[.championsLeague])
        #expect(ucl.count == 15)
        #expect(ucl.contains { $0.id == "soccer/uefa.champions:132" })
        #expect(ucl.allSatisfy { $0.league == .championsLeague })
        #expect(catalogs[.bundesliga]?.count == 15)
    }

    @Test("9. The same ESPN id in two sports, or the same name under two ids, is two clubs")
    func neverMergedAcrossSports() {
        let soccer12 = team(.mls, "12", displayName: "Kansas City Chiefs", shortName: "Chiefs", abbreviation: "KC", location: "Kansas City")
        let hockey12 = team(.nhl, "12", displayName: "Twelve", shortName: "Twelve", abbreviation: "TW", location: "")
        let clubs = TeamSearch.clubGroups(from: [chiefs, soccer12, hockey12, sporting])
        #expect(clubs.map { $0.id } == [chiefs.id, soccer12.id, hockey12.id, sporting.id])
        #expect(TeamSearch.clubCount([chiefs, soccer12, hockey12]) == 3)
    }

    @Test("10. Clubs keep the order they first appear in: the league on screen first")
    func firstOccurrenceOrder() throws {
        let catalogs = try europeanCatalogs()
        let onUCL = TeamSearch.localClubs(in: catalogs, query: "borussia", current: .championsLeague)
        // Dortmund comes first from the UCL page, but is still the Bundesliga's.
        #expect(onUCL.map { $0.id } == ["soccer/ger.1:124", "soccer/ger.1:268"])
        #expect(onUCL.first?.otherLeagues == [LeagueID.championsLeague])
        let onBundesliga = TeamSearch.localClubs(in: catalogs, query: "borussia", current: .bundesliga)
        #expect(Set(onBundesliga.map { $0.id }) == Set(onUCL.map { $0.id }))
    }

    @Test("11. A club followed under two leagues counts once")
    func followCount() throws {
        let catalogs = try europeanCatalogs()
        let bayern = try #require(catalogs[.bundesliga]?.first { $0.espnID == "132" })
        let bayernUCL = try #require(catalogs[.championsLeague]?.first { $0.espnID == "132" })
        let aek = try #require(catalogs[.championsLeague]?.first { $0.espnID == "887" })
        #expect(TeamSearch.clubCount([bayern, bayernUCL, aek]) == 2)
        #expect(TeamSearch.clubCount([chiefs, sporting]) == 2)
        #expect(TeamSearch.clubCount([]) == 0)
    }

    @Test("12. The league is canonical whatever the order; cups are listed last; two leagues are two clubs")
    func canonicalChoice() {
        let ucl = team(.championsLeague, "500", displayName: "Club", shortName: "Club", abbreviation: "CLB", location: "")
        let europa = team(.soccer("uefa.europa"), "500", displayName: "Club", shortName: "Club", abbreviation: "CLB", location: "")
        let ligue1 = team(.ligue1, "500", displayName: "Club", shortName: "Club", abbreviation: "CLB", location: "")
        let laLiga = team(.laLiga, "500", displayName: "Club", shortName: "Club", abbreviation: "CLB", location: "")
        #expect(LeagueID.championsLeague.isCup)
        #expect(LeagueID.soccer("uefa.europa").isCup)
        #expect(!LeagueID.bundesliga.isCup && !LeagueID.nfl.isCup)

        #expect(TeamSearch.canonicalClubs(from: [ucl, ligue1]).map { $0.id } == [ligue1.id])
        #expect(TeamSearch.canonicalClubs(from: [ligue1, ucl]).map { $0.id } == [ligue1.id])
        // Two leagues under one id are two clubs, in the order found; the
        // cup goes with the first of them whose teams play in it.
        let pair = TeamSearch.clubGroups(from: [ucl, ligue1, laLiga])
        #expect(pair.map { $0.id } == [ligue1.id, laLiga.id])
        #expect(pair.first?.otherLeagues == [LeagueID.championsLeague])
        #expect(pair.last?.otherLeagues.isEmpty == true)
        #expect(TeamSearch.clubGroups(from: [ucl, laLiga, ligue1]).map { $0.id } == [laLiga.id, ligue1.id])
        // Leagues the picker does not list are left out.
        #expect(TeamSearch.clubGroups(from: [europa, laLiga]).first?.otherLeagues.isEmpty == true)
        // Only cups: the same rule picks one of them; the UCL is still listed.
        let cups = TeamSearch.clubGroups(from: [ucl, europa])
        #expect(cups.map { $0.id } == [europa.id])
        #expect(cups.first?.otherLeagues == [LeagueID.championsLeague])
    }

    @Test("14. Names the query starts come before names it is only found inside")
    func kansasBeforeArkansas() {
        let league = LeagueID.collegeFootball
        let arkansas = team(league, "8", displayName: "Arkansas Razorbacks", shortName: "Razorbacks", abbreviation: "ARK", location: "Arkansas")
        let arkansasState = team(league, "2032", displayName: "Arkansas State Red Wolves", shortName: "Red Wolves", abbreviation: "ARST", location: "Arkansas State")
        let kansas = team(league, "2305", displayName: "Kansas Jayhawks", shortName: "Jayhawks", abbreviation: "KU", location: "Kansas")
        let kansasState = team(league, "2306", displayName: "Kansas State Wildcats", shortName: "Wildcats", abbreviation: "KSU", location: "Kansas State")
        let all = [arkansas, arkansasState, kansas, kansasState]

        let clubs = TeamSearch.localClubs(in: [league: all], query: "Kansas", current: nil)
        #expect(clubs.map { $0.id } == [kansas.id, kansasState.id, arkansas.id, arkansasState.id])
        // A word inside the name counts as a start: "state", "jayhawks".
        #expect(TeamSearch.startsName(kansasState, query: "state"))
        #expect(TeamSearch.startsName(kansas, query: " jay"))
        #expect(!TeamSearch.startsName(arkansas, query: "kansas"))
        // Nothing is dropped, and an empty query keeps the order given.
        #expect(TeamSearch.ranked(all, query: "kansas").count == all.count)
        #expect(TeamSearch.ranked(all, query: "") == all)
    }

    @MainActor
    @Test("13. A college's men's and women's teams share an ESPN id, and are two rows followed apart")
    func mensAndWomensAreTwoTeams() throws {
        let mensLeague = LeagueID(sport: "basketball", league: "mens-college-basketball")
        let men = team(mensLeague, "2305", displayName: "Kansas Jayhawks", shortName: "Jayhawks", abbreviation: "KU", location: "Kansas")
        let women = team(.womensCollegeBasketball, "2305", displayName: "Kansas Jayhawks", shortName: "Jayhawks", abbreviation: "KU", location: "Kansas")
        let football = team(.collegeFootball, "2305", displayName: "Kansas Jayhawks", shortName: "Jayhawks", abbreviation: "KU", location: "Kansas")

        let clubs = TeamSearch.localClubs(
            in: [mensLeague: [men], .womensCollegeBasketball: [women], .collegeFootball: [football]],
            query: "kansas",
            current: nil
        )
        #expect(clubs.map { $0.id } == [men.id, women.id, football.id])
        #expect(clubs.allSatisfy { $0.otherLeagues.isEmpty && $0.members.count == 1 })
        #expect(TeamSearch.clubCount([men, women]) == 2)
        #expect(!TeamSearch.isSameClub(mensLeague, .womensCollegeBasketball))
        #expect(!TeamSearch.isSameClub(.nba, .wnba))
        #expect(TeamSearch.isSameClub(.bundesliga, .championsLeague))

        // Following the men's team says nothing about the women's.
        let store = try makeStore(following: [men.id])
        #expect(store.followedClubIDs(of: women).isEmpty)
        store.toggleClub(women)
        #expect(store.teamIDs == [men.id, women.id])
        store.toggleClub(men)
        #expect(store.teamIDs == [women.id])
    }
}

// MARK: - Recent searches

@Suite("Recent searches")
struct RecentSearchesTests {
    @Test("A team followed from a search goes to the front, once, with its trimmed query")
    func recordsNewestFirst() {
        var recents = RecentSearches.recording("kansas", team: chiefs, in: [])
        recents = RecentSearches.recording("  salt  ", team: realSaltLake, in: recents)
        #expect(recents.map(\.id) == [realSaltLake.id, chiefs.id])
        #expect(recents.first?.query == "salt")

        // Found again by another query: moved up, the query updated.
        recents = RecentSearches.recording("chiefs", team: chiefs, in: recents)
        #expect(recents.map(\.id) == [chiefs.id, realSaltLake.id])
        #expect(recents.first?.query == "chiefs")
    }

    @Test("A blank query records nothing")
    func blankQuery() {
        let recents = RecentSearches.recording("kansas", team: chiefs, in: [])
        #expect(RecentSearches.recording("   ", team: dodgers, in: recents) == recents)
        #expect(RecentSearches.recording("", team: dodgers, in: []).isEmpty)
    }

    @Test("Only the last eight are kept")
    func keepsEight() {
        var recents: [RecentSearch] = []
        for espnID in 1...10 {
            let followed = team(.nfl, "\(espnID)", displayName: "Team \(espnID)", shortName: "", abbreviation: "", location: "")
            recents = RecentSearches.recording("team \(espnID)", team: followed, in: recents)
        }
        #expect(RecentSearches.limit == 8)
        #expect(recents.count == 8)
        #expect(recents.map(\.team.espnID) == (3...10).reversed().map { String($0) })
    }

    @Test("Recent searches persist in UserDefaults, and clear")
    func persists() throws {
        let defaults = try #require(UserDefaults(suiteName: "RecentSearchesTests.\(UUID().uuidString)"))
        #expect(RecentSearches.load(from: defaults).isEmpty)

        RecentSearches.record("kansas", team: chiefs, defaults: defaults)
        let returned = RecentSearches.record("malmo", team: malmo, defaults: defaults)
        let loaded = RecentSearches.load(from: defaults)
        #expect(loaded == returned)
        #expect(loaded.map(\.id) == [malmo.id, chiefs.id])
        // The whole team is kept, so the row draws before any catalog loads.
        #expect(loaded.first?.team == malmo)
        #expect(loaded.last?.query == "kansas")

        RecentSearches.clear(defaults: defaults)
        #expect(RecentSearches.load(from: defaults).isEmpty)

        // Unreadable data reads as none.
        defaults.set(Data("not json".utf8), forKey: RecentSearches.key)
        #expect(RecentSearches.load(from: defaults).isEmpty)
    }
}

// MARK: - Search tab

/// The search tab's recently viewed teams (`RecentTeams`): ids in one
/// `@AppStorage` string, newest first, each once, at most eight.
@Suite("Recently viewed teams")
struct RecentTeamsTests {
    @Test("An opened team goes to the front, once")
    func recordsNewestFirst() {
        var stored = RecentTeams.recording(chiefs.id, in: "")
        #expect(stored == chiefs.id)
        stored = RecentTeams.recording(sporting.id, in: stored)
        #expect(RecentTeams.ids(from: stored) == [sporting.id, chiefs.id])
        // Opened again: moved up, not listed twice.
        stored = RecentTeams.recording(chiefs.id, in: stored)
        #expect(RecentTeams.ids(from: stored) == [chiefs.id, sporting.id])
    }

    @Test("Only the last eight are kept")
    func keepsEight() {
        var stored = ""
        for espnID in 1...10 {
            stored = RecentTeams.recording("football/nfl:\(espnID)", in: stored)
        }
        #expect(RecentTeams.limit == 8)
        #expect(RecentTeams.ids(from: stored) == (3...10).reversed().map { "football/nfl:\($0)" })
    }

    @Test("Nothing that isn't a team id is recorded or read back")
    func dropsMalformed() {
        #expect(RecentTeams.recording("not a team", in: "") == "")
        #expect(RecentTeams.recording(HomeTabs.searchID, in: chiefs.id) == chiefs.id)
        #expect(RecentTeams.ids(from: "").isEmpty)
        // Stored by hand, or by an older build: the junk and repeats go.
        let stored = "\(chiefs.id),,garbage,\(chiefs.id),\(dodgers.id)"
        #expect(RecentTeams.ids(from: stored) == [chiefs.id, dodgers.id])
    }

    @Test("Clearing is the empty string: nothing recently viewed")
    func clears() {
        let stored = RecentTeams.recording(malmo.id, in: RecentTeams.recording(chiefs.id, in: ""))
        #expect(RecentTeams.ids(from: stored).count == 2)
        #expect(RecentTeams.ids(from: "").isEmpty)
    }

    @Test("Persists as the plain string @AppStorage keeps")
    func persists() throws {
        let defaults = try #require(UserDefaults(suiteName: "RecentTeamsTests.\(UUID().uuidString)"))
        let stored = RecentTeams.recording(dodgers.id, in: RecentTeams.recording(chiefs.id, in: ""))
        defaults.set(stored, forKey: RecentTeams.key)
        #expect(RecentTeams.ids(from: defaults.string(forKey: RecentTeams.key) ?? "") == [dodgers.id, chiefs.id])
    }
}

/// The picker's stack (`TeamBrowserView.Route`): a search belongs to the
/// page it was typed on, but a team's page opened from the search tab's
/// results keeps it, so back returns to them.
@Suite("Search tab stack")
struct SearchTabStackTests {
    private typealias Route = TeamBrowserView.Route

    @Test("Pushing or popping a sport or league leaves the search's page")
    func browsingLeaves() {
        #expect(Route.leavesSearchPage(from: [], to: [.sport(.football)]))
        #expect(Route.leavesSearchPage(from: [.sport(.football)], to: [.sport(.football), .league(.nfl)]))
        #expect(Route.leavesSearchPage(from: [.sport(.football), .league(.nfl)], to: [.sport(.football)]))
    }

    @Test("A team's page pushed over the results, or popped, keeps the search")
    func teamPagesKeep() {
        #expect(!Route.leavesSearchPage(from: [], to: [.team(chiefs)]))
        #expect(!Route.leavesSearchPage(from: [.team(chiefs)], to: [.team(chiefs), .team(sporting)]))
        #expect(!Route.leavesSearchPage(from: [.team(chiefs), .team(sporting)], to: []))
        #expect(!Route.leavesSearchPage(from: [.league(.nfl)], to: [.league(.nfl), .team(chiefs)]))
        #expect(Route.leavesSearchPage(from: [.league(.nfl), .team(chiefs)], to: []))
    }

    @Test("Only a team's route names a pushed team")
    func pushedTeam() {
        #expect(Route.team(chiefs).pushedTeam == chiefs)
        #expect(Route.sport(.football).pushedTeam == nil)
        #expect(Route.league(.nfl).pushedTeam == nil)
    }
}

/// How the picker writes a sport's leagues (`BrowsableSport.leagueList`,
/// S4): one line that may wrap only after a separator, so no line starts
/// with "·" and no league's name is split.
@Suite("Team browser league lists")
struct LeagueListTests {
    private let nbsp = "\u{00A0}"

    @Test("Leagues join with a dot held to the name before it")
    func joins() {
        #expect(BrowsableSport.leagueList(["NFL"]) == "NFL")
        #expect(BrowsableSport.leagueList([]) == "")
        #expect(BrowsableSport.leagueList(["NBA", "WNBA"]) == "NBA\(nbsp)· WNBA")
    }

    @Test("The only break opportunities are after a dot, and names keep their words together")
    func breaksOnlyAfterDots() {
        let labels = ["MLS", "EPL", "La Liga", "Bundesliga", "Serie A", "Ligue 1", "UCL", "NWSL", "WSL", "Première Ligue"]
        let line = BrowsableSport.leagueList(labels)
        // Split where a line may break: at the ordinary spaces.
        let pieces = line.split(separator: " ", omittingEmptySubsequences: false).map(String.init)
        #expect(pieces.count == labels.count)
        for piece in pieces {
            #expect(!piece.hasPrefix("·"), "A line could start with a dot: \(piece)")
        }
        #expect(pieces.first == "MLS\(nbsp)·")
        #expect(pieces.last == "Première\(nbsp)Ligue")
        #expect(pieces.contains("La\(nbsp)Liga\(nbsp)·"))
        // Read back, the names are all there in order.
        let names = pieces.map { $0.replacingOccurrences(of: "\(nbsp)·", with: "").replacingOccurrences(of: nbsp, with: " ") }
        #expect(names == labels)
    }

    @Test("Every sport the picker lists writes its leagues this way")
    func everySport() {
        for sport in BrowsableSport.all {
            #expect(sport.leagueLine == BrowsableSport.leagueList(sport.leagues.map(\.label)))
            #expect(!sport.leagueLine.contains(" ·"))
        }
    }
}

/// The reader's teams on a sport's or league's row (`FollowedTeams`): one
/// crest per club, and what VoiceOver reads in the crests' place.
@Suite("Team browser followed teams")
struct FollowedTeamsTests {
    @Test("VoiceOver names the teams, and counts those past the crests shown")
    func accessibilityLabel() {
        #expect(FollowedTeams.accessibilityLabel([]) == nil)
        #expect(FollowedTeams.accessibilityLabel(["Chiefs"]) == "Following Chiefs")
        #expect(FollowedTeams.accessibilityLabel(["Chiefs", "Royals"]) == "Following Chiefs and Royals")
        #expect(FollowedTeams.accessibilityLabel(["Chiefs", "Royals", "Jayhawks"]) == "Following Chiefs, Royals and Jayhawks")
        #expect(FollowedTeams.shown == 3)
        #expect(
            FollowedTeams.accessibilityLabel(["Chiefs", "Royals", "Jayhawks", "Sporting KC", "Dodgers"])
                == "Following Chiefs, Royals, Jayhawks and 2 more"
        )
    }

    @Test("A club followed under its league and a cup is one crest, in the order followed")
    func clubs() {
        let bayern = team(.bundesliga, "132", displayName: "Bayern Munich", shortName: "Bayern", abbreviation: "BAY", location: "Bayern Munich")
        let bayernUCL = team(.championsLeague, "132", displayName: "Bayern Munich", shortName: "Bayern", abbreviation: "BAY", location: "Bayern Munich")
        #expect(FollowedTeams.clubs([sporting, bayernUCL, bayern]).map(\.id) == [sporting.id, bayern.id])
        #expect(FollowedTeams.clubs([chiefs]) == [chiefs])
        #expect(FollowedTeams.clubs([]).isEmpty)
    }
}
