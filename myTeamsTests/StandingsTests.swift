//
//  StandingsTests.swift
//  myTeamsTests
//
//  Created by Stephen Rector on 9/28/26.
//  Copyright © 2026 Stephen Rector. All rights reserved.
//

import Foundation
import Testing

@testable import myTeams

/// Every captured standings document, its league, and the rows it holds
/// across all its tables (see FIXTURES.md, "New leagues (P3-a)").
private let capturedStandings: [(fixture: String, league: LeagueID, rows: Int, groups: Int)] = [
    ("nba_standings", .nba, 30, 2),
    ("wnba_standings", .wnba, 15, 2),
    ("nhl_standings", .nhl, 32, 2),
    // Trimmed to Big 12 and Sun Belt; Sun Belt is two division tables.
    ("ncaaf_standings", .collegeFootball, 30, 3),
    ("ncaaw_standings", .womensCollegeBasketball, 25, 2),
    ("epl_standings", .premierLeague, 20, 1),
    ("laliga_standings", .laLiga, 20, 1),
    ("ligamx_standings", .ligaMX, 18, 1),
    ("nwsl_standings", .nwsl, 16, 1),
]

private func standings(_ fixture: String, _ league: LeagueID) throws -> Standings {
    parseStandings(from: try Fixture.json(fixture), league: league)
}

/// A hand-written document, for shapes no fixture holds.
private func document(_ text: String) -> JSON {
    JSON(data: Data(text.utf8))
}

@Suite("Standings parsing")
struct StandingsParsingTests {
    @Test("Every captured tree parses into its tables, every row named and ranked by the league's shape")
    func everyFixture() throws {
        for captured in capturedStandings {
            let parsed = try standings(captured.fixture, captured.league)
            #expect(parsed.groups.count == captured.groups, "\(captured.fixture)")
            #expect(parsed.groups.reduce(0) { $0 + $1.entries.count } == captured.rows, "\(captured.fixture)")
            #expect(parsed.groups.allSatisfy { !$0.entries.isEmpty }, "\(captured.fixture)")
            for entry in parsed.groups.flatMap(\.entries) {
                #expect(!entry.teamID.isEmpty && !entry.name.isEmpty, "\(captured.fixture)")
                #expect(entry.record.format == captured.league.descriptor.kind.standingsRecordFormat)
            }
            let kind: StandingsKind = captured.league.descriptor.kind == .soccer ? .pointsTable : .records
            #expect(parsed.kind == kind, "\(captured.fixture)")
        }
    }

    // MARK: Soccer

    @Test("EPL: a points table, W-D-L and points, with goal difference and the qualification note")
    func eplTable() throws {
        let table = try standings("epl_standings", .premierLeague)
        #expect(table.kind == .pointsTable)
        // children[0].standings.seasonDisplayName
        #expect(table.seasonDisplayName == "2026-27 English Premier League")
        #expect(table.seasonLabel == "2026-27")

        let group = try #require(table.groups.first)
        #expect(group.id == "1")
        #expect(group.name == "2026-27 English Premier League")
        #expect(group.entries.map(\.rank) == (1...20).map { Optional($0) })
        #expect(group.entries.first?.teamID == "382")  // Manchester City, 5-0-0, 15 pts

        // Arsenal (359), entries[1]: W 4, D (`ties`) 0, L 1, P 12, GD "+4",
        // note "Champions League" #81D6AC.
        let arsenal = try #require(table.entry(for: "359"))
        #expect(arsenal.name == "Arsenal")
        #expect(arsenal.abbreviation == "ARS")
        #expect(arsenal.rank == 2)
        #expect(arsenal.record == Record(wins: 4, losses: 1, ties: 0, points: 12, format: .winDrawLossPoints))
        #expect(arsenal.record.summary == "4-0-1, 12 pts")
        #expect(arsenal.record.gamesPlayed == 5)  // stats.gamesPlayed
        #expect(arsenal.goalDifference == "+4")
        #expect(arsenal.note == "Champions League")
        #expect(arsenal.noteColorHex == "81D6AC")
        // A points table keeps no games behind.
        #expect(arsenal.gamesBehind == "")
        #expect(arsenal.logoURL != nil)

        // Tottenham (367), last: W 0, D 2, L 3, 2 pts, relegation.
        let spurs = try #require(group.entries.last)
        #expect(spurs.teamID == "367")
        #expect(spurs.shortName == "Spurs")
        #expect(spurs.record.summary == "0-2-3, 2 pts")
        #expect(spurs.goalDifference == "-6")
        #expect(spurs.note == "Relegation")
    }

    @Test("NWSL: a draw-heavy table agrees with the feed's own W-D-L summary")
    func nwslTable() throws {
        // Every row's `overall` summary is W-D-L; the parser reads the named
        // stats, so the two must agree row for row.
        let json = try Fixture.json("nwsl_standings")
        let table = parseStandings(from: json, league: .nwsl)
        let summaries = json["children", 0, "standings", "entries"].arrayValue.map { entry in
            entry["stats"].arrayValue.first { $0["type"].stringValue == "total" }?["displayValue"].stringValue ?? ""
        }
        #expect(table.groups[0].entries.map { "\($0.record.wins)-\($0.record.ties)-\($0.record.losses)" } == summaries)

        // Angel City (21422): 12 W, 6 D, 8 L, 42 pts, sixth.
        let angelCity = try #require(table.entry(for: "21422"))
        #expect(angelCity.rank == 6)
        #expect(angelCity.record.summary == "12-6-8, 42 pts")
    }

    @Test("Bundesliga: rows marked with their zones, and one legend line per distinct note (C-2)")
    func bundesZones() throws {
        let table = try standings("bundes_standings", .bundesliga)
        #expect(table.kind == .pointsTable)
        let group = try #require(table.groups.first)
        #expect(group.entries.count == 18)

        // Rows 1-7 and 16-18 carry a note; 8th to 15th none.
        #expect(group.entries.map { $0.zone != nil } == (1...18).map { !(8...15).contains($0) })
        // Hamburg (127), 16th: note {"color": "#FEB4B5", "description": "Relegation playoff"}.
        let hamburg = try #require(table.entry(for: "127"))
        #expect(hamburg.rank == 16)
        #expect(hamburg.zone == StandingsZone(note: "Relegation playoff", colorHex: "FEB4B5"))
        // Werder Bremen (137), 8th: no note, so no bar.
        #expect(table.entry(for: "137")?.zone == nil)

        // Top of the table first. Europa League and Conference League
        // qualifying share a colour but each gets its own line.
        #expect(group.zones == [
            StandingsZone(note: "Champions League", colorHex: "81D6AC"),
            StandingsZone(note: "Europa League", colorHex: "B2BFD0"),
            StandingsZone(note: "Conference League qualifying", colorHex: "B2BFD0"),
            StandingsZone(note: "Relegation playoff", colorHex: "FEB4B5"),
            StandingsZone(note: "Relegation", colorHex: "FF7F84"),
        ])

        // A table with no notes has no legend.
        #expect(try standings("nba_standings", .nba).groups.allSatisfy(\.zones.isEmpty))
    }

    @Test("A soccer table goes by the league's name, not the season's, in its title and the header (B-8)")
    func soccerTableTitle() throws {
        let table = try standings("bundes_standings", .bundesliga)
        let group = try #require(table.groups.first)
        let leagueName = LeagueID.bundesliga.descriptor.displayName
        #expect(leagueName == "Bundesliga")
        // The feed names its one table after the season.
        #expect(group.name == "2026-27 German Bundesliga")
        #expect(group.title(kind: table.kind, leagueName: leagueName) == "Bundesliga")

        // SC Freiburg (126): 3 W, 1 D, 0 L, 10 pts, third.
        let freiburg = TeamRef(
            league: .bundesliga, espnID: "126",
            displayName: "SC Freiburg", shortName: "Freiburg", abbreviation: "SCF", location: "",
            colorHex: "", alternateColorHex: "",
            logoURL: nil, logoDarkURL: nil, logoAsset: nil
        )
        let summary = TeamHeaderSummary(
            team: freiburg, games: [], nextGame: 0,
            record: Record(wins: 3, losses: 0, ties: 1, format: .winLossTie), standings: table
        )
        #expect(summary.standing == "3rd in Bundesliga")
        #expect(TeamHeaderSummary.standing(of: "126", in: table, leagueName: leagueName) == "3rd in Bundesliga")

        // The schedule's record reads in the table's W-D-L order.
        let row = try #require(table.entry(for: "126"))
        #expect(row.record.summary == "3-1-0, 10 pts")
        #expect(Record(wins: 3, losses: 0, ties: 1, format: .winLossTie).summary == "3-1-0")

        // A conference keeps the feed's name: Kansas (2305), 16th in the Big 12.
        let ncaaf = try standings("ncaaf_standings", .collegeFootball)
        let big12 = try #require(ncaaf.group(containing: "2305"))
        #expect(big12.title(kind: ncaaf.kind, leagueName: "NCAA Football") == "Big 12 Conference")
        // The header goes by the feed's short name, so it fits beside the
        // record (T1).
        #expect(big12.shortName == "Big 12")
        #expect(TeamHeaderSummary.standing(of: "2305", in: ncaaf, leagueName: "NCAA Football") == "16th in Big 12")
    }

    // MARK: Basketball

    @Test("NBA: two conferences in preseason, every seed 0 so feed order is kept")
    func nbaPreseason() throws {
        let table = try standings("nba_standings", .nba)
        #expect(table.kind == .records)
        #expect(table.seasonDisplayName == "2026-27")
        #expect(table.seasonLabel == "2026-27")
        #expect(Standings.seasonLabel("2026") == "2026")
        #expect(Standings.seasonLabel("Week 8 Poll") == "Week 8 Poll")
        #expect(table.groups.map(\.name) == ["Eastern Conference", "Western Conference"])
        #expect(table.groups.map(\.id) == ["5", "6"])
        #expect(table.groups.map(\.abbreviation) == ["East", "West"])

        // Hawks (1), first in the East: 0-0, GB "-", seed 0.
        let hawks = try #require(table.entry(for: "1"))
        #expect(table.group(containing: "1")?.name == "Eastern Conference")
        #expect(table.groups[0].entries.first?.teamID == "1")
        #expect(hawks.rank == nil)
        #expect(hawks.record == Record(wins: 0, losses: 0, format: .winLoss))
        #expect(hawks.record.summary == "0-0")
        #expect(hawks.gamesBehind == "-")
        #expect(hawks.conferenceRecord == "0-0")
        // `points` there is not a points total, so it is not read.
        #expect(hawks.record.points == nil)
    }

    @Test("WNBA: a finished season, seeded, with clinchers")
    func wnbaFinal() throws {
        let table = try standings("wnba_standings", .wnba)
        // Dream (20): 30-14, East's first seed, clinched "x", W5.
        let dream = try #require(table.entry(for: "20"))
        #expect(dream.rank == 1)
        #expect(dream.record.summary == "30-14")
        #expect(dream.clincher == "x")
        #expect(dream.streak == "W5")
        #expect(dream.conferenceRecord == "15-5")
        // The WNBA's `points` (8.0 for the Dream) is games over .500.
        #expect(dream.record.points == nil)
        #expect(table.groups[1].entries.map(\.rank) == (1...8).map { Optional($0) })
    }

    @Test("NCAAW: last season's tables, reordered by seed from the feed's reverse order")
    func ncaawSeeded() throws {
        let table = try standings("ncaaw_standings", .womensCollegeBasketball)
        // children[i].standings.seasonDisplayName, not the root's 2026-27.
        #expect(table.seasonDisplayName == "2025-26")
        // America East lists seed 9 first; the table puts Vermont (1) there.
        #expect(table.groups[0].entries.first?.teamID == "261")
        #expect(table.groups[0].entries.map(\.rank) == (1...9).map { Optional($0) })

        // Kansas (2305) in the Big 12: 22-14, seed 11, 9 GB, 8-10 in conference.
        let kansas = try #require(table.entry(for: "2305"))
        #expect(table.group(containing: "2305")?.abbreviation == "big12")
        #expect(kansas.rank == 11)
        #expect(table.groups[1].entries.firstIndex { $0.teamID == "2305" } == 10)
        #expect(kansas.record.summary == "22-14")
        #expect(kansas.gamesBehind == "9")
        #expect(kansas.conferenceRecord == "8-10")
    }

    // MARK: Football

    @Test("NCAAF FBS: Sun Belt's divisions are found a level down, and losses come from the summary")
    func ncaafTree() throws {
        let table = try standings("ncaaf_standings", .collegeFootball)
        #expect(table.kind == .records)
        #expect(table.seasonDisplayName == "2026")
        // Big 12 has a table; Sun Belt (37) has none, only its two divisions.
        #expect(table.groups.map(\.name) == ["Big 12 Conference", "Sun Belt - East", "Sun Belt - West"])
        #expect(table.groups.map(\.id) == ["4", "167", "168"])
        #expect(table.groups.map(\.entries.count) == [16, 7, 7])

        // Kansas (2305): stats carry `wins` 1 but no `losses`; `overall` is
        // "1-2". Seed 16 of 16, 2.5 back, 0-1 in conference, L2.
        let kansas = try #require(table.entry(for: "2305"))
        #expect(kansas.record == Record(wins: 1, losses: 2, format: .winLoss))
        #expect(kansas.record.summary == "1-2")
        #expect(kansas.rank == 16)
        #expect(table.groups[0].entries.last?.teamID == "2305")
        #expect(kansas.gamesBehind == "2.5")
        #expect(kansas.conferenceRecord == "0-1")
        #expect(kansas.streak == "L2")

        // The same stat name repeats per split (`homerecord_wins` is also
        // named "wins"); reading by type keeps the overall one. Cincinnati
        // (2132): 4-0 overall, 4-0 at home, 0-0 away.
        let cincinnati = try #require(table.entry(for: "2132"))
        #expect(cincinnati.record.summary == "4-0")
        #expect(cincinnati.rank == 1)

        // UL Monroe (2433), last in the West, 0-4.
        #expect(table.groups[2].entries.last?.record.summary == "0-4")
    }

    // MARK: Hockey

    @Test("NHL: W-L-OTL with points, in preseason every column 0")
    func nhlPreseason() throws {
        let table = try standings("nhl_standings", .nhl)
        #expect(table.groups.map(\.name) == ["Eastern Conference", "Western Conference"])
        #expect(table.groups.map(\.id) == ["7", "8"])

        // Ducks (25), Western Conference entries[9]: `otLosses` 0,
        // `overall` "0-0-0, 0 PTS".
        let ducks = try #require(table.entry(for: "25"))
        #expect(table.group(containing: "25")?.name == "Western Conference")
        #expect(table.groups[1].entries[9].teamID == "25")
        #expect(ducks.name == "Anaheim Ducks")
        #expect(ducks.shortName == "Ducks")
        #expect(ducks.record == Record(wins: 0, losses: 0, overtimeLosses: 0, points: 0, format: .winLossOvertimeLoss))
        #expect(ducks.record.summary == "0-0-0")
        #expect(ducks.gamesBehind == "-")
        #expect(ducks.rank == nil)
    }

    @Test("NHL: overtime losses are their own column, read from otLosses, with points")
    func nhlOvertimeLosses() throws {
        // The capture is preseason, so the Ducks' row (children[1] entries[9])
        // is given a season: stats[11] wins 40, stats[4] losses 30,
        // stats[0] otLosses 12, stats[7] points 92. Only `value` changes.
        let row: [JSON.Index] = ["children", 1, "standings", "entries", 9, "stats"]
        var json = try Fixture.json("nhl_standings")
        for (index, value) in [(11, 40.0), (4, 30.0), (0, 12.0), (7, 92.0)] {
            json = json.setting(row + [.index(index), "value"], to: .number(value))
        }
        #expect(json[row + [0, "type"]].stringValue == "otlosses")
        #expect(json[row + [4, "type"]].stringValue == "losses")
        #expect(json[row + [7, "type"]].stringValue == "points")
        #expect(json[row + [11, "type"]].stringValue == "wins")

        let ducks = try #require(parseStandings(from: json, league: .nhl).entry(for: "25"))
        #expect(ducks.record.wins == 40)
        #expect(ducks.record.losses == 30)
        #expect(ducks.record.overtimeLosses == 12)
        #expect(ducks.record.points == 92)
        #expect(ducks.record.gamesPlayed == 82)
        #expect(ducks.record.summary == "40-30-12")
        #expect(ducks.record.pointsLabel == "92 pts")
    }

    @Test("NHL: without the named stats, the record falls back to the overall summary")
    func nhlSummaryFallback() throws {
        let json = document(#"""
        {"children": [{"id": "8", "name": "Western Conference", "standings": {"entries": [
          {"team": {"id": "25", "displayName": "Anaheim Ducks"},
           "stats": [
             {"type": "total", "name": "overall", "displayValue": "41-29-12, 94 PTS"},
             {"type": "points", "name": "points", "value": 94}
           ]}
        ]}}]}
        """#)
        let ducks = try #require(parseStandings(from: json, league: .nhl).entry(for: "25"))
        #expect(ducks.record.summary == "41-29-12")
        #expect(ducks.record.points == 94)
    }

    // MARK: Rankings fallback

    @Test("A college tree with no table falls back to the AP poll: rank and record")
    func rankingsFallback() throws {
        // The live FBS rankings (captured 2026-10-09): AP first, then the
        // coaches' poll, and no `children` — so no table to prefer.
        let json = try Fixture.json("ncaaf_rankings")
        #expect(json["rankings"].arrayValue.map { $0["type"].stringValue } == ["ap", "usa"])
        let polls = parseStandings(from: json, league: .collegeFootball)
        #expect(polls.kind == .rankings)
        #expect(polls.seasonDisplayName == "2026")
        #expect(polls.groups.map(\.name) == ["AP Top 25"])
        #expect(polls.groups.map(\.abbreviation) == ["AP Poll"])

        let poll = try #require(polls.groups.first)
        #expect(poll.entries.map(\.rank) == (1...25).map { Optional($0) })

        // Texas (251), first: location "Texas", name "Longhorns".
        let texas = try #require(polls.entry(for: "251"))
        #expect(texas.rank == 1)
        #expect(texas.name == "Texas Longhorns")
        #expect(texas.shortName == "Texas")
        #expect(texas.abbreviation == "TEX")
        #expect(texas.logoURL?.absoluteString == "https://a.espncdn.com/i/teamlogos/ncaa/500/251.png")
        #expect(texas.record.summary == "4-0")
        // Georgia (61), second, 5-0.
        #expect(polls.entry(for: "61")?.rank == 2)
        #expect(polls.entry(for: "61")?.record.summary == "5-0")

        // Ordered by `current`, not feed order: Texas pushed to 26th sorts
        // last. A tie shows as football's third column.
        let first: [JSON.Index] = ["rankings", 0, "ranks", 0]
        let reordered = json
            .setting(first + ["current"], to: .number(26))
            .setting(first + ["recordSummary"], to: .string("4-0-1"))
        let resorted = try #require(parseStandings(from: reordered, league: .collegeFootball).groups.first)
        #expect(resorted.entries.first?.teamID == "61")
        #expect(resorted.entries.last?.teamID == "251")
        #expect(resorted.entries.last?.record.summary == "4-0-1")

        // Without an AP poll, the first poll with ranks is read.
        let coachesOnly = json.setting(["rankings", 0, "ranks"], to: .array([]))
        #expect(parseRankings(from: coachesOnly, league: .collegeFootball).groups.map(\.name) == ["AFCA Coaches Poll"])
    }

    @Test("NCAAW's rankings are last season's final AP poll")
    func ncaawRankings() throws {
        let polls = parseRankings(from: try Fixture.json("ncaaw_rankings"), league: .womensCollegeBasketball)
        #expect(polls.seasonDisplayName == "2025-26")
        #expect(polls.groups.map(\.name) == ["AP Top 25"])
        // UCLA (26) first at 37-1, then South Carolina, UConn and Texas.
        #expect(polls.groups[0].entries.prefix(4).map(\.teamID) == ["26", "2579", "41", "251"])
        #expect(polls.entry(for: "251")?.record.summary == "35-4")
    }

    @Test("No tables and no polls is empty standings, not a crash")
    func emptyDocuments() {
        #expect(parseStandings(from: .null, league: .nba).isEmpty)
        #expect(parseStandings(from: document(#"{"children": []}"#), league: .nba).isEmpty)
        #expect(parseRankings(from: document(#"{"rankings": []}"#), league: .collegeFootball).isEmpty)
        #expect(Standings.empty.entry(for: "1") == nil)
    }

    @Test("Record summaries read as their numbers, dropping anything after a comma")
    func recordSummaries() {
        #expect(parseRecordSummary("4-0") == [4, 0])
        #expect(parseRecordSummary("16-6-4") == [16, 6, 4])
        #expect(parseRecordSummary("0-0-0, 0 PTS") == [0, 0, 0])
        #expect(parseRecordSummary("") == [])
        #expect(parseRecordSummary("-") == [])
    }
}

// MARK: - Streak and conference columns (R-5)

@Suite("Standings on a team page")
struct StandingsSnapshotTests {
    /// A table of `count` teams, ids "1" to "\(count)", first place first.
    private func table(_ count: Int) -> StandingsGroup {
        StandingsGroup(id: "t", name: "Table", abbreviation: "", entries: (1...count).map { place in
            StandingsEntry(
                teamID: "\(place)", name: "Team \(place)", shortName: "\(place)", abbreviation: "",
                logoURL: nil, record: Record(wins: 0, losses: 0, format: .winLoss), rank: place,
                gamesBehind: "", conferenceRecord: "", goalDifference: "", streak: "",
                note: "", noteColorHex: "", clincher: ""
            )
        })
    }

    @Test("A division or other short table shows whole (T5)")
    func shortTableWhole() {
        #expect(table(4).snapshotRows(around: "2") == 0..<4)
        #expect(table(StandingsGroup.wholeTableLimit).snapshotRows(around: "8") == 0..<StandingsGroup.wholeTableLimit)
        #expect(!table(5).isSnapshot(around: "3"))
        // A short table without the team shows whole too.
        #expect(table(4).snapshotRows(around: "99") == 0..<4)
    }

    @Test("A long table shows two places either side of the team, slid to keep five at either end (T5)")
    func longTableAroundTheTeam() {
        let american = table(15)
        // The Royals, 13th of 15: 11th to 15th.
        #expect(american.snapshotRows(around: "13") == 10..<15)
        #expect(american.snapshotRows(around: "8") == 5..<10)
        #expect(american.isSnapshot(around: "8"))
        // Near the top or the foot, still five rows.
        #expect(american.snapshotRows(around: "1") == 0..<5)
        #expect(american.snapshotRows(around: "2") == 0..<5)
        #expect(american.snapshotRows(around: "15") == 10..<15)
        // A poll the team isn't ranked in: its top five.
        #expect(american.snapshotRows(around: "99") == 0..<5)
    }

    @Test("The NBA's 15-team conference is a snapshot; the Sun Belt's 7-team division is whole")
    func capturedTables() throws {
        let nba = parseStandings(from: try Fixture.json("nba_standings"), league: .nba)
        let east = try #require(nba.groups.first)
        let team = try #require(east.entries.dropFirst(7).first)
        let rows = east.snapshotRows(around: team.teamID)
        #expect(rows.count == StandingsGroup.snapshotReach * 2 + 1)
        #expect(east.entries[rows].contains { $0.teamID == team.teamID })

        let ncaaf = parseStandings(from: try Fixture.json("ncaaf_standings"), league: .collegeFootball)
        let division = try #require(ncaaf.groups.first { $0.entries.count == 7 })
        #expect(division.snapshotRows(around: division.entries[3].teamID) == division.entries.indices)
    }

    @Test("Tables go by short names in the header: AL, West, Big 12, a division as it is")
    func shortTitles() {
        func group(_ name: String, shortName: String = "") -> StandingsGroup {
            StandingsGroup(id: name, name: name, abbreviation: "", entries: [], shortName: shortName)
        }
        #expect(group("American League").shortTitle(kind: .records, leagueName: "MLB") == "AL")
        #expect(group("National League").shortTitle(kind: .records, leagueName: "MLB") == "NL")
        #expect(group("American League East").shortTitle(kind: .records, leagueName: "MLB") == "AL East")
        #expect(group("Western Conference").shortTitle(kind: .records, leagueName: "MLS") == "West")
        #expect(group("Big 12 Conference", shortName: "Big 12").shortTitle(kind: .records, leagueName: nil) == "Big 12")
        #expect(group("Sun Belt Conference").shortTitle(kind: .records, leagueName: nil) == "Sun Belt")
        #expect(group("AFC West").shortTitle(kind: .records, leagueName: "NFL") == "AFC West")
        #expect(group("2026-27 German Bundesliga").shortTitle(kind: .pointsTable, leagueName: "Bundesliga") == "Bundesliga")
        #expect(StandingsGroup.isDivisionTitle("AFC West"))
        #expect(StandingsGroup.isDivisionTitle("NL Central"))
        #expect(!StandingsGroup.isDivisionTitle("Mountain West"))
        #expect(!StandingsGroup.isDivisionTitle("West"))
    }

    @Test("The clincher legend spells out the marks on show, in the feed's words (T5)")
    func clincherLegend() throws {
        let wnba = parseStandings(from: try Fixture.json("wnba_standings"), league: .wnba)
        let dream = try #require(wnba.entry(for: "20"))
        #expect(dream.clincherNote == "Clinched Playoff Berth")
        let legend = StandingsClincher.legend(for: wnba.groups.flatMap(\.entries))
        #expect(legend.contains("x Clinched Playoff Berth"))
        #expect(legend.contains("e Eliminated From Playoffs"))
        // Each mark once.
        #expect(Set(legend).count == legend.count)

        func entry(_ id: String, _ mark: String, note: String = "") -> StandingsEntry {
            StandingsEntry(
                teamID: id, name: id, shortName: id, abbreviation: "", logoURL: nil,
                record: Record(wins: 0, losses: 0, format: .winLoss), rank: nil,
                gamesBehind: "", conferenceRecord: "", goalDifference: "", streak: "",
                note: "", noteColorHex: "", clincher: mark, clincherNote: note
            )
        }
        // Without the feed's words, the marks every league shares are
        // spelled out; any other is left out rather than guessed.
        #expect(StandingsClincher.legend(for: [entry("1", "e"), entry("2", "z"), entry("3", "e"), entry("4", "")])
            == ["e Eliminated From Playoffs"])
        #expect(StandingsClincher.legend(for: [entry("1", "z", note: "Clinched Division")]) == ["z Clinched Division"])
    }

    @Test("A team page shows the team's own table, else the first with rows")
    func teamPageGroup() throws {
        let nba = parseStandings(from: try Fixture.json("nba_standings"), league: .nba)
        let west = try #require(nba.groups.last)
        let team = try #require(west.entries.first)
        #expect(nba.teamPageGroup(for: team.teamID)?.id == west.id)
        #expect(nba.teamPageGroup(for: "no-such-team")?.id == nba.groups.first?.id)
        #expect(Standings.empty.teamPageGroup(for: "1") == nil)
    }
}

@Suite("Standings extra columns")
struct StandingsExtraColumnTests {
    @Test("Conf and Strk show where some row fills them in, after a record table's own columns")
    func shownWhenFilled() throws {
        // WNBA: every row has both (the Dream: "15-5", "W5").
        let wnba = try standings("wnba_standings", .wnba)
        for group in wnba.groups {
            #expect(group.extraColumns(kind: wnba.kind, isAccessibilitySize: false) == [.conferenceRecord, .streak])
        }
        // NCAAF: Big 12 and both Sun Belt divisions; Kansas "0-1", "L2".
        let ncaaf = try standings("ncaaf_standings", .collegeFootball)
        #expect(ncaaf.groups.allSatisfy {
            $0.extraColumns(kind: ncaaf.kind, isAccessibilitySize: false) == [.conferenceRecord, .streak]
        })

        // NHL rows carry a streak but no `vsconf`: Strk alone.
        let nhl = try standings("nhl_standings", .nhl)
        #expect(nhl.groups.allSatisfy { $0.entries.allSatisfy(\.conferenceRecord.isEmpty) })
        #expect(nhl.groups.allSatisfy {
            $0.extraColumns(kind: nhl.kind, isAccessibilitySize: false) == [.streak]
        })
    }

    @Test("No extra columns at accessibility sizes, in a soccer table or poll, or where every row is blank")
    func hidden() throws {
        let wnba = try standings("wnba_standings", .wnba)
        #expect(wnba.groups[0].extraColumns(kind: wnba.kind, isAccessibilitySize: true).isEmpty)

        let epl = try standings("epl_standings", .premierLeague)
        #expect(epl.groups[0].extraColumns(kind: epl.kind, isAccessibilitySize: false).isEmpty)

        let polls = parseRankings(from: try Fixture.json("ncaaf_rankings"), league: .collegeFootball)
        #expect(polls.groups[0].extraColumns(kind: polls.kind, isAccessibilitySize: false).isEmpty)

        // The NBA's preseason rows, their streak and conference record blanked.
        let nba = try standings("nba_standings", .nba)
        let blank = nba.groups[0].entries.map { entry in
            StandingsEntry(
                teamID: entry.teamID, name: entry.name, shortName: entry.shortName,
                abbreviation: entry.abbreviation, logoURL: entry.logoURL, record: entry.record,
                rank: entry.rank, gamesBehind: entry.gamesBehind, conferenceRecord: "",
                goalDifference: entry.goalDifference, streak: "", note: entry.note,
                noteColorHex: entry.noteColorHex, clincher: entry.clincher
            )
        }
        let group = StandingsGroup(id: "5", name: "Eastern Conference", abbreviation: "East", entries: blank)
        #expect(group.extraColumns(kind: .records, isAccessibilitySize: false).isEmpty)
        // One row with a streak is enough to show the column.
        var oneStreak = blank
        oneStreak[3] = nba.groups[0].entries[3]
        #expect(StandingsGroup(id: "5", name: "East", abbreviation: "East", entries: oneStreak)
            .extraColumns(kind: .records, isAccessibilitySize: false) == [.conferenceRecord, .streak])
    }
}

// MARK: - Poll ranks (R-5)

@Suite("Poll ranks")
struct PollRanksTests {
    @Test("The AP poll's ranks, by team id, prefix ranked names only")
    func apRanks() throws {
        let ranks = PollRanks.parse(from: try Fixture.json("ncaaf_rankings"), league: .collegeFootball)
        #expect(ranks.pollName == "AP Top 25")
        #expect(ranks.ranks.count == 25)
        #expect(ranks.rank(of: "251") == 1)    // Texas
        #expect(ranks.rank(of: "84") == 7)     // Indiana
        #expect(ranks.rank(of: "2305") == nil) // Kansas, unranked

        #expect(ranks.prefixed("Indiana", teamID: "84") == "#7 Indiana")
        #expect(ranks.prefixed("Kansas", teamID: "2305") == "Kansas")
        #expect(PollRanks.prefixed("Texas", rank: 1) == "#1 Texas")
        #expect(PollRanks.prefixed("Texas", rank: 0) == "Texas")
        #expect(PollRanks.prefixed("Texas", rank: nil) == "Texas")
        #expect(PollRanks.badge(rank: 22) == "#22")
        #expect(PollRanks.badge(rank: nil) == nil)

        // The women's poll: Texas fourth.
        let ncaaw = PollRanks.parse(from: try Fixture.json("ncaaw_rankings"), league: .womensCollegeBasketball)
        #expect(ncaaw.rank(of: "251") == 4)
    }

    @Test("Standings ranked by table, not poll, give no poll ranks")
    func tablesAreNotPolls() throws {
        #expect(PollRanks(try standings("ncaaf_standings", .collegeFootball)).isEmpty)
        #expect(PollRanks(Standings.empty).isEmpty)
        #expect(PollRanks.parse(from: .null, league: .collegeFootball).isEmpty)
    }

    @Test("The store asks once an hour per college league, never for a pro one, and retries a failure")
    func store() async throws {
        let ncaaf = LeagueID.collegeFootball.rankingsURL
        let poll = try RecordingTransport.Reply.fixture("ncaaf_rankings")
        let transport = RecordingTransport { url, _ in
            url.absoluteString == ncaaf ? poll : .status(503)
        }
        let clock = PollClock()
        let store = PollRankStore(client: HTTPClient(transport: transport), now: { clock.now })

        #expect(await store.ranks(for: .nba).isEmpty)
        #expect(transport.requestCount == 0)

        #expect(await store.ranks(for: .collegeFootball).rank(of: "84") == 7)
        #expect(await store.ranks(for: .collegeFootball).rank(of: "84") == 7)
        #expect(transport.urls.map(\.absoluteString) == [ncaaf])

        // An hour on, the poll is asked for again.
        clock.advance(by: PollRankStore.timeToLive + 1)
        _ = await store.ranks(for: .collegeFootball)
        #expect(transport.requestCount == 2)

        // A failure is empty, and not kept.
        #expect(await store.ranks(for: .womensCollegeBasketball).isEmpty)
        #expect(await store.ranks(for: .womensCollegeBasketball).isEmpty)
        #expect(transport.requestCount == 4)
    }

    @Test("The standings store asks once an hour per league, and retries a failure")
    func standingsStore() async throws {
        let table = try standings("epl_standings", .premierLeague)
        let loads = LoadCounter()
        let clock = PollClock()
        let store = StandingsStore(load: { league in
            loads.increment()
            return league == .premierLeague ? table : nil
        }, now: { clock.now })

        #expect(await store.standings(for: .premierLeague) == table)
        #expect(await store.standings(for: .premierLeague) == table)
        #expect(loads.count == 1)

        // An hour on, the table is asked for again.
        clock.advance(by: StandingsStore.timeToLive + 1)
        _ = await store.standings(for: .premierLeague)
        #expect(loads.count == 2)

        // A failure is nil, and not kept.
        #expect(await store.standings(for: .nba) == nil)
        #expect(await store.standings(for: .nba) == nil)
        #expect(loads.count == 4)
    }

    @Test("A team with no schedule takes its record from its standings row")
    func standingsRecordFallback() throws {
        let table = try standings("epl_standings", .premierLeague)
        let entry = try #require(table.groups.flatMap(\.entries).first { $0.record.gamesPlayed > 0 })
        #expect(TeamHeaderSummary.standingsRecord(of: entry.teamID, in: table) == entry.record.summary)
        #expect(TeamHeaderSummary.standingsRecord(of: "no-such-team", in: table) == nil)
        #expect(TeamHeaderSummary.standingsRecord(of: entry.teamID, in: .empty) == nil)
    }

    @Test("Before a season's first game the header keeps the standings' record, not 0-0 beside last season's place")
    func headerRecordBeforeTheFirstGame() {
        let unplayed = Record(wins: 0, losses: 0, format: .winLoss)
        let played = Record(wins: 3, losses: 1, format: .winLoss)
        // The Royals in winter: next season's schedule, nothing played,
        // and last season's table.
        #expect(TeamHeaderSummary.headerRecord(scheduleRecord: unplayed, hasGames: true, standingsRecord: "82-80") == "82-80")
        // A new season whose table has been reset too: the schedule's own.
        #expect(TeamHeaderSummary.headerRecord(scheduleRecord: unplayed, hasGames: true, standingsRecord: nil) == "0-0")
        // Once a game is played the schedule's record leads.
        #expect(TeamHeaderSummary.headerRecord(scheduleRecord: played, hasGames: true, standingsRecord: "82-80") == "3-1")
        // No schedule at all: the table's, or nothing.
        #expect(TeamHeaderSummary.headerRecord(scheduleRecord: unplayed, hasGames: false, standingsRecord: "82-80") == "82-80")
        #expect(TeamHeaderSummary.headerRecord(scheduleRecord: unplayed, hasGames: false, standingsRecord: nil) == nil)
    }
}

/// Counts a store's loads, from whatever task runs them.
private final class LoadCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var current = 0

    var count: Int { lock.withLock { current } }

    func increment() {
        lock.withLock { current += 1 }
    }
}

/// A settable clock for the poll store's time-to-live.
private final class PollClock: @unchecked Sendable {
    private let lock = NSLock()
    private var current = Date(timeIntervalSince1970: 1_790_856_000)

    var now: Date { lock.withLock { current } }

    func advance(by interval: TimeInterval) {
        lock.withLock { current += interval }
    }
}

// MARK: - Seasons

@Suite("Standings seasons")
struct StandingsSeasonTests {
    /// Noon UTC on the given day.
    private func day(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "UTC"))
        return try #require(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)))
    }

    @Test("Each league names its season as the feeds did on capture day")
    func captureDaySeasons() throws {
        // FIXTURES.md, "Seasons the feeds returned" (2026-09-28).
        let captured = try day(2026, 9, 28)
        let expected: [(LeagueID, Int)] = [
            (.nba, 2027), (.nhl, 2027), (.womensCollegeBasketball, 2027), (.mensCollegeBasketball, 2027),
            (.wnba, 2026), (.collegeFootball, 2026), (.nfl, 2026),
            (.premierLeague, 2026), (.laLiga, 2026), (.ligaMX, 2026), (.nwsl, 2026),
            (.mls, 2026), (.mlb, 2026),
        ]
        for (league, season) in expected {
            #expect(league.descriptor.standingsSeason(at: captured) == season, "\(league)")
        }
    }

    @Test("Seasons roll over in the league's month, not on New Year's Day")
    func rollovers() throws {
        // January: football and soccer are still in last year's season.
        let january = try day(2027, 1, 15)
        #expect(LeagueID.nfl.descriptor.standingsSeason(at: january) == 2026)
        #expect(LeagueID.premierLeague.descriptor.standingsSeason(at: january) == 2026)
        #expect(LeagueID.nba.descriptor.standingsSeason(at: january) == 2027)
        #expect(LeagueID.mls.descriptor.standingsSeason(at: january) == 2027)

        // July: the NBA names its next season; European soccer has rolled.
        let july = try day(2027, 7, 15)
        #expect(LeagueID.nba.descriptor.standingsSeason(at: july) == 2028)
        #expect(LeagueID.premierLeague.descriptor.standingsSeason(at: july) == 2027)
        #expect(LeagueID.nfl.descriptor.standingsSeason(at: july) == 2027)

        // A league without a descriptor leaves the season to the feed.
        #expect(LeagueID(sport: "hockey", league: "ahl").descriptor.standingsSeason(at: july) == nil)
    }

    @Test("The standings request names the computed season and the college group")
    func standingsRequest() throws {
        let captured = try day(2026, 9, 28)
        let base = "https://site.api.espn.com/apis/v2/sports"
        let season = LeagueID.womensCollegeBasketball.descriptor.standingsSeason(at: captured)
        #expect(LeagueID.womensCollegeBasketball.standingsURL(season: season)
            == "\(base)/basketball/womens-college-basketball/standings?group=50&season=2027")
        #expect(LeagueID.collegeFootball.rankingsURL
            == "https://site.api.espn.com/apis/site/v2/sports/football/college-football/rankings")
    }
}

/// The whole league in one table (`Standings.overallGroup`), which a team
/// page's Standings card switches to from the team's own table
/// (`StandingsScope`, `StandingsOverall`).
@Suite("Overall standings")
struct OverallStandingsTests {
    private func entry(
        _ id: String,
        wins: Int,
        losses: Int,
        ties: Int = 0,
        points: Int? = nil,
        goalDifference: String = "",
        note: String = "",
        clincher: String = "",
        format: Record.Format = .winLoss
    ) -> StandingsEntry {
        StandingsEntry(
            teamID: id, name: "Team \(id)", shortName: id, abbreviation: id, logoURL: nil,
            record: Record(wins: wins, losses: losses, ties: ties, points: points, format: format),
            rank: nil, gamesBehind: "9", conferenceRecord: "", goalDifference: goalDifference,
            streak: "", note: note, noteColorHex: note.isEmpty ? "" : "81D6AC", clincher: clincher
        )
    }

    private func table(_ id: String, _ entries: [StandingsEntry]) -> StandingsGroup {
        StandingsGroup(id: id, name: id, abbreviation: id, entries: entries)
    }

    @Test("The NBA's two conferences merge into one table of thirty, best record first, each team once")
    func nbaOverall() throws {
        let nba = try standings("nba_standings", .nba)
        let overall = try #require(nba.overallGroup(named: "NBA"))
        #expect(overall.id == Standings.overallGroupID)
        #expect(overall.name == "NBA")
        #expect(overall.entries.count == 30)
        #expect(Set(overall.entries.map(\.teamID)).count == 30)
        #expect(overall.entries.map(\.rank) == Array(1...30).map(Optional.some))
        let percentages = overall.entries.map(\.winningPercentage)
        #expect(percentages == percentages.sorted(by: >))
        // Games behind are behind this table's leader.
        #expect(overall.entries.first?.gamesBehind == "-")
        let leader = try #require(overall.entries.first?.record)
        for entry in overall.entries {
            #expect(entry.gamesBehind == StandingsEntry.gamesBehind(entry.record, leader: leader))
        }
        // The team's own table is untouched.
        #expect(nba.groups.count == 2)
        #expect(overall.shortTitle(kind: nba.kind, leagueName: "NBA") == "NBA")
    }

    @Test("Hockey's overall table goes by points, and keeps no games behind")
    func nhlOverall() throws {
        let nhl = try standings("nhl_standings", .nhl)
        let overall = try #require(nhl.overallGroup(named: "NHL"))
        #expect(overall.entries.count == 32)
        let points = overall.entries.map { $0.record.points ?? -1 }
        #expect(points == points.sorted(by: >))
        #expect(overall.entries.allSatisfy { $0.gamesBehind.isEmpty })
    }

    @Test("One table, a poll, or a league too large for one table has no overall table")
    func noOverall() throws {
        #expect(try standings("epl_standings", .premierLeague).overallGroup(named: "Premier League") == nil)
        let polls = parseRankings(from: try Fixture.json("ncaaf_rankings"), league: .collegeFootball)
        #expect(polls.overallGroup(named: "NCAA Football") == nil)
        #expect(Standings.empty.overallGroup(named: "None") == nil)

        let east = (0..<40).map { entry("E\($0)", wins: $0, losses: 40 - $0) }
        let west = (0..<40).map { entry("W\($0)", wins: $0, losses: 40 - $0) }
        let large = Standings(kind: .records, seasonDisplayName: "2026", groups: [table("East", east), table("West", west)])
        #expect(large.overallGroup(named: "All") == nil)
        let fits = Standings(kind: .records, seasonDisplayName: "2026", groups: [table("East", Array(east.prefix(32))), table("West", Array(west.prefix(32)))])
        #expect(fits.overallGroup(named: "All")?.entries.count == Standings.overallTableLimit)
        // A table with no rows is nothing to merge.
        let lone = Standings(kind: .records, seasonDisplayName: "2026", groups: [table("East", east), table("West", [])])
        #expect(lone.overallGroup(named: "All") == nil)
    }

    @Test("Records go by winning percentage, a tie counting half, then wins, losses and name")
    func recordOrder() {
        let best = entry("A", wins: 10, losses: 2)
        let tied = entry("B", wins: 9, losses: 2, ties: 1)
        let fewer = entry("C", wins: 5, losses: 1)
        let same = entry("D", wins: 10, losses: 2)
        let unplayed = entry("E", wins: 0, losses: 0)
        let winless = entry("F", wins: 0, losses: 3)
        #expect(StandingsEntry.isAheadOverall(best, tied))
        #expect(!StandingsEntry.isAheadOverall(tied, best))
        // The same percentage: the more wins.
        #expect(StandingsEntry.isAheadOverall(best, fewer))
        // Level on everything: by name, either way round.
        #expect(StandingsEntry.isAheadOverall(best, same))
        #expect(!StandingsEntry.isAheadOverall(same, best))
        // No games yet sits above no wins.
        #expect(StandingsEntry.isAheadOverall(unplayed, winless))
        #expect(tied.winningPercentage == 9.5 / 12)
        #expect(unplayed.winningPercentage == 0)

        let merged = Standings(kind: .records, seasonDisplayName: "", groups: [table("One", [winless, tied, same]), table("Two", [fewer, unplayed, best])])
        #expect(merged.overallGroup(named: "All")?.entries.map(\.teamID) == ["A", "D", "C", "B", "E", "F"])
    }

    @Test("A points table goes by points, then goal difference, then wins")
    func pointsOrder() {
        let top = entry("A", wins: 5, losses: 0, points: 15, goalDifference: "+9", format: .winDrawLossPoints)
        let second = entry("B", wins: 4, losses: 0, ties: 3, points: 15, goalDifference: "+4", format: .winDrawLossPoints)
        let third = entry("C", wins: 4, losses: 1, ties: 2, points: 14, goalDifference: "+12", format: .winDrawLossPoints)
        let negative = entry("D", wins: 4, losses: 1, ties: 2, points: 14, goalDifference: "-3", format: .winDrawLossPoints)
        let east = table("Eastern Conference", [negative, top])
        let west = table("Western Conference", [third, second])
        let mls = Standings(kind: .pointsTable, seasonDisplayName: "2026", groups: [east, west])
        let overall = mls.overallGroup(named: "MLS")
        #expect(overall?.entries.map(\.teamID) == ["A", "B", "C", "D"])
        #expect(overall?.entries.allSatisfy { $0.gamesBehind.isEmpty } == true)

        // A conference's caption and the switch name the conference; the
        // overall table takes the league's name.
        #expect(StandingsOverall.groupTitle(west, in: mls) == "Western Conference")
        #expect(StandingsOverall.groupLabel(west, in: mls, leagueName: "MLS") == "West")
        #expect(overall?.title(kind: .pointsTable, leagueName: "MLS") == "MLS")
        let one = Standings(kind: .pointsTable, seasonDisplayName: "2026", groups: [east])
        #expect(StandingsOverall.groupTitle(east, in: one) == nil)
    }

    @Test("Games behind are written as a table writes them")
    func gamesBehind() {
        let leader = Record(wins: 10, losses: 2, format: .winLoss)
        #expect(StandingsEntry.gamesBehind(leader, leader: leader) == "-")
        #expect(StandingsEntry.gamesBehind(Record(wins: 8, losses: 4, format: .winLoss), leader: leader) == "2")
        #expect(StandingsEntry.gamesBehind(Record(wins: 9, losses: 4, format: .winLoss), leader: leader) == "1.5")
        #expect(StandingsEntry.gamesBehind(Record(wins: 9, losses: 2, format: .winLoss), leader: leader) == "0.5")
        // A better percentage on fewer games is never behind.
        #expect(StandingsEntry.gamesBehind(Record(wins: 11, losses: 2, format: .winLoss), leader: leader) == "-")
        let points = Record(wins: 5, losses: 0, points: 15, format: .winDrawLossPoints)
        #expect(StandingsEntry.gamesBehind(points, leader: points) == nil)
    }

    @Test("A row moved to the overall table keeps its clincher and loses its zone")
    func placedRows() {
        let clinched = entry("A", wins: 10, losses: 2, note: "Playoffs", clincher: "x")
        let moved = clinched.placed(rank: 3, gamesBehind: "1.5")
        #expect(moved.rank == 3)
        #expect(moved.gamesBehind == "1.5")
        #expect(moved.clincher == "x")
        #expect(moved.note.isEmpty && moved.noteColorHex.isEmpty)
        #expect(moved.record == clinched.record && moved.teamID == "A" && moved.name == clinched.name)
    }

    @Test("A professional league's overall view is its merged table; a college league's is its poll")
    func overallView() throws {
        let nba = try standings("nba_standings", .nba)
        let merged = try #require(StandingsOverall.make(standings: nba, poll: nil, league: .nba))
        #expect(merged.label == "Overall")
        #expect(merged.kind == nba.kind)
        #expect(merged.group.entries.count == 30)
        #expect(merged.menuTitle == "Overall (NBA)")
        let east = try #require(nba.groups.first)
        #expect(StandingsOverall.groupTitle(east, in: nba) == nil)
        #expect(StandingsOverall.groupLabel(east, in: nba, leagueName: "NBA") == east.shortTitle(kind: nba.kind, leagueName: "NBA"))

        // Too many teams for one table: the poll, when there is one.
        let east40 = (0..<40).map { entry("E\($0)", wins: $0, losses: 40 - $0) }
        let west40 = (0..<40).map { entry("W\($0)", wins: $0, losses: 40 - $0) }
        let college = Standings(kind: .records, seasonDisplayName: "2026", groups: [table("Big 12", east40), table("SEC", west40)])
        let polls = parseRankings(from: try Fixture.json("ncaaf_rankings"), league: .collegeFootball)
        let poll = try #require(StandingsOverall.make(standings: college, poll: polls, league: .collegeFootball))
        #expect(poll.label == "Top 25")
        #expect(poll.kind == .rankings)
        #expect(poll.group == polls.groups.first)
        #expect(StandingsOverall.make(standings: college, poll: nil, league: .collegeFootball) == nil)

        // One table, or standings that are already a poll: nothing to switch to.
        let epl = try standings("epl_standings", .premierLeague)
        #expect(StandingsOverall.make(standings: epl, poll: polls, league: .premierLeague) == nil)
        #expect(StandingsOverall.make(standings: polls, poll: polls, league: .collegeFootball) == nil)
    }

    @Test("The card's choice is kept under one key, the team's own table first")
    func scope() {
        #expect(StandingsScope.allCases == [.group, .overall])
        #expect(StandingsScope(rawValue: "overall") == .overall)
        #expect(StandingsScope(rawValue: "") == nil)
        #expect(StandingsScope.storageKey == "standings.scope")
    }
}

