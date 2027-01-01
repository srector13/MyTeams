//
//  GameStoryTests.swift
//  myTeamsTests
//
//  Created by Stephen Rector on 10/8/26.
//  Copyright © 2026 Stephen Rector. All rights reserved.
//

import Foundation
import SwiftUI
import Testing

@testable import myTeams

/// A team known only by league and id, as a favorite the catalog has not
/// named yet.
private func followed(_ league: LeagueID, _ espnID: String) -> TeamRef {
    TeamRef(
        league: league, espnID: espnID,
        displayName: espnID, shortName: espnID, abbreviation: "", location: "",
        colorHex: "", alternateColorHex: "",
        logoURL: nil, logoDarkURL: nil, logoAsset: nil
    )
}

private func story(_ fixture: String) throws -> GameStory {
    GameStory(summary: try Fixture.json(fixture))
}

// MARK: - Timeline

@Suite("Game story timeline")
struct GameStoryTimelineTests {
    /// chiefs_summary_final_401872945: Colts (away, 11) at Chiefs (home, 12),
    /// 33–30 in overtime. Football reads `scoringPlays`.
    @Test("NFL: scoringPlays, in order, with running score and points")
    func nfl() throws {
        let story = try story("chiefs_summary_final_401872945")
        let timeline = story.timeline
        #expect(timeline.count == 13)

        let first = try #require(timeline.first)
        #expect(first.period == 1)
        #expect(first.periodLabel == "")
        #expect(first.clock == "8:25")
        #expect(first.teamID == "11")
        #expect(first.homeAway == "away")
        #expect(first.kind == .score)
        #expect(first.text == "Tyler Warren 1 Yd pass from Daniel Jones (Spencer Shrader Kick)")
        #expect(first.homeScore == 0)
        #expect(first.awayScore == 7)
        #expect(first.points == 7)
        #expect(first.athleteIDs.isEmpty)

        let last = try #require(timeline.last)
        #expect(last.period == 5)
        #expect(last.clock == "0:00")
        #expect(last.teamID == "12")
        #expect(last.homeAway == "home")
        // The feed's trailing space is trimmed.
        #expect(last.text == "Harrison Butker 40 Yd Field Goal")
        #expect(last.homeScore == 33)
        #expect(last.awayScore == 30)
        #expect(last.points == 3)

        #expect(story.abbreviation(teamID: "12") == "KC")
        #expect(story.homeAbbreviation == "KC")
        #expect(story.awayAbbreviation == "IND")
    }

    /// nba_summary_final_401811028: Cavaliers (away, 5) at Hawks (home, 1),
    /// 124–102. Basketball reads `plays` filtered to `scoringPlay`.
    @Test("NBA: scoring plays from plays, with athletes and period names")
    func nba() throws {
        let timeline = try story("nba_summary_final_401811028").timeline
        #expect(timeline.count == 119)

        let first = try #require(timeline.first)
        #expect(first.period == 1)
        #expect(first.periodLabel == "1st Quarter")
        #expect(first.clock == "11:45")
        #expect(first.teamID == "5")
        #expect(first.homeAway == "away")
        #expect(first.text == "Evan Mobley makes 6-foot layup (James Harden assists)")
        #expect(first.athleteIDs == ["4432158", "3992"])
        #expect(first.homeScore == 0)
        #expect(first.awayScore == 2)
        #expect(first.points == 2)

        let last = try #require(timeline.last)
        #expect(last.periodLabel == "4th Quarter")
        #expect(last.clock == "47.2")
        #expect(last.text == "Corey Kispert makes free throw 2 of 3")
        #expect(last.homeScore == 124)
        #expect(last.awayScore == 102)
        #expect(last.points == 1)
    }

    /// royals_summary_final_401817094: Guardians (away, 5) won 11–5 at the
    /// Royals (home, 7). Baseball has no clock; the half names the period.
    @Test("MLB: scoring plays with the inning's half, no clock, repeat athletes dropped")
    func mlb() throws {
        let timeline = try story("royals_summary_final_401817094").timeline
        #expect(timeline.count == 15)

        let first = try #require(timeline.first)
        #expect(first.periodLabel == "Bottom 1st Inning")
        #expect(first.clock == "")
        #expect(first.teamID == "7")
        #expect(first.homeAway == "home")
        #expect(first.text == "Jensen scored on throwing error by catcher Bailey, Witt Jr. stole third.")
        #expect(first.homeScore == 1)
        #expect(first.awayScore == 0)

        let last = try #require(timeline.last)
        #expect(last.period == 9)
        #expect(last.periodLabel == "Top 9th Inning")
        #expect(last.text == "Lowe singled to left, Adell scored and Ramírez scored, Genao to second.")
        #expect(last.homeScore == 5)
        #expect(last.awayScore == 11)
        #expect(last.points == 2)
        // The feed lists 40538 twice (batter and runner).
        #expect(last.athleteIDs == ["5136077", "40538", "5204351"])
    }

    /// ncaaf_summary_final_401856769: home 2305 won 51–6 over 2341.
    @Test("NCAAF: scoringPlays")
    func ncaaf() throws {
        let timeline = try story("ncaaf_summary_final_401856769").timeline
        #expect(timeline.count == 10)

        let first = try #require(timeline.first)
        #expect(first.period == 1)
        #expect(first.clock == "5:59")
        #expect(first.teamID == "2305")
        #expect(first.homeAway == "home")
        #expect(first.text == "Yasin Willis 5 Yd Run (Two-Point Pass Conversion Failed)")
        #expect(first.homeScore == 6)
        #expect(first.awayScore == 0)
        #expect(first.points == 6)

        let last = try #require(timeline.last)
        #expect(last.period == 4)
        #expect(last.clock == "1:56")
        #expect(last.teamID == "2341")
        #expect(last.text == "Will Johnson 39 Yd Field Goal")
        #expect(last.homeScore == 51)
        #expect(last.awayScore == 6)
        #expect(last.points == 3)
    }

    /// epl_summary_final_401879301: Arsenal (home, 359) 3–0 Coventry City
    /// (away, 388). Soccer reads `keyEvents`: three goals and two yellow
    /// cards; substitutions, kick-off and delays are left out.
    @Test("EPL: keyEvents goals and cards, running score counted by team id")
    func epl() throws {
        let timeline = try story("epl_summary_final_401879301").timeline
        #expect(timeline.map(\.kind) == [.score, .score, .yellowCard, .yellowCard, .score])
        #expect(timeline.map(\.clock) == ["15'", "23'", "27'", "34'", "49'"])

        let first = try #require(timeline.first)
        #expect(first.period == 1)
        #expect(first.teamID == "359")
        #expect(first.homeAway == "home")
        #expect(first.text.hasPrefix("Goal! Arsenal 1, Coventry City 0. Kai Havertz (Arsenal)"))
        #expect(first.athleteIDs == ["231182", "298329"])
        #expect(first.homeScore == 1)
        #expect(first.awayScore == 0)
        #expect(first.points == 1)

        let card = timeline[2]
        #expect(card.teamID == "388")
        #expect(card.homeAway == "away")
        #expect(card.text == "Caleb Yirenkyi (Coventry City) is shown the yellow card for a bad foul.")
        #expect(card.homeScore == nil)
        #expect(card.points == nil)

        let last = try #require(timeline.last)
        #expect(last.period == 2)
        #expect(last.homeScore == 3)
        #expect(last.awayScore == 0)
    }

    /// The goals counted from `keyEvents` add up to the header's score in
    /// every soccer fixture.
    @Test("Soccer: counted goals match the final score", arguments: [
        ("bundes_summary_final_401884790", 7, 0),
        ("laliga_summary_final_401882926", 3, 0),
        ("ligamx_summary_final_401877018", 0, 0),
        ("ligue1_summary_final_401876449", 1, 2),
        ("nwsl_summary_final_401853969", 2, 1),
        ("premiere_summary_final_401885704", 5, 0),
        ("seriea_summary_final_401874753", 2, 2),
        ("sporting_summary_final_761450", 3, 0),
        ("uclleague_summary_final_401915423", 0, 1),
        ("wsl_summary_final_401902895", 0, 3),
    ] as [(String, Int, Int)])
    func soccerScores(fixture: String, home: Int, away: Int) throws {
        let goals = try story(fixture).timeline.filter { $0.kind == .score }
        #expect(goals.count == home + away)
        #expect((goals.last?.homeScore ?? 0) == home)
        #expect((goals.last?.awayScore ?? 0) == away)
    }

    /// nhl_summary_final_401881922: Canadiens (away, 10) won 4–1 at Toronto.
    @Test("NHL: goals from plays")
    func nhl() throws {
        let timeline = try story("nhl_summary_final_401881922").timeline
        #expect(timeline.count == 5)
        let first = try #require(timeline.first)
        #expect(first.periodLabel == "2nd")
        #expect(first.clock == "0:51")
        #expect(first.teamID == "10")
        #expect(first.athleteIDs.first == "2562602")
        #expect(timeline.last?.homeScore == 1)
        #expect(timeline.last?.awayScore == 4)
    }
}

// MARK: - Win probability

@Suite("Game story win probability")
struct GameStoryWinProbabilityTests {
    @Test("Final summaries: every point, first and last", arguments: [
        ("chiefs_summary_final_401872945", 211, 0.7693, 1.0),
        ("nba_summary_final_401811028", 473, 0.506, 1.0),
        ("royals_summary_final_401817094", 81, 0.531, 0.0),
        ("ncaaf_summary_final_401856769", 173, 0.9902, 1.0),
        ("wnba_summary_final_401857143", 396, 0.65, 1.0),
    ] as [(String, Int, Double, Double)])
    func finals(fixture: String, count: Int, first: Double, last: Double) throws {
        let points = try story(fixture).winProbability
        #expect(points.count == count)
        #expect(points.first?.homeWinPercentage == first)
        #expect(points.last?.homeWinPercentage == last)
        #expect(points.map(\.index) == Array(0..<count))
    }

    @Test("Soccer and hockey carry none")
    func none() throws {
        #expect(try story("epl_summary_final_401879301").winProbability.isEmpty)
        #expect(try story("nhl_summary_final_401881922").winProbability.isEmpty)
    }
}

// MARK: - Injuries

@Suite("Game story injuries")
struct GameStoryInjuryTests {
    @Test("NFL: both teams, home first, status and details")
    func nfl() throws {
        let injuries = try story("chiefs_summary_final_401872945").injuries
        #expect(injuries.map(\.teamID) == ["12", "11"])
        #expect(injuries.map(\.homeAway) == ["home", "away"])
        #expect(injuries.map(\.injuries.count) == [5, 5])

        let home = injuries[0]
        #expect(home.name == "Kansas City Chiefs")
        let smith = try #require(home.injuries.first)
        #expect(smith.athleteID == "4361340")
        #expect(smith.name == "Tyreke Smith")
        #expect(smith.position == "DE")
        #expect(smith.status == "Out")
        #expect(smith.injury == "Coach's Decision")
        // "Not Specified" reads as nothing.
        #expect(smith.detail == "")

        let caldwell = try #require(home.injuries.last)
        #expect(caldwell.name == "Jeff Caldwell")
        #expect(caldwell.status == "Injured Reserve")
        #expect(caldwell.injury == "Knee")
        #expect(caldwell.detail == "Soreness")
        #expect(caldwell.side == "Left")
        #expect(caldwell.returnDate == "2027-02-15")

        let away = injuries[1]
        #expect(away.name == "Indianapolis Colts")
        #expect(away.injuries.first?.name == "Darius Slayton")
        #expect(away.injuries.first?.position == "WR")
        #expect(away.injuries.first?.status == "Out")
    }

    @Test("NBA: uneven reports")
    func nba() throws {
        let injuries = try story("nba_summary_final_401811028").injuries
        #expect(injuries.map(\.teamID) == ["1", "5"])
        #expect(injuries.map(\.injuries.count) == [4, 1])
        let veesaar = try #require(injuries[0].injuries.first)
        #expect(veesaar.name == "Henri Veesaar")
        #expect(veesaar.position == "C")
        #expect(veesaar.status == "Out")
        #expect(veesaar.returnDate == "2027-07-01")
        #expect(injuries[1].injuries.first?.name == "Peyton Watson")
        #expect(injuries[1].injuries.first?.status == "Day-To-Day")
    }

    @Test("MLB: statuses as the feed writes them")
    func mlb() throws {
        let injuries = try story("royals_summary_final_401817094").injuries
        #expect(injuries.map(\.teamID) == ["7", "5"])
        #expect(injuries.map(\.injuries.count) == [5, 2])
        #expect(injuries[0].injuries.first?.name == "Steven Cruz")
        #expect(injuries[0].injuries.first?.position == "RP")
        #expect(injuries[0].injuries.first?.status == "Paternity")
        #expect(injuries[1].injuries.first?.name == "Rhys Hoskins")
        #expect(injuries[1].injuries.first?.status == "10-Day-IL")
    }

    @Test("NCAAF and soccer carry none")
    func none() throws {
        #expect(try story("ncaaf_summary_final_401856769").injuries.isEmpty)
        #expect(try story("epl_summary_final_401879301").injuries.isEmpty)
    }
}

// MARK: - Pre-game and empty documents

@Suite("Game story before kick-off")
struct GameStoryPregameTests {
    @Test("Pre-game summaries: injuries only, no timeline or win probability", arguments: [
        "royals_summary_pregame_401817109",
        "chiefs_summary_pregame_401872976",
        "nba_summary_pregame_401902644",
    ])
    func pregame(fixture: String) throws {
        let story = try story(fixture)
        #expect(story.timeline.isEmpty)
        #expect(story.winProbability.isEmpty)
        #expect(story.injuries.count == 2)
        #expect(!story.isEmpty)
    }

    @Test("Royals pre-game: the injury report")
    func royalsPregame() throws {
        let injuries = try story("royals_summary_pregame_401817109").injuries
        #expect(injuries.map(\.teamID) == ["7", "5"])
        #expect(injuries.map(\.injuries.count) == [5, 2])
        #expect(injuries[1].injuries.last?.name == "Colin Holderman")
        #expect(injuries[1].injuries.last?.status == "15-Day-IL")
    }

    @Test("NCAAW pre-game: an empty story")
    func ncaawPregame() throws {
        #expect(try story("ncaaw_summary_pregame_401926040").isEmpty)
    }

    @Test("A document with none of the lists")
    func emptyDocument() {
        #expect(GameStory(summary: JSON.null).isEmpty)
        #expect(GameStory(summary: JSON.null) == .empty)
    }
}

// MARK: - The sheet

@Suite("Game sheet story")
struct GameSheetStoryTests {
    @Test("gameSheet carries the story for every sport")
    func sheet() throws {
        let nfl = LeagueDescriptor.nfl.gameSheet(
            from: try Fixture.json("chiefs_summary_final_401872945"),
            team: followed(.nfl, "12"), followedIsHome: true
        )
        #expect(nfl.story.timeline.count == 13)
        #expect(nfl.story.winProbability.count == 211)

        let epl = LeagueDescriptor.premierLeague.gameSheet(
            from: try Fixture.json("epl_summary_final_401879301"),
            team: followed(LeagueDescriptor.premierLeague.id, "359"), followedIsHome: true
        )
        #expect(epl.story.timeline.count == 5)
    }

    @Test("A timeline athlete resolves to the soccer lineup's player")
    func soccerPlayer() throws {
        let json = try Fixture.json("epl_summary_final_401879301")
        let lineups = try #require(SoccerLineups(summary: json))
        let scorer = try #require(GameStory(summary: json).timeline.first?.athleteIDs.first)
        let player = try #require(GameSheetPlayer(athleteID: scorer, soccerLineups: lineups, hockey: nil))
        #expect(player.id == "231182")
        guard case .soccer = player else {
            Issue.record("expected a soccer player")
            return
        }
    }

    @Test("A timeline athlete resolves to the hockey box score's skater")
    func hockeyPlayer() throws {
        let json = try Fixture.json("nhl_summary_final_401881922")
        let hockey = try #require(HockeyBoxScore(summary: json))
        let scorer = try #require(GameStory(summary: json).timeline.first?.athleteIDs.first)
        let player = try #require(GameSheetPlayer(athleteID: scorer, soccerLineups: nil, hockey: hockey))
        #expect(player.id == "2562602")
        guard case .hockey = player else {
            Issue.record("expected a hockey player")
            return
        }
    }

    @Test("An athlete no table lists opens nothing")
    func unknownPlayer() throws {
        let hockey = try #require(HockeyBoxScore(summary: try Fixture.json("nhl_summary_final_401881922")))
        #expect(GameSheetPlayer(athleteID: "0", soccerLineups: nil, hockey: hockey) == nil)
        #expect(GameSheetPlayer(athleteID: "", soccerLineups: nil, hockey: hockey) == nil)
    }
}

// MARK: - The sheet's timeline (G3, G6) and win-probability marks (G4)

@Suite("Game sheet timeline lines")
struct GameSheetTimelineLineTests {
    private func event(_ id: String) -> TimelineEvent {
        TimelineEvent(
            id: id, period: 1, periodLabel: "", clock: "", teamID: "", homeAway: "",
            kind: .score, text: "", athleteIDs: [], homeScore: nil, awayScore: nil
        )
    }

    @Test("Five events show by default, the latest; all of them once expanded")
    func collapsedTimeline() {
        #expect(GameTimelineSection.collapsedCount == 5)
        let events = (1...11).map { event("\($0)") }
        #expect(GameTimelineSection.visibleEvents(events, showsAll: false).map(\.id) == ["7", "8", "9", "10", "11"])
        #expect(GameTimelineSection.visibleEvents(events, showsAll: true).count == 11)
        // No more than five: nothing to collapse.
        let short = Array(events.prefix(5))
        #expect(GameTimelineSection.visibleEvents(short, showsAll: false).count == 5)
    }

    @Test("Score deltas only where a score can be worth more than one")
    func pointDeltas() {
        #expect(GameTimelineSection.showsPointDeltas(.football))
        #expect(GameTimelineSection.showsPointDeltas(.basketball))
        #expect(GameTimelineSection.showsPointDeltas(.baseball))
        #expect(!GameTimelineSection.showsPointDeltas(.soccer))
        #expect(!GameTimelineSection.showsPointDeltas(.hockey))
    }

    @Test("Soccer minutes take a prime")
    func soccerMinute() {
        #expect(TimelineEvent.soccerMinute("10'") == "10\u{2032}")
        #expect(TimelineEvent.soccerMinute("90'+5'") == "90+5\u{2032}")
        #expect(TimelineEvent.soccerMinute("45'+1'") == "45+1\u{2032}")
        #expect(TimelineEvent.soccerMinute("") == "")
    }

    /// epl_summary_final_401879301: Arsenal (home) 3–0 Coventry City.
    @Test("EPL: one line per goal or card, the away side's score first")
    func eplLines() throws {
        let story = try story("epl_summary_final_401879301")
        let timeline = story.timeline

        let goal = try #require(timeline.first)
        #expect(goal.athleteNames == ["Kai Havertz", "Riccardo Calafiori"])
        #expect(goal.detail == "")
        let first = SoccerEventLine(event: goal, teamAbbreviation: story.abbreviation(teamID: goal.teamID))
        #expect(first.minute == "15\u{2032}")
        #expect(first.glyph == .goal)
        #expect(first.title == "Kai Havertz")
        #expect(first.caption == "Assist Riccardo Calafiori · ARS")
        // Coventry are away, so their score leads, as on the scoreboard.
        #expect(first.score == "0–1")

        let saka = SoccerEventLine(event: timeline[1], teamAbbreviation: "ARS")
        #expect(saka.title == "Bukayo Saka")
        #expect(saka.caption == "ARS")
        #expect(saka.score == "0–2")

        let card = SoccerEventLine(event: timeline[2], teamAbbreviation: story.abbreviation(teamID: timeline[2].teamID))
        #expect(card.minute == "27\u{2032}")
        #expect(card.glyph == .yellowCard)
        #expect(card.title == "Caleb Yirenkyi")
        #expect(card.caption == "Yellow card · COV")
        #expect(card.score == nil)
        // No commentary in the line.
        #expect(!card.accessibilityText.contains("bad foul"))
        #expect(card.accessibilityText == "Yellow card, minute 27, Caleb Yirenkyi, Yellow card · COV")
    }

    /// bundes_summary_final_401884790: Kane's penalty (39') and header (54').
    @Test("Bundesliga: a penalty and a header name how the goal went in")
    func goalDetails() throws {
        let timeline = try story("bundes_summary_final_401884790").timeline
        let penalty = try #require(timeline.first { $0.detail == "Penalty" })
        #expect(penalty.clock == "39'")
        #expect(SoccerEventLine(event: penalty, teamAbbreviation: "MUN").caption == "Penalty · MUN")

        let header = try #require(timeline.first { $0.detail == "Header" })
        #expect(header.clock == "54'")
        let line = SoccerEventLine(event: header, teamAbbreviation: "MUN")
        #expect(line.title == "Harry Kane")
        #expect(line.caption == "Header · assist Michael Olise · MUN")
    }

    @Test("A goal the feed names no one for still reads")
    func unnamedGoal() {
        var goal = event("1")
        goal.clock = "3'"
        goal.homeScore = 0
        goal.awayScore = 1
        let line = SoccerEventLine(event: goal, teamAbbreviation: "")
        #expect(line.title == "Goal")
        #expect(line.caption == "")
        #expect(line.score == "1–0")
    }

    @Test("Other sports' running scores read the away side's first")
    func awayFirstScores() throws {
        // Colts (away) scored first at Arrowhead: 7–0, away then home.
        let first = try #require(try story("chiefs_summary_final_401872945").timeline.first)
        #expect(awayFirstRunningScore(first) == "7–0")
        // A card carries no score.
        #expect(awayFirstRunningScore(event("card")) == nil)
    }
}

// MARK: - The sheet's header and section order

@Suite("Game sheet header")
struct GameSheetHeaderTests {
    @Test("A start time splits into its digits and its day period")
    func kickoffFigure() {
        let twelveHour = GameDetailView.kickoffFigure("8:25 PM")
        #expect(twelveHour.value == "8:25")
        #expect(twelveHour.unit == "PM")
        // The narrow no-break space the system's time formats use.
        let narrow = GameDetailView.kickoffFigure("12:20\u{202F}AM")
        #expect(narrow.value == "12:20")
        #expect(narrow.unit == "AM")
        let twentyFourHour = GameDetailView.kickoffFigure("20:25")
        #expect(twentyFourHour.value == "20:25")
        #expect(twentyFourHour.unit == nil)
        // A locale that writes the day period first.
        let leading = GameDetailView.kickoffFigure("PM 8:25")
        #expect(leading.value == "8:25")
        #expect(leading.unit == "PM")
        let word = GameDetailView.kickoffFigure("TBD")
        #expect(word.value == "TBD")
        #expect(word.unit == nil)
    }

    @Test("The winner is picked out only once the game is over")
    func winner() {
        #expect(GameDetailView.winner(away: "6", home: "22", completed: true) == .home)
        #expect(GameDetailView.winner(away: "30", home: "27", completed: true) == .away)
        #expect(GameDetailView.winner(away: "2", home: "2", completed: true) == nil)
        #expect(GameDetailView.winner(away: "14", home: "7", completed: false) == nil)
        #expect(GameDetailView.winner(away: "", home: "7", completed: true) == nil)
    }

    @Test("The kicker says what the game is part of and where it stands")
    func eyebrow() {
        #expect(GameDetailView.eyebrow(phase: .final, competition: "Week 6", liveStage: nil, finalLabel: "Final") == "Week 6 · Final")
        #expect(GameDetailView.eyebrow(phase: .upcoming, competition: "Week 7", liveStage: nil, finalLabel: "Final") == "Week 7")
        #expect(GameDetailView.eyebrow(phase: .live, competition: "Week 7", liveStage: "2nd Quarter · 14:14", finalLabel: "Final") == "Live · 2nd Quarter · 14:14")
        // No period from the feed: "Live" alone, never an empty part.
        #expect(GameDetailView.eyebrow(phase: .live, competition: "MLS", liveStage: nil, finalLabel: "Final") == "Live")
        #expect(GameDetailView.eyebrow(phase: .postponed, competition: "MLB", liveStage: nil, finalLabel: "Final") == "MLB · Postponed")
        #expect(GameDetailView.eyebrow(phase: .cancelled, competition: "", liveStage: nil, finalLabel: "Final") == "Canceled")
    }

    @Test("A final's label keeps the feed's word for how it ended")
    func finalLabel() {
        #expect(GameDetailView.finalLabel(detail: "Final") == "Final")
        #expect(GameDetailView.finalLabel(detail: "Final/OT") == "Final/OT")
        #expect(GameDetailView.finalLabel(detail: " Final/SO ") == "Final/SO")
        // Soccer's "FT", and a status taken from the schedule feed.
        #expect(GameDetailView.finalLabel(detail: "FT") == "Final")
        #expect(GameDetailView.finalLabel(detail: "") == "Final")
    }

    @Test("The result line names the winner, or the league's word for a level game")
    func resultLine() {
        #expect(GameDetailView.resultLine(awayName: "Chargers", homeName: "Chiefs", away: "6", home: "22", drawLabel: "Tie") == "Chiefs won")
        #expect(GameDetailView.resultLine(awayName: "Colts", homeName: "Chiefs", away: "33", home: "30", drawLabel: "Tie") == "Colts won")
        #expect(GameDetailView.resultLine(awayName: "Austin", homeName: "Sporting", away: "1", home: "1", drawLabel: "Draw") == "Draw")
        #expect(GameDetailView.resultLine(awayName: "Austin", homeName: "Sporting", away: "", home: "1", drawLabel: "Draw") == nil)
        #expect(GameDetailView.resultLine(awayName: "", homeName: "Sporting", away: "2", home: "1", drawLabel: "Draw") == nil)
    }

    @Test("The header's collapse moves in twentieths and stops at its ends")
    func collapseSteps() {
        // 280 pt of header under a 68 pt band: 212 pt of travel.
        #expect(GameDetailView.collapseStep(offset: 0, headerHeight: 280, barHeight: 68) == 0)
        #expect(GameDetailView.collapseStep(offset: -40, headerHeight: 280, barHeight: 68) == 0)
        #expect(GameDetailView.collapseStep(offset: 106, headerHeight: 280, barHeight: 68) == 0.5)
        #expect(GameDetailView.collapseStep(offset: 108, headerHeight: 280, barHeight: 68) == 0.5)
        #expect(GameDetailView.collapseStep(offset: 212, headerHeight: 280, barHeight: 68) == 1)
        #expect(GameDetailView.collapseStep(offset: 900, headerHeight: 280, barHeight: 68) == 1)
        // Before the header has been measured there is nothing to collapse.
        #expect(GameDetailView.collapseStep(offset: 0, headerHeight: 0, barHeight: 68) == 0)
    }
}

@Suite("Game sheet paired accents")
struct GameSheetAccentTests {
    private func pair(
        _ teamFill: String, _ teamAlternate: String,
        _ opponentFill: String?, _ opponentAlternate: String?,
        _ scheme: ColorScheme
    ) -> GameSheetAccents {
        GameSheetAccents(
            teamFill: teamFill, teamAlternate: teamAlternate,
            opponentFill: opponentFill, opponentAlternate: opponentAlternate,
            scheme: scheme
        )
    }

    @Test("Two reds read as one colour; a red and a blue, or a navy and a light blue, do not")
    func tooClose() {
        // The Chiefs' red beside the 49ers', the Cardinals' and the Falcons'.
        #expect(GameSheetAccents.tooClose("E31837", "AA0000"))
        #expect(GameSheetAccents.tooClose("E31837", "A40227"))
        #expect(GameSheetAccents.tooClose("E31837", "A71930"))
        // The Jayhawks' blue beside another royal blue.
        #expect(GameSheetAccents.tooClose("0051BA", "005CA6"))
        // Apart in hue.
        #expect(!GameSheetAccents.tooClose("E31837", "0080C6"))
        #expect(!GameSheetAccents.tooClose("E31837", "00B140"))
        // One family, far apart in lightness.
        #expect(!GameSheetAccents.tooClose("002A5C", "A7C6ED"))
        // A grey beside a vivid colour is its own family; two greys are one.
        #expect(!GameSheetAccents.sameFamily("E31837", "808080"))
        #expect(GameSheetAccents.sameFamily("808080", "8A8A8E"))
        #expect(GameSheetAccents.tooClose("808080", "8A8A8E"))
        #expect(!GameSheetAccents.tooClose("000000", "8A8A8E"))
        // Not colours.
        #expect(!GameSheetAccents.tooClose("", "E31837"))
    }

    @Test("49ers at Chiefs: the followed team keeps its red, the opponent goes neutral")
    func sameColour() {
        // The 49ers' gold is no lighter or darker than the Chiefs' red, so
        // it would differ in hue alone: a grey instead, darker than the
        // red on a light card and lighter on a dark one.
        let light = pair("E31837", "FFB612", "AA0000", "B3995D", .light)
        #expect(light.team == "E31837")
        #expect(light.opponent == "48484A")
        let dark = pair("E31837", "FFB612", "AA0000", "B3995D", .dark)
        #expect(dark.team == TeamColors.accentHex("E31837", alternate: "FFB612", on: TeamColors.darkAccentSurfaceHex))
        #expect(dark.opponent == "C7C7CC")
    }

    @Test("The opponent's alternate colour is taken where it reads on the card and stands apart")
    func alternate() {
        // The Falcons' black on a light card; the Cardinals' white on a dark one.
        #expect(pair("E31837", "FFB612", "A71930", "000000", .light).opponent == "000000")
        #expect(pair("E31837", "FFB612", "A40227", "FFFFFF", .dark).opponent == "FFFFFF")
        // White does not read on a light card: a neutral there.
        #expect(pair("E31837", "FFB612", "A40227", "FFFFFF", .light).opponent == "48484A")
        // Two blues, the opponent's alternate white: grey in light, white in dark.
        #expect(pair("0051BA", "E8000D", "005CA6", "FFFFFF", .light).opponent == "8A8A8E")
        #expect(pair("0051BA", "E8000D", "005CA6", "FFFFFF", .dark).opponent == "FFFFFF")
    }

    @Test("Apart in hue but not in lightness: the opponent keeps its hue, darker or lighter")
    func sameLightness() throws {
        for scheme in [ColorScheme.light, .dark] {
            let surface = GameSheetAccents.surfaceHex(scheme: scheme)
            // The Chargers' blue and Austin's green beside the Chiefs' red.
            for opponentFill in ["0080C6", "00B140"] {
                let accents = pair("E31837", "FFB612", opponentFill, nil, scheme)
                let raw = TeamColors.accentHex(opponentFill, on: surface)
                #expect(accents.opponent != raw)
                #expect(try #require(TeamColors.hueGap(accents.opponent, raw)) < 15)
                #expect(GameSheetAccents.lightnessGap(accents.team, accents.opponent) >= GameSheetAccents.minimumLightnessGap)
            }
        }
        // Darker on a light card, lighter on a dark one: the way that reads.
        let lightBlue = try #require(TeamColors.oklch(hex: pair("E31837", "FFB612", "0080C6", nil, .light).opponent))
        let darkBlue = try #require(TeamColors.oklch(hex: pair("E31837", "FFB612", "0080C6", nil, .dark).opponent))
        #expect(lightBlue.lightness < darkBlue.lightness)
    }

    @Test("A pair already apart is left as it is; no colour at all is a neutral")
    func untouched() {
        // Sporting's navy and Salt Lake's claret.
        let accents = pair("002A5C", "A7C6ED", "A32035", "DAA900", .light)
        #expect(accents.team == "002A5C")
        #expect(accents.opponent == "A32035")
        // The Raiders' black beside the Chiefs' red on a light card.
        #expect(pair("E31837", "FFB612", "000000", "A5ACAF", .light).opponent == "000000")
        #expect(pair("E31837", "FFB612", nil, nil, .light).opponent == "48484A")
        #expect(pair("E31837", "FFB612", "", "", .dark).opponent == "C7C7CC")
        #expect(pair("E31837", "FFB612", "not a colour", nil, .light).opponent == "48484A")
    }

    @Test("Every pair reads on the card and differs in lightness, in both appearances")
    func everyPair() {
        // Reds, blues, navies, greens, golds, a purple, an orange, black, white and a grey.
        let colours = [
            "E31837", "AA0000", "A40227", "BD1C36", "0051BA", "005CA6", "0080C6", "002A5C", "004687", "132448",
            "00B140", "125740", "FFB612", "B3995D", "D3BC8D", "4F2683", "FB4F14", "000000", "FFFFFF", "808080",
        ]
        for scheme in [ColorScheme.light, .dark] {
            let surface = GameSheetAccents.surfaceHex(scheme: scheme)
            for teamFill in colours {
                for opponentFill in colours {
                    let accents = pair(teamFill, "", opponentFill, nil, scheme)
                    let label: Comment = "\(teamFill) v \(opponentFill), \(scheme)"
                    #expect(accents.team == TeamColors.accentHex(teamFill, alternate: "", on: surface), label)
                    #expect(GameSheetAccents.lightnessGap(accents.team, accents.opponent) >= GameSheetAccents.minimumLightnessGap, label)
                    #expect(!GameSheetAccents.tooClose(accents.team, accents.opponent), label)
                    let onCard = TeamColors.contrastRatio(accents.opponent, surface) ?? 0
                    #expect(onCard >= TeamColors.minimumAccentContrast, label)
                }
            }
        }
    }

    @Test("The neutrals read on their cards")
    func neutrals() {
        for scheme in [ColorScheme.light, .dark] {
            let surface = GameSheetAccents.surfaceHex(scheme: scheme)
            for neutral in GameSheetAccents.neutrals(scheme: scheme) {
                #expect((TeamColors.contrastRatio(neutral, surface) ?? 0) >= TeamColors.minimumAccentContrast)
            }
        }
    }
}

@Suite("Game sheet header fade")
struct GameSheetHeaderFadeTests {
    @Test("A line is whole where the first one rests and gone when it touches the buttons")
    func lineOpacity() {
        // The buttons' foot 60 pt down the sheet; the first line rests 16 pt under it.
        #expect(GameDetailView.heroLineOpacity(top: 76, foot: 60) == 1)
        #expect(GameDetailView.heroLineOpacity(top: 300, foot: 60) == 1)
        #expect(GameDetailView.heroLineOpacity(top: 68, foot: 60) == 0.5)
        #expect(GameDetailView.heroLineOpacity(top: 60, foot: 60) == 0)
        // Under the buttons, and scrolled off the top.
        #expect(GameDetailView.heroLineOpacity(top: 30, foot: 60) == 0)
        #expect(GameDetailView.heroLineOpacity(top: -200, foot: 60) == 0)
    }
}

@Suite("Game sheet section order")
struct GameSheetSectionOrderTests {
    @Test("A finished game leads with its figures, then how it went")
    func finalOrder() {
        #expect(GameSheetSection.order(for: .final) == [.linescore, .teamStats, .timeline, .winProbability, .boxScore, .injuries])
    }

    @Test("A game under way leads with how it is going")
    func liveOrder() {
        #expect(GameSheetSection.order(for: .live) == [.linescore, .timeline, .winProbability, .teamStats, .boxScore, .injuries])
    }

    @Test("A game still to come has injuries first")
    func upcomingOrder() {
        #expect(GameSheetSection.order(for: .upcoming).first == .injuries)
    }

    @Test("Every phase lists every section once", arguments: [
        GameSheetPhase.upcoming, .live, .final, .cancelled, .postponed,
    ])
    func complete(phase: GameSheetPhase) {
        let order = GameSheetSection.order(for: phase)
        #expect(order.count == GameSheetSection.allCases.count)
        #expect(Set(order) == Set(GameSheetSection.allCases))
    }
}

@Suite("Game sheet win-probability marks")
struct WinProbabilityMarkTests {
    @Test("Each point carries its play's period, from plays or drives", arguments: [
        ("chiefs_summary_final_401872945", [1, 2, 3, 4, 5], [1, 40, 94, 131, 178]),
        ("nba_summary_final_401811028", [1, 2, 3, 4], [0, 109, 231, 358]),
        ("ncaaf_summary_final_401856769", [1, 2, 3, 4], [1, 42, 95, 132]),
        ("royals_summary_final_401817094", Array(1...9), [0, 10, 22, 29, 35, 41, 50, 57, 68]),
    ] as [(String, [Int], [Int])])
    func periodStarts(fixture: String, periods: [Int], indices: [Int]) throws {
        let starts = try story(fixture).winProbabilityPeriodStarts
        #expect(starts.map(\.period) == periods)
        #expect(starts.map(\.index) == indices)
    }

    @Test("NFL: quarters, then overtime, centred over each stretch")
    func nflMarks() throws {
        let story = try story("chiefs_summary_final_401872945")
        let marks = WinProbabilityMarks(
            starts: story.winProbabilityPeriodStarts,
            pointCount: story.winProbability.count,
            style: .quarters
        )
        #expect(marks.labels == ["Q1", "Q2", "Q3", "Q4", "OT"])
        #expect(marks.boundaries == [40, 94, 131, 178])
        #expect(marks.centers == [20, 67, 112.5, 154.5, 194])
        #expect(marks.label(at: 9) == "")
    }

    @Test("Labels per sport")
    func labels() {
        #expect(WinProbabilityMarks.label(period: 2, style: .halves) == "H2")
        #expect(WinProbabilityMarks.label(period: 3, style: .halves) == "OT")
        #expect(WinProbabilityMarks.label(period: 6, style: .quarters) == "2OT")
        #expect(WinProbabilityMarks.label(period: 7, style: .unnamed) == "7")
        #expect(WinProbabilityMarks.label(period: 3, style: .periods) == "P3")
    }

    @Test("No marks without placed points")
    func empty() {
        let marks = WinProbabilityMarks(starts: [], pointCount: 10, style: .quarters)
        #expect(marks == WinProbabilityMarks(starts: [], pointCount: 0, style: .halves))
        #expect(marks.labels.isEmpty)
        #expect(marks.boundaries.isEmpty)
    }
}
