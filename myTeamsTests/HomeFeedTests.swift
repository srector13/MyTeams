//
//  HomeFeedTests.swift
//  myTeamsTests
//
//  Created by Stephen Rector on 10/6/26.
//  Copyright © 2026 Stephen Rector. All rights reserved.
//

import Foundation
import Testing

@testable import myTeams

/// What Home's sections show (`HomeFeed`, t_0b94af11): worked out from the
/// favorites' seasons, the league scoreboards and the news feeds the app
/// already loads.
@Suite("Home feed")
struct HomeFeedTests {
    /// Tuesday, Oct 6, 2026, 16:00 UTC.
    static let now = Date(timeIntervalSince1970: 1_791_302_400)

    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    private let jayhawks = TeamCatalog.seeded(league: .mensCollegeBasketball, espnID: "2305")!
    private let chiefs = TeamCatalog.seeded(league: .nfl, espnID: "12")!

    private func game(
        id: String,
        start: Date,
        opponent: String = "Raiders",
        opponentID: String = "13",
        completed: Bool = false,
        cancelled: Bool = false,
        win: Bool = false
    ) -> Game {
        Game(
            team: "Chiefs", opponent: opponent, opponentID: opponentID, score: completed ? "24" : "",
            opponentScore: completed ? "17" : "", time: "", date: "Oct 06, 2026", dateAsDate: start,
            opponentLogo: "", channel: "", location: "", gameHome: true, gameID: id, pointer: 0,
            gameWin: win, completed: completed, competitionName: "", cancelled: cancelled,
            postponed: false, gameClock: "", gamePeriod: "", gameHalftime: false
        )
    }

    private func article(_ title: String, hoursAgo: Double) -> News {
        let slug = title.lowercased().replacingOccurrences(of: " ", with: "-")
        return News(
            author: nil,
            title: title,
            articleDescription: nil,
            url: URL(string: "https://www.espn.com/" + slug)!,
            urlToImage: nil,
            publishedAt: Self.now.addingTimeInterval(-hoursAgo * 3600),
            content: nil,
            source: "ESPN"
        )
    }

    // MARK: Upcoming

    @Test("Upcoming groups the games still to start by day, each day in start order")
    func upcomingInStartOrder() {
        let late = HomeGame(team: chiefs, game: game(id: "1", start: Self.now.addingTimeInterval(4 * 3600)))
        let early = HomeGame(team: jayhawks, game: game(id: "2", start: Self.now.addingTimeInterval(3600)))
        let tomorrow = HomeGame(team: chiefs, game: game(id: "3", start: Self.now.addingTimeInterval(26 * 3600)))
        // Under way already: Live Now's, not Upcoming's.
        let started = HomeGame(team: chiefs, game: game(id: "4", start: Self.now.addingTimeInterval(-3600)))

        let days = HomeFeed.upcomingDays([late, tomorrow, started, early], now: Self.now, calendar: Self.calendar)
        #expect(days.map { $0.games.map(\.id) } == [["2", "1"], ["3"]])
        #expect(days.first?.date == Self.calendar.startOfDay(for: Self.now))
        #expect(days.last?.date == Self.calendar.startOfDay(for: Self.now.addingTimeInterval(86_400)))
    }

    @Test("A day without games starts Upcoming at tomorrow, seven days in and eight out")
    func upcomingWindow() {
        let tomorrow = HomeGame(team: chiefs, game: game(id: "3", start: Self.now.addingTimeInterval(26 * 3600)))
        let nextWeek = HomeGame(team: chiefs, game: game(id: "4", start: Self.now.addingTimeInterval(7 * 86_400)))
        let eightDays = HomeGame(team: chiefs, game: game(id: "5", start: Self.now.addingTimeInterval(8 * 86_400)))

        let days = HomeFeed.upcomingDays([eightDays, nextWeek, tomorrow], now: Self.now, calendar: Self.calendar)
        #expect(days.map { $0.games.map(\.id) } == [["3"], ["4"]])
        #expect(days.first?.date == Self.calendar.startOfDay(for: Self.now.addingTimeInterval(86_400)))

        #expect(HomeFeed.upcomingDays([eightDays], now: Self.now, calendar: Self.calendar).isEmpty)
    }

    // MARK: Results

    @Test("Recent Results are the last seven days' finished games, newest first")
    func resultsWindow() {
        let yesterday = HomeGame(team: chiefs, game: game(id: "1", start: Self.now.addingTimeInterval(-20 * 3600), completed: true, win: true))
        let lastNight = HomeGame(team: jayhawks, game: game(id: "2", start: Self.now.addingTimeInterval(-6 * 3600), completed: true))
        let lastWeek = HomeGame(team: chiefs, game: game(id: "3", start: Self.now.addingTimeInterval(-7 * 86_400), completed: true))
        let eightDays = HomeGame(team: chiefs, game: game(id: "6", start: Self.now.addingTimeInterval(-8 * 86_400), completed: true))
        let calledOff = HomeGame(team: chiefs, game: game(id: "4", start: Self.now.addingTimeInterval(-3 * 3600), completed: true, cancelled: true))
        let upcoming = HomeGame(team: chiefs, game: game(id: "5", start: Self.now.addingTimeInterval(3600)))

        let results = HomeFeed.results([yesterday, eightDays, lastWeek, calledOff, upcoming, lastNight], now: Self.now)
        #expect(results.map(\.id) == ["2", "1", "3"])
    }

    // MARK: Merging

    @Test("Two favorites playing each other are one game, the first favorite's")
    func sharedGameOnce() {
        let start = Self.now.addingTimeInterval(3600)
        let seasons = [
            chiefs.id: [game(id: "9", start: start)],
            jayhawks.id: [game(id: "9", start: start), game(id: "10", start: start)],
        ]
        let games = HomeFeed.games(teams: [chiefs, jayhawks], seasons: seasons)
        #expect(games.map(\.id) == ["9", "10"])
        #expect(games.first?.team == chiefs)
    }

    @Test("The news feed is every story across the favorites, dealt in turn, each once")
    func headlinesMerged() {
        let shared = article("Shared story", hoursAgo: 1)
        let articles = [
            chiefs.id: [shared, article("Chiefs two", hoursAgo: 5), article("Chiefs three", hoursAgo: 9)],
            jayhawks.id: [article("Kansas one", hoursAgo: 2), shared, article("Kansas three", hoursAgo: 3), article("Kansas four", hoursAgo: 30)],
        ]
        let headlines = HomeFeed.headlines(teams: [chiefs, jayhawks], articles: articles)
        // A round each: the shared story is the Chiefs' (first to list
        // it), each round newest first. Uncapped: the day-old "Kansas
        // four" is in too.
        #expect(headlines.map(\.article.title) == ["Shared story", "Kansas one", "Kansas three", "Chiefs two", "Chiefs three", "Kansas four"])
        #expect(headlines.first?.team == chiefs)
    }

    @Test("One busy feed doesn't fill the top of the news: the favorites take turns")
    func headlinesRoundRobin() {
        let articles = [
            // Out of order in the feed: each favorite's own stories still go
            // newest first.
            chiefs.id: [
                article("Chiefs two", hoursAgo: 2), article("Chiefs one", hoursAgo: 1),
                article("Chiefs three", hoursAgo: 3), article("Chiefs four", hoursAgo: 4),
            ],
            jayhawks.id: [article("Kansas one", hoursAgo: 10), article("Kansas two", hoursAgo: 20)],
        ]
        let headlines = HomeFeed.headlines(teams: [chiefs, jayhawks], articles: articles)
        #expect(headlines.map(\.article.title) == [
            "Chiefs one", "Kansas one",
            "Chiefs two", "Kansas two",
            "Chiefs three",
            "Chiefs four",
        ])
    }

    @Test("A round's stories at the same moment go in favorites order")
    func headlinesTieInFavoritesOrder() {
        let articles = [
            chiefs.id: [article("Chiefs one", hoursAgo: 1)],
            jayhawks.id: [article("Kansas one", hoursAgo: 1)],
        ]
        #expect(HomeFeed.headlines(teams: [jayhawks, chiefs], articles: articles).map(\.article.title) == ["Kansas one", "Chiefs one"])
        #expect(HomeFeed.headlines(teams: [chiefs, jayhawks], articles: articles).map(\.article.title) == ["Chiefs one", "Kansas one"])
    }

    @Test("Home's news shows five fresh stories in turn; older ones wait in More News")
    func homeNewsSelection() {
        let articles = [
            chiefs.id: [
                article("Chiefs one", hoursAgo: 1), article("Chiefs two", hoursAgo: 5),
                article("Chiefs three", hoursAgo: 30), article("Chiefs four", hoursAgo: 40),
                article("Chiefs old", hoursAgo: 80),
            ],
            jayhawks.id: [
                article("Kansas one", hoursAgo: 2), article("Kansas old", hoursAgo: 100),
                article("Kansas older", hoursAgo: 200),
            ],
        ]
        let feed = HomeFeed.headlines(teams: [chiefs, jayhawks], articles: articles)
        let news = HomeFeed.homeNews(feed, now: Self.now)

        // In turn across the favorites, the 100-hour-old Kansas story
        // skipped though it's dealt in the second round.
        #expect(news.shown.map(\.article.title) == ["Chiefs one", "Kansas one", "Chiefs two", "Chiefs three", "Chiefs four"])
        // Everything else, older stories included, in the feed's order.
        #expect(news.more.map(\.article.title) == ["Kansas old", "Kansas older", "Chiefs old"])
        #expect(news.holdsOlderStories)
        #expect(news.shown.count + news.more.count == feed.count)
    }

    @Test("Home's news shows nothing stale: a quiet week leaves every story in More News")
    func homeNewsAllOld() {
        let articles = [chiefs.id: [article("Chiefs old", hoursAgo: 73), article("Chiefs older", hoursAgo: 96)]]
        let news = HomeFeed.homeNews(HomeFeed.headlines(teams: [chiefs], articles: articles), now: Self.now)
        #expect(news.shown.isEmpty)
        #expect(news.more.map(\.article.title) == ["Chiefs old", "Chiefs older"])
        #expect(news.holdsOlderStories)

        // Three days to the hour is still fresh; fewer than five fresh
        // stories leave More News empty.
        let fresh = [chiefs.id: [article("Chiefs one", hoursAgo: 1), article("Chiefs edge", hoursAgo: 72)]]
        let few = HomeFeed.homeNews(HomeFeed.headlines(teams: [chiefs], articles: fresh), now: Self.now)
        #expect(few.shown.map(\.article.title) == ["Chiefs one", "Chiefs edge"])
        #expect(few.more.isEmpty)
        #expect(!few.holdsOlderStories)
    }

    // MARK: This Week

    @Test("This Week lists the games from today through seven days on, soonest first")
    func agenda() {
        let today = Self.calendar.startOfDay(for: Self.now)
        let played = HomeGame(team: jayhawks, game: game(id: "1", start: Self.now.addingTimeInterval(-3 * 3600), completed: true))
        let tonight = HomeGame(team: chiefs, game: game(id: "2", start: Self.now.addingTimeInterval(4 * 3600)))
        let yesterday = HomeGame(team: chiefs, game: game(id: "3", start: today.addingTimeInterval(-3600), completed: true))
        let sevenOn = HomeGame(team: chiefs, game: game(id: "4", start: today.addingTimeInterval(7 * 86_400 + 23 * 3600)))
        let eightOn = HomeGame(team: chiefs, game: game(id: "5", start: today.addingTimeInterval(8 * 86_400)))
        var undatedGame = game(id: "6", start: Self.now)
        undatedGame.date = ""
        let undated = HomeGame(team: chiefs, game: undatedGame)

        let rows = HomeFeed.agenda(
            [sevenOn, tonight, eightOn, undated, yesterday, played], now: Self.now, calendar: Self.calendar
        )
        // Today's result with the games to come; yesterday's and the
        // eighth day's are past its ends.
        #expect(rows.map(\.id) == ["1", "2", "4"])
        #expect(HomeFeed.agenda([yesterday, eightOn], now: Self.now, calendar: Self.calendar).isEmpty)
    }

    @Test("A row of This Week reads as the game stands: to come, under way, or played")
    func agendaRows() {
        func row(_ game: Game, liveScore: LiveGameScore? = nil) -> HomeAgendaRowContent {
            HomeFeed.agendaRow(
                for: HomeGame(team: chiefs, game: game), liveScore: liveScore, now: Self.now, calendar: Self.calendar
            )
        }

        // To come: the favorite picked out, the time over the channel.
        var next = game(id: "1", start: Self.now.addingTimeInterval(26 * 3600), opponent: "Chargers")
        next.channel = "CBS"
        let upcoming = row(next)
        #expect(upcoming.kind == .upcoming)
        #expect(upcoming.kind.identifierPrefix == "home.upcoming.")
        #expect(upcoming.favoriteIsHome)
        #expect(upcoming.favoriteScore == nil)
        #expect(upcoming.opponentScore == nil)
        #expect(upcoming.favoriteEmphasized)
        #expect(!upcoming.opponentEmphasized)
        #expect(upcoming.status == GameCardContent.timeLabel(of: next.dateAsDate, calendar: Self.calendar))
        #expect(upcoming.statusDetail == "CBS")
        #expect(upcoming.outcome == nil)
        // No channel named: the league instead.
        next.channel = "TBD"
        #expect(row(next).statusDetail == "NFL")

        // Under way: the scores, the side ahead picked out, both level.
        let started = game(id: "2", start: Self.now.addingTimeInterval(-3600))
        let behind = row(started, liveScore: LiveGameScore(score: 10, opponentScore: 14))
        #expect(behind.kind == .live)
        #expect(behind.kind.identifierPrefix == "home.live.")
        #expect(behind.status == "Live")
        #expect(behind.favoriteScore == "10")
        #expect(behind.opponentScore == "14")
        #expect(!behind.favoriteEmphasized)
        #expect(behind.opponentEmphasized)
        let level = row(started, liveScore: LiveGameScore(score: 7, opponentScore: 7))
        #expect(level.favoriteEmphasized)
        #expect(level.opponentEmphasized)

        // Played: the winner picked out, the result lettered, the league.
        let won = row(game(id: "3", start: Self.now.addingTimeInterval(-5 * 3600), completed: true, win: true))
        #expect(won.kind == .result)
        #expect(won.kind.identifierPrefix == "home.result.")
        #expect(won.status == "Final")
        #expect(won.statusDetail == "NFL")
        #expect(won.outcome == .win)
        #expect(won.favoriteScore == "24")
        #expect(won.opponentScore == "17")
        #expect(won.favoriteEmphasized)
        #expect(!won.opponentEmphasized)
        let lost = row(game(id: "4", start: Self.now.addingTimeInterval(-5 * 3600), completed: true))
        #expect(lost.outcome == .loss)
        #expect(!lost.favoriteEmphasized)
        #expect(lost.opponentEmphasized)

        // Called off: it says so, with no score.
        let calledOff = row(game(id: "5", start: Self.now.addingTimeInterval(3600), cancelled: true))
        #expect(calledOff.kind == .upcoming)
        #expect(calledOff.status == "Cancelled")
        #expect(calledOff.favoriteScore == nil)
    }

    // MARK: Hero

    /// A favorite's game under way, as its league's board reads it.
    private func liveGame(
        _ id: String, team: TeamRef, home: Int, away: Int, favoriteIsHome: Bool, scheduled: Game?
    ) -> HomeLiveGame {
        HomeLiveGame(
            team: team,
            info: GameActivityInfo(
                gameID: id, teamID: team.espnID, league: team.league.path,
                homeName: "Home", awayName: "Away", matchup: "Away at Home", kickoff: nil
            ),
            state: GameActivityState(
                homeScore: home, awayScore: away, period: 2, clock: "14:14", phase: .live, periodLabel: "2nd Quarter"
            ),
            favoriteIsHome: favoriteIsHome,
            game: scheduled
        )
    }

    /// A page of the hero for `team`, from its season as the model builds
    /// one.
    private func heroEntry(_ team: TeamRef, season: [Game], live: HomeLiveGame? = nil) -> HomeHeroEntry {
        HomeHeroEntry(
            team: team,
            featured: HomeFeed.heroGame(for: team, season: season, live: live, now: Self.now),
            summary: HomeFeed.teamSummary(
                team: team, games: season, live: live, standings: nil, pollRanks: .empty, now: Self.now
            )
        )
    }

    @Test("A team's page leads with its next game or its latest result, whichever is nearer")
    func heroGame() {
        let soon = game(id: "1", start: Self.now.addingTimeInterval(3 * 3600))
        let later = game(id: "2", start: Self.now.addingTimeInterval(2 * 86_400))
        let lastNight = game(id: "3", start: Self.now.addingTimeInterval(-10 * 3600), completed: true, win: true)
        let lastWeek = game(id: "4", start: Self.now.addingTimeInterval(-3 * 86_400), completed: true)
        let calledOff = game(id: "5", start: Self.now.addingTimeInterval(3600), cancelled: true)

        // The soonest game to come, one called off passed over.
        let next = HomeFeed.heroGame(for: chiefs, season: [later, calledOff, soon, lastWeek], live: nil, now: Self.now)
        #expect(next?.id == "1")
        #expect(next?.phase == .upcoming)

        // Ten hours after a result, the next game two days off: the result.
        let result = HomeFeed.heroGame(for: chiefs, season: [later, lastNight], live: nil, now: Self.now)
        #expect(result?.id == "3")
        #expect(result?.phase == .final)

        // The next game three hours off: nearer than the result is old.
        let nearer = HomeFeed.heroGame(for: chiefs, season: [soon, lastNight], live: nil, now: Self.now)
        #expect(nearer?.id == "1")

        // A result more than a day old leads nothing.
        #expect(HomeFeed.heroGame(for: chiefs, season: [lastWeek], live: nil, now: Self.now) == nil)

        // A game under way leads whatever else there is.
        let scheduled = game(id: "6", start: Self.now.addingTimeInterval(-3600))
        let live = liveGame("6", team: chiefs, home: 7, away: 3, favoriteIsHome: true, scheduled: scheduled)
        let underWay = HomeFeed.heroGame(for: chiefs, season: [soon, scheduled, lastNight], live: live, now: Self.now)
        #expect(underWay?.id == "6")
        #expect(underWay?.phase == .live)
        #expect(underWay?.favoriteIsHome == true)
    }

    @Test("Two favorites in one live game each read it from their own side")
    func sharedLiveGame() {
        let scheduled = game(id: "77", start: Self.now.addingTimeInterval(-3600))
        let live = [liveGame("77", team: chiefs, home: 21, away: 17, favoriteIsHome: true, scheduled: scheduled)]

        #expect(HomeFeed.liveGame(for: chiefs, season: [scheduled], in: live)?.favoriteIsHome == true)
        let other = HomeFeed.liveGame(for: jayhawks, season: [scheduled], in: live)
        #expect(other?.team == jayhawks)
        #expect(other?.favoriteIsHome == false)
        #expect(other?.game == scheduled)
        #expect(HomeFeed.liveGame(for: jayhawks, season: [], in: live) == nil)
    }

    @Test("The hero's pages go live first, then the soonest game, then the latest result, then the rest as followed")
    func heroOrder() throws {
        let royals = try #require(TeamCatalog.seeded(league: .mlb, espnID: "7"))
        let sporting = try #require(TeamCatalog.seeded(league: .mls, espnID: "186"))
        let teams = [jayhawks, chiefs, royals, sporting]

        func entries(_ seasons: [TeamRef.ID: [Game]], live: [HomeLiveGame]) -> [HomeHeroEntry] {
            let summaries = teams.map { team in
                HomeFeed.teamSummary(
                    team: team,
                    games: seasons[team.id],
                    live: HomeFeed.liveGame(for: team, season: seasons[team.id] ?? [], in: live),
                    standings: nil,
                    pollRanks: .empty,
                    now: Self.now
                )
            }
            return HomeFeed.heroEntries(summaries: summaries, seasons: seasons, live: live, now: Self.now)
        }

        var seasons: [TeamRef.ID: [Game]] = [
            jayhawks.id: [],
            chiefs.id: [game(id: "next", start: Self.now.addingTimeInterval(20 * 3600))],
            royals.id: [game(id: "old", start: Self.now.addingTimeInterval(-40 * 86_400), completed: true)],
            sporting.id: [game(id: "final", start: Self.now.addingTimeInterval(-2 * 3600), completed: true)],
        ]
        let quiet = entries(seasons, live: [])
        #expect(quiet.map(\.team) == [chiefs, sporting, jayhawks, royals])
        #expect(quiet.map(\.kind) == [.upcoming, .final, .idle, .idle])

        // The Royals' game starts: they lead, the others keep their order.
        let scheduled = game(id: "live", start: Self.now.addingTimeInterval(-3600))
        seasons[royals.id] = [scheduled]
        let live = [liveGame("live", team: royals, home: 2, away: 1, favoriteIsHome: true, scheduled: scheduled)]
        let busy = entries(seasons, live: live)
        #expect(busy.map(\.team) == [royals, chiefs, sporting, jayhawks])
        #expect(busy.first?.kind == .live)

        // Two games to come: the sooner first, whichever was followed first.
        seasons[jayhawks.id] = [game(id: "sooner", start: Self.now.addingTimeInterval(2 * 3600))]
        #expect(entries(seasons, live: []).map(\.team).prefix(2) == [jayhawks, chiefs])
    }

    @Test("A chip says its team's state in two short lines, and in words to VoiceOver")
    func chipText() {
        func chip(_ entry: HomeHeroEntry) -> HomeHeroChipText {
            HomeFeed.chipText(for: entry, now: Self.now, calendar: Self.calendar)
        }

        // To come: the day over the time.
        let next = game(id: "1", start: Self.now.addingTimeInterval(26 * 3600))
        let nextTime = GameCardContent.timeLabel(of: next.dateAsDate, calendar: Self.calendar)
        let upcoming = chip(heroEntry(chiefs, season: [next]))
        #expect(upcoming.title == "Tomorrow")
        #expect(upcoming.subtitle == nextTime)
        #expect(upcoming.spoken == "Chiefs, Tomorrow \(nextTime)")

        // Inside the hour: the countdown, the time beneath.
        let soon = game(id: "2", start: Self.now.addingTimeInterval(25 * 60))
        let imminent = chip(heroEntry(chiefs, season: [soon]))
        #expect(imminent.title == "In 25 min")
        #expect(imminent.subtitle == GameCardContent.timeLabel(of: soon.dateAsDate, calendar: Self.calendar))

        // Played: the result, the favorite's score first.
        let lost = chip(heroEntry(chiefs, season: [game(id: "3", start: Self.now.addingTimeInterval(-3 * 3600), completed: true)]))
        #expect(lost.title == "L 24–17")
        #expect(lost.subtitle == "Final")
        #expect(lost.spoken == "Chiefs, final, lost 24 to 17")

        // Under way: the score, the favorite's first, over the clock.
        let scheduled = game(id: "4", start: Self.now.addingTimeInterval(-3600))
        let live = liveGame("4", team: chiefs, home: 21, away: 17, favoriteIsHome: false, scheduled: scheduled)
        let underWay = chip(heroEntry(chiefs, season: [scheduled], live: live))
        #expect(underWay.title == "17–21")
        #expect(underWay.subtitle == "Live 14:14")
        #expect(underWay.spoken == "Chiefs, live, 17 to 21, 2nd Quarter · 14:14")

        // No game: the team's short code over its season's state.
        let idle = chip(heroEntry(jayhawks, season: []))
        #expect(idle.title == "KU")
        #expect(idle.subtitle == "Preseason")
        #expect(idle.spoken == "Jayhawks, Preseason")
    }

    @Test("The hero's kicker names the phase and what the game is part of; the line beneath, when and where")
    func heroWords() {
        var next = game(id: "1", start: Self.now.addingTimeInterval(26 * 3600))
        next.weekText = "Week 7"
        next.channel = "NBC"
        next.location = "Lumen Field"
        let upcoming = heroEntry(chiefs, season: [next])
        #expect(HomeFeed.heroEyebrow(for: upcoming) == "Next up · NFL Week 7")
        let start = GameCardContent.cardStartLabel(for: next.dateAsDate, now: Self.now, calendar: Self.calendar)
        #expect(upcoming.featured.flatMap { HomeFeed.heroMeta(for: $0, now: Self.now, calendar: Self.calendar) }
            == "\(start) · NBC · Lumen Field")

        var played = game(id: "2", start: Self.now.addingTimeInterval(-3 * 3600), completed: true, win: true)
        played.location = "Arrowhead Stadium"
        let final = heroEntry(chiefs, season: [played])
        #expect(HomeFeed.heroEyebrow(for: final) == "Final · NFL")
        #expect(final.featured.flatMap { HomeFeed.heroMeta(for: $0, now: Self.now, calendar: Self.calendar) }
            == "Today · Arrowhead Stadium")
        #expect(HomeFeed.relativeDay(of: Self.now.addingTimeInterval(-20 * 3600), now: Self.now, calendar: Self.calendar) == "Yesterday")

        let scheduled = game(id: "3", start: Self.now.addingTimeInterval(-3600))
        let live = liveGame("3", team: chiefs, home: 21, away: 17, favoriteIsHome: true, scheduled: scheduled)
        let underWay = heroEntry(chiefs, season: [scheduled], live: live)
        #expect(HomeFeed.heroEyebrow(for: underWay) == "Live · 2nd Quarter · 14:14")
        // One label for VoiceOver: the kicker, then the matchup away first.
        #expect(HomeFeed.heroSpokenLabel(for: underWay, now: Self.now, calendar: Self.calendar)
            == "Live, 2nd Quarter, 14:14. Raiders 17, Chiefs 21")

        let idle = heroEntry(jayhawks, season: [])
        #expect(HomeFeed.heroEyebrow(for: idle) == "Preseason · NCAAM")
        #expect(HomeFeed.idleSentence(for: idle.summary) == "No games on the schedule yet.")
        #expect(HomeFeed.heroSpokenLabel(for: idle, now: Self.now, calendar: Self.calendar)
            == "Preseason, NCAAM. Jayhawks. No games on the schedule yet.")
    }

    @Test("The countdown shows two figures at most: days and hours, hours and minutes, or minutes alone")
    func countdown() {
        let hours = Self.now.addingTimeInterval(2 * 3600 + 5 * 60 + 30)
        #expect(HomeFeed.countdown(to: hours, from: Self.now).map(\.value) == [2, 5])
        #expect(HomeFeed.countdown(to: hours, from: Self.now).map(\.short) == ["hrs", "min"])
        #expect(HomeFeed.compactCountdown(to: hours, from: Self.now) == "2h 5m")
        #expect(HomeFeed.spokenCountdown(to: hours, from: Self.now) == "Starts in 2 hours, 5 minutes")

        let days = Self.now.addingTimeInterval(86_400 + 4 * 3600 + 12 * 60)
        #expect(HomeFeed.countdown(to: days, from: Self.now).map(\.short) == ["day", "hrs"])
        #expect(HomeFeed.compactCountdown(to: days, from: Self.now) == "1d 4h")

        // Inside the hour: minutes alone, rounded up, never none.
        #expect(HomeFeed.compactCountdown(to: Self.now.addingTimeInterval(24 * 60 + 1), from: Self.now) == "25m")
        #expect(HomeFeed.compactCountdown(to: Self.now.addingTimeInterval(20), from: Self.now) == "1m")
        #expect(HomeFeed.spokenCountdown(to: Self.now.addingTimeInterval(60), from: Self.now) == "Starts in 1 minute")

        // Reached.
        #expect(HomeFeed.countdown(to: Self.now, from: Self.now).isEmpty)
        #expect(HomeFeed.compactCountdown(to: Self.now.addingTimeInterval(-60), from: Self.now) == "Now")
        #expect(HomeFeed.spokenCountdown(to: Self.now, from: Self.now) == "Starting")
    }

    // MARK: My Teams

    @Test("A team's card says its next game, else its last result, else the season's state")
    func teamSummaryStatus() {
        let won = game(id: "1", start: Self.now.addingTimeInterval(-2 * 86_400), completed: true, win: true)
        let next = game(id: "2", start: Self.now.addingTimeInterval(26 * 3600), opponent: "Chargers")

        let midSeason = HomeFeed.teamSummary(team: chiefs, games: [won, next], live: nil, standings: nil, pollRanks: .empty, now: Self.now)
        guard case .next(let line) = midSeason.status else {
            Issue.record("Expected the next game, got \(midSeason.status)")
            return
        }
        #expect(line.hasPrefix("Next vs Chargers · "))
        #expect(midSeason.header.record == "1-0")
        #expect(midSeason.header.form == [.win])

        let over = HomeFeed.teamSummary(team: chiefs, games: [won], live: nil, standings: nil, pollRanks: .empty, now: Self.now)
        #expect(over.status == .last("Last W 24–17 vs Raiders"))

        let longOver = HomeFeed.teamSummary(
            team: chiefs, games: [won], live: nil, standings: nil, pollRanks: .empty,
            now: Self.now.addingTimeInterval(30 * 86_400)
        )
        #expect(longOver.status == .seasonOver)

        #expect(HomeFeed.teamSummary(team: chiefs, games: [], live: nil, standings: nil, pollRanks: .empty, now: Self.now).status == .preseason)
        #expect(HomeFeed.teamSummary(team: chiefs, games: nil, live: nil, standings: nil, pollRanks: .empty, now: Self.now).status == .loading)
    }

    @Test("A team's status shows once: with no record the header says it and the foot says what's next")
    func teamSummaryStatusOnce() {
        let preseason = HomeFeed.teamSummary(team: jayhawks, games: [], live: nil, standings: nil, pollRanks: .empty, now: Self.now)
        #expect(preseason.header.record == nil)
        #expect(preseason.headerStatusText == "Preseason")
        #expect(preseason.footText == HomeTeamSummary.nothingScheduledText)
        #expect(preseason.footText != preseason.headerStatusText)

        // With a record in the header, the foot keeps the season's state.
        let won = game(id: "1", start: Self.now.addingTimeInterval(-2 * 86_400), completed: true, win: true)
        let next = game(id: "2", start: Self.now.addingTimeInterval(26 * 3600), opponent: "Chargers")
        let midSeason = HomeFeed.teamSummary(team: chiefs, games: [won, next], live: nil, standings: nil, pollRanks: .empty, now: Self.now)
        #expect(midSeason.footText == midSeason.status.text)
        #expect(midSeason.footText.hasPrefix("Next vs Chargers"))
    }

    @Test("A tile's line under its figure is the poll rank and the place, the rank said once")
    func standingLine() {
        func summary(pollRank: Int?, standing: String?) -> HomeTeamSummary {
            HomeTeamSummary(
                team: jayhawks,
                header: TeamHeaderSummary(standing: standing),
                pollRank: pollRank,
                status: .preseason
            )
        }
        #expect(summary(pollRank: 17, standing: "3rd in Big 12").standingLine == "No. 17 · 3rd in Big 12")
        #expect(summary(pollRank: nil, standing: "1st in AFC").standingLine == "1st in AFC")
        #expect(summary(pollRank: 17, standing: nil).standingLine == "No. 17")
        // A poll's own standing already says the rank.
        #expect(summary(pollRank: 5, standing: "No. 5 in AP Top 25").standingLine == "No. 5 in AP Top 25")
        #expect(summary(pollRank: nil, standing: nil).standingLine == nil)
    }

    // MARK: Standings

    private func entry(_ id: String, rank: Int) -> StandingsEntry {
        StandingsEntry(
            teamID: id, name: "Team \(id)", shortName: "T\(id)", abbreviation: "T\(id)", logoURL: nil,
            record: Record(wins: 10 - rank, losses: rank, format: .winLoss),
            rank: rank, gamesBehind: "", conferenceRecord: "", goalDifference: "", streak: "W1",
            note: "", noteColorHex: "", clincher: ""
        )
    }

    @Test("A team's standings slice is its row and the rows either side, clamped at the ends")
    func standingsSlice() {
        let rows = ["1", "2", "3", "12", "5"].enumerated().map { entry($1, rank: $0 + 1) }
        let standings = Standings(
            kind: .records,
            seasonDisplayName: "2026",
            groups: [StandingsGroup(id: "afc-west", name: "AFC West", abbreviation: "AFCW", entries: rows)]
        )

        let middle = HomeFeed.standingsSlice(team: chiefs, standings: standings)
        #expect(middle?.rows.map(\.entry.teamID) == ["3", "12", "5"])
        #expect(middle?.rows.map(\.isFollowed) == [false, true, false])
        #expect(middle?.title == "AFC West")

        let leader = Standings(
            kind: .records,
            seasonDisplayName: "2026",
            groups: [StandingsGroup(id: "afc-west", name: "AFC West", abbreviation: "AFCW", entries: [entry("12", rank: 1)] + rows.prefix(3))]
        )
        #expect(HomeFeed.standingsSlice(team: chiefs, standings: leader)?.rows.map(\.entry.teamID) == ["12", "1", "2"])

        #expect(HomeFeed.standingsSlice(team: jayhawks, standings: standings) == nil)
    }

    // MARK: Layout

    @Test("Home's layout reads leniently: unknown values dropped, missing sections added")
    func sectionLayout() {
        #expect(HomeSectionLayout(storage: "") == .standard)
        #expect(HomeSectionLayout(storage: HomeSectionLayout.standard.storage) == .standard)

        // A section the string names stays as it says, shown or hidden; one
        // it doesn't goes in after the one it follows by default.
        let custom = HomeSectionLayout(storage: "news,standings,bogus,week")
        #expect(custom.order == [.news, .standings, .week, .myTeams, .leagues, .performers])
        #expect(custom.hidden.isEmpty)
        #expect(HomeSectionLayout(storage: custom.storage) == custom)

        // The standings, unnamed, go in hidden: they are off by default.
        let unnamed = HomeSectionLayout(storage: "news,-week")
        #expect(unnamed.order == [.news, .standings, .week, .myTeams, .leagues, .performers])
        #expect(unnamed.hidden == [.week, .standings])
        #expect(unnamed.visible == [.news, .myTeams, .leagues, .performers])

        let moved = HomeSectionLayout.standard.moving(fromOffsets: IndexSet(integer: 4), toOffset: 0)
        #expect(moved.order.first == .news)
        #expect(HomeSectionLayout.standard.setting(.news, shown: false).visible.contains(.news) == false)
        #expect(HomeSectionLayout.standard.setting(.standings, shown: true).visible.last == .standings)
    }

    @Test("Home leads with This Week by default, the standings held back until switched on")
    func defaultLayout() {
        #expect(HomeSectionLayout.standard.order == [.week, .myTeams, .leagues, .performers, .news, .standings])
        #expect(HomeSectionLayout.standard.visible == [.week, .myTeams, .leagues, .performers, .news])
        #expect(HomeSectionLayout.standard.storage == "week,myTeams,leagues,performers,news,-standings")
        // On an iPad: the week and the teams beside the leagues and the
        // leaders, the news under both.
        #expect(HomeSectionKind.week.regularColumn == .leading)
        #expect(HomeSectionKind.myTeams.regularColumn == .leading)
        #expect(HomeSectionKind.leagues.regularColumn == .trailing)
        #expect(HomeSectionKind.performers.regularColumn == .trailing)
        #expect(HomeSectionKind.news.regularColumn == .fullWidth)
        #expect(HomeSectionKind.leagues.title == "Around Your Leagues")
    }

    @Test("A layout saved under the old default becomes the new one; any other keeps its order, the standings hidden")
    func layoutMigration() {
        // Never changed, or changed back: the new default.
        #expect(HomeSectionLayout.migratedFromLegacy(storage: "") == "")
        #expect(HomeSectionLayout.migratedFromLegacy(storage: "myTeams,week,leagues,standings,performers,news") == "")
        // The old default from before Around Your Leagues existed.
        #expect(HomeSectionLayout.migratedFromLegacy(storage: "myTeams,week,standings,performers,news") == "")

        // The reader's own order is kept, with the standings hidden.
        #expect(HomeSectionLayout.migratedFromLegacy(storage: "week,myTeams,leagues,standings,performers,news")
            == "week,myTeams,leagues,-standings,performers,news")
        // So is what they had hidden.
        #expect(HomeSectionLayout.migratedFromLegacy(storage: "myTeams,week,leagues,standings,performers,-news")
            == "myTeams,week,leagues,-standings,performers,-news")
        // What an old string didn't name goes in where it read then.
        let partial = HomeSectionLayout(storage: HomeSectionLayout.migratedFromLegacy(storage: "news,-standings,bogus,week"))
        #expect(partial.order == [.news, .standings, .performers, .week, .leagues, .myTeams])
        #expect(partial.hidden == [.standings])
    }

    @Test("A stored layout is migrated once, so standings switched back on stay on")
    func storedLayoutMigratesOnce() throws {
        let suite = "HomeSectionLayoutTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let reordered = "week,myTeams,leagues,standings,performers,news"

        defaults.set(reordered, forKey: HomeSectionLayout.storageKey)
        HomeSectionLayout.migrateStoredLayoutIfNeeded(defaults: defaults)
        #expect(defaults.string(forKey: HomeSectionLayout.storageKey) == "week,myTeams,leagues,-standings,performers,news")
        #expect(defaults.integer(forKey: HomeSectionLayout.versionKey) == HomeSectionLayout.currentVersion)

        // The reader switches the standings back on: left alone from now on.
        defaults.set(reordered, forKey: HomeSectionLayout.storageKey)
        HomeSectionLayout.migrateStoredLayoutIfNeeded(defaults: defaults)
        #expect(defaults.string(forKey: HomeSectionLayout.storageKey) == reordered)

        // A fresh install stores nothing but the version.
        let freshSuite = "HomeSectionLayoutTests.\(UUID().uuidString)"
        let fresh = try #require(UserDefaults(suiteName: freshSuite))
        defer { fresh.removePersistentDomain(forName: freshSuite) }
        HomeSectionLayout.migrateStoredLayoutIfNeeded(defaults: fresh)
        #expect(fresh.string(forKey: HomeSectionLayout.storageKey) == nil)
        #expect(fresh.integer(forKey: HomeSectionLayout.versionKey) == HomeSectionLayout.currentVersion)
    }

    @Test("With no game live, upcoming or recent, Home is the news feed alone")
    func feedWithoutGames() {
        // A season wholly out of both windows, and no board under way.
        let seasons = [
            chiefs.id: [
                game(id: "1", start: Self.now.addingTimeInterval(-30 * 86_400), completed: true),
                game(id: "2", start: Self.now.addingTimeInterval(30 * 86_400)),
            ],
        ]
        let games = HomeFeed.games(teams: [chiefs, jayhawks], seasons: seasons)

        #expect(HomeFeed.liveGames(teams: [chiefs, jayhawks], boards: [:], seasons: seasons).isEmpty)
        #expect(HomeFeed.upcomingDays(games, now: Self.now, calendar: Self.calendar).isEmpty)
        #expect(HomeFeed.results(games, now: Self.now).isEmpty)

        let articles = [chiefs.id: [article("Chiefs one", hoursAgo: 1)], jayhawks.id: [article("Kansas one", hoursAgo: 2)]]
        let feed = HomeFeed.headlines(teams: [chiefs, jayhawks], articles: articles)
        #expect(feed.map(\.article.title) == ["Chiefs one", "Kansas one"])
    }

    // MARK: Live

    @Test("Live Now is the favorites' games under way on their boards, each once")
    func liveGamesFromBoards() {
        let live = ScoreboardGame(
            gameID: "77",
            state: "in",
            completed: false,
            competitors: [
                ScoreboardCompetitor(teamID: "2305", homeAway: "home", score: 41),
                ScoreboardCompetitor(teamID: "2306", homeAway: "away", score: 38),
            ],
            period: 2,
            teamNames: ["2305": "Kansas", "2306": "K-State"],
            clock: "4:12"
        )
        let over = ScoreboardGame(
            gameID: "78",
            state: "post",
            completed: true,
            competitors: [
                ScoreboardCompetitor(teamID: "2305", homeAway: "away", score: 70),
                ScoreboardCompetitor(teamID: "150", homeAway: "home", score: 66),
            ]
        )
        let scheduled = game(id: "77", start: Self.now.addingTimeInterval(-3600))
        let games = HomeFeed.liveGames(
            teams: [jayhawks, chiefs],
            boards: [.mensCollegeBasketball: [live, over]],
            seasons: [jayhawks.id: [scheduled]]
        )

        #expect(games.map(\.id) == ["77"])
        #expect(games.first?.favoriteIsHome == true)
        #expect(games.first?.state.homeScore == 41)
        #expect(games.first?.state.awayScore == 38)
        #expect(games.first?.state.phase == .live)
        #expect(games.first?.game == scheduled)
    }

    // MARK: Section state

    @Test("A section loads once any favorite's feed has answered, and fails only when all failed")
    func combinedState() {
        #expect(HomeFeed.combinedState([]) == .loaded)
        #expect(HomeFeed.combinedState([.loading, .failed]) == .loading)
        #expect(HomeFeed.combinedState([.failed, .loaded]) == .loaded)
        #expect(HomeFeed.combinedState([.failed, .failed]) == .failed)
    }
}

// MARK: - Around Your Leagues

/// Around Your Leagues (`HomeFeed.leagueGames` and the rest): which of a
/// league board's games a block lists, in what order, how many, how each
/// reads, and when a board is fetched again.
@Suite("Home Around Your Leagues")
struct HomeLeaguesTests {
    /// Tuesday, Oct 6, 2026, 16:00 UTC: noon in New York.
    static let now = Date(timeIntervalSince1970: 1_791_302_400)

    private let chiefs = TeamCatalog.seeded(league: .nfl, espnID: "12")!
    private let jayhawks = TeamCatalog.seeded(league: .mensCollegeBasketball, espnID: "2305")!

    /// A two-team game on a board, `away` at `home`.
    private func board(
        _ id: String,
        state: String,
        start: TimeInterval?,
        away: (id: String, score: Int, rank: Int?) = ("1", 0, nil),
        home: (id: String, score: Int, rank: Int?) = ("2", 0, nil),
        completed: Bool? = nil,
        broadcast: String = ""
    ) -> ScoreboardGame {
        ScoreboardGame(
            gameID: id,
            state: state,
            completed: completed ?? (state == "post"),
            competitors: [
                ScoreboardCompetitor(teamID: home.id, homeAway: "home", score: home.score),
                ScoreboardCompetitor(teamID: away.id, homeAway: "away", score: away.score),
            ],
            startDate: start.map { Self.now.addingTimeInterval($0) },
            teams: [
                home.id: ScoreboardTeam(shortName: "Home \(home.id)", rank: home.rank, winner: home.score > away.score),
                away.id: ScoreboardTeam(shortName: "Away \(away.id)", rank: away.rank, winner: away.score > home.score),
            ],
            broadcast: broadcast
        )
    }

    private let hour: TimeInterval = 60 * 60

    @Test("Today asks for today's board; This Week for each day from two back to seven on, in Eastern days")
    func dates() {
        #expect(HomeFeed.leagueDays(span: .today, now: Self.now) == ["20261006"])
        let week = HomeFeed.leagueDays(span: .week, now: Self.now)
        #expect(week.count == 10)
        #expect(week.first == "20261004")
        #expect(week.last == "20261013")
        #expect(week.contains("20261006"))
        // 02:00 UTC is still the evening before in New York.
        let lateNight = Date(timeIntervalSince1970: 1_791_252_000)
        #expect(HomeFeed.leagueDays(span: .today, now: lateNight) == ["20261005"])
        let site = "https://site.api.espn.com/apis/site/v2/sports"
        let urls = HomeFeed.leagueURLs(.nfl, span: .week, settings: .standard, now: Self.now)
        // ESPN's range form answers 400: a request a day.
        #expect(urls.first == "\(site)/football/nfl/scoreboard?dates=20261004")
        #expect(!urls.contains { $0.contains("-2026") })
        #expect(HomeFeed.leagueURL(.nfl, span: .week, settings: .standard, now: Self.now) == urls.joined(separator: " "))
        #expect(HomeFeed.leagueURL(.nfl, span: .today, settings: .standard, now: Self.now)
            == "\(site)/football/nfl/scoreboard?dates=20261006")
    }

    @Test("A span's days load as one board, each game once in day order; any day failing fails the span")
    func spanLoads() async {
        let days = ["d1", "d2", "d3"]
        let boards: [String: [ScoreboardGame]] = [
            "d1": [board("a", state: "post", start: -hour)],
            "d2": [board("b", state: "pre", start: hour), board("a", state: "post", start: -hour)],
            "d3": [board("c", state: "pre", start: 2 * hour)],
        ]
        let merged = await HomeFeed.loadBoards(days, policy: .persist) { url, _ in .success(boards[url] ?? []) }
        #expect((try? merged.get())?.map(\.gameID) == ["a", "b", "c"])
        let failed = await HomeFeed.loadBoards(days, policy: .persist) { url, _ in
            url == "d2" ? .failure(.httpError(status: 400)) : .success(boards[url] ?? [])
        }
        #expect((try? failed.get()) == nil)
    }

    @Test("A block lists live games first, then those to come by start, then results newest first")
    func ordering() {
        let games = HomeFeed.leagueGames(
            [
                board("final-old", state: "post", start: -30 * hour),
                board("upcoming-late", state: "pre", start: 6 * hour),
                board("live-late", state: "in", start: -1 * hour),
                board("final-new", state: "post", start: -4 * hour),
                board("upcoming-soon", state: "pre", start: 2 * hour),
                board("live-early", state: "in", start: -2 * hour),
                board("upcoming-undated", state: "pre", start: nil),
                // Listed twice, as a range's day and today's board may.
                board("live-early", state: "in", start: -2 * hour),
            ],
            league: .nfl,
            favorites: [chiefs],
            settings: .standard
        )
        #expect(games.map(\.id) == [
            "live-early", "live-late", "upcoming-soon", "upcoming-late", "upcoming-undated", "final-new", "final-old",
        ])
        #expect(games.map(\.phase) == [.live, .live, .upcoming, .upcoming, .upcoming, .final, .final])
    }

    @Test("The favorites' own games are left out unless Include My Teams' Games is on, then marked")
    func favoritesGames() throws {
        let boards = [
            board("chiefs", state: "pre", start: hour, away: ("12", 0, nil), home: ("13", 0, nil)),
            board("other", state: "pre", start: 2 * hour),
        ]
        let without = HomeFeed.leagueGames(boards, league: .nfl, favorites: [chiefs], settings: .standard)
        #expect(without.map(\.id) == ["other"])
        #expect(without.first?.favorite == nil)

        var settings = HomeLeaguesSettings.standard
        settings.includesMyTeams = true
        let with = HomeFeed.leagueGames(boards, league: .nfl, favorites: [chiefs], settings: settings)
        #expect(with.map(\.id) == ["chiefs", "other"])
        let chiefsGame = try #require(with.first)
        #expect(chiefsGame.favorite == chiefs)
        // The favorite draws as itself, its opponent as the board names it.
        #expect(chiefsGame.awayTeam == chiefs)
        #expect(chiefsGame.homeTeam.shortName == "Home 13")
        #expect(chiefsGame.isFavorite(chiefsGame.away))
        #expect(!chiefsGame.isFavorite(chiefsGame.home))

        // A favorite in another league is no favorite here.
        let elsewhere = HomeFeed.leagueGames(boards, league: .nfl, favorites: [jayhawks], settings: .standard)
        #expect(elsewhere.map(\.id) == ["chiefs", "other"])
    }

    @Test("Top 25 only keeps a college game with a ranked side, and never filters a pro league")
    func rankedOnly() {
        let boards = [
            board("ranked-home", state: "pre", start: hour, home: ("2", 0, 7)),
            board("ranked-away", state: "pre", start: 2 * hour, away: ("1", 0, 25)),
            board("unranked", state: "pre", start: 3 * hour),
        ]
        let college = HomeFeed.leagueGames(boards, league: .collegeFootball, favorites: [], settings: .standard)
        #expect(college.map(\.id) == ["ranked-home", "ranked-away"])
        #expect(college.first?.rank(of: college[0].home) == 7)

        var everyone = HomeLeaguesSettings.standard
        everyone.rankedOnly = false
        #expect(HomeFeed.leagueGames(boards, league: .collegeFootball, favorites: [], settings: everyone).count == 3)
        #expect(HomeFeed.leagueGames(boards, league: .nfl, favorites: [], settings: .standard).count == 3)
    }

    @Test("A block shows its first few games until See All opens the rest")
    func capping() {
        let games = HomeFeed.leagueGames(
            (0..<7).map { board("g\($0)", state: "pre", start: TimeInterval($0 + 1) * hour) },
            league: .nfl,
            favorites: [],
            settings: .standard
        )
        let three = HomeFeed.cappedLeagueGames(games, limit: .three, expanded: false)
        #expect(three.shown.map(\.id) == ["g0", "g1", "g2"])
        #expect(three.hiddenCount == 4)
        #expect(HomeFeed.cappedLeagueGames(games, limit: .three, expanded: true).shown.count == 7)
        #expect(HomeFeed.cappedLeagueGames(games, limit: .all, expanded: false).hiddenCount == 0)
        #expect(HomeFeed.cappedLeagueGames(games, limit: .ten, expanded: false).shown.count == 7)
        #expect(HomeLeaguesGameLimit.all.count == nil)
        #expect(HomeLeaguesGameLimit.five.count == 5)
    }

    @Test("The section shows while a board loads, fails or has games, and goes when every one is empty")
    func sectionVisibility() {
        let game = HomeFeed.leagueGames([board("g", state: "pre", start: hour)], league: .nfl, favorites: [], settings: .standard)
        #expect(!HomeFeed.leaguesSectionShows([]))
        #expect(!HomeFeed.leaguesSectionShows([HomeLeagueBlock(league: .nfl, games: [], state: .loaded)]))
        #expect(HomeFeed.leaguesSectionShows([HomeLeagueBlock(league: .nfl, games: [], state: .loading)]))
        #expect(HomeFeed.leaguesSectionShows([HomeLeagueBlock(league: .nfl, games: [], state: .failed)]))
        #expect(HomeFeed.leaguesSectionShows([
            HomeLeagueBlock(league: .nfl, games: game, state: .loaded),
            HomeLeagueBlock(league: .mlb, games: [], state: .loaded),
        ]))
    }

    @Test("Leagues with no games fold into one closing line; loading and failed boards keep their blocks")
    func quietLeaguesFold() {
        let game = HomeFeed.leagueGames([board("g", state: "pre", start: hour)], league: .nfl, favorites: [], settings: .standard)
        let parts = HomeFeed.partitionLeagueBlocks([
            HomeLeagueBlock(league: .nfl, games: game, state: .loaded),
            HomeLeagueBlock(league: .mlb, games: [], state: .loaded),
            HomeLeagueBlock(league: .nba, games: [], state: .loading),
            HomeLeagueBlock(league: .nhl, games: [], state: .failed),
        ])
        #expect(parts.shown.map(\.league) == [.nfl, .nba, .nhl])
        #expect(parts.quiet.map(\.league) == [.mlb])
    }

    @Test("Today's board is polled each minute only while a game on it is live or about to start")
    func pollingCadence() {
        let quiet = [board("later", state: "pre", start: 3 * hour), board("done", state: "post", start: -5 * hour)]
        #expect(HomeFeed.todayBoardInterval(quiet, now: Self.now) == HomeFeed.leagueQuietInterval)
        #expect(HomeFeed.todayBoardInterval(quiet + [board("on", state: "in", start: -hour)], now: Self.now) == HomeFeed.leagueLiveInterval)
        #expect(HomeFeed.todayBoardInterval([board("soon", state: "pre", start: 10 * 60)], now: Self.now) == HomeFeed.leagueLiveInterval)
        // A start long past that never came is a stale listing, not a game.
        #expect(HomeFeed.todayBoardInterval([board("stale", state: "pre", start: -5 * hour)], now: Self.now) == HomeFeed.leagueQuietInterval)

        let url = "today"
        let fresh = HomeLeagueFetch(url: url, games: quiet, fetchedAt: Self.now.addingTimeInterval(-60))
        #expect(HomeFeed.leagueBoardIsDue(fetch: nil, url: url, span: .today, failedAt: nil, now: Self.now))
        #expect(!HomeFeed.leagueBoardIsDue(fetch: fresh, url: url, span: .today, failedAt: nil, now: Self.now))
        // A new day, or Top 25 switched, is another request.
        #expect(HomeFeed.leagueBoardIsDue(fetch: fresh, url: "tomorrow", span: .today, failedAt: nil, now: Self.now))
        #expect(HomeFeed.leagueBoardIsDue(
            fetch: fresh, url: url, span: .today, failedAt: nil,
            now: Self.now.addingTimeInterval(HomeFeed.leagueQuietInterval)
        ))
        // The week's span keeps half an hour.
        let week = HomeLeagueFetch(url: url, games: [], fetchedAt: Self.now.addingTimeInterval(-20 * 60))
        #expect(!HomeFeed.leagueBoardIsDue(fetch: week, url: url, span: .week, failedAt: nil, now: Self.now))
        // A failure waits before it's asked again.
        #expect(!HomeFeed.leagueBoardIsDue(fetch: nil, url: url, span: .today, failedAt: Self.now.addingTimeInterval(-30), now: Self.now))
        #expect(HomeFeed.leagueBoardIsDue(
            fetch: nil, url: url, span: .today,
            failedAt: Self.now.addingTimeInterval(-HomeFeed.leagueRetryInterval), now: Self.now
        ))
    }

    @Test("Today's board lays its live readings over the week's span, and adds what the span lacks")
    func overlay() {
        let week = [board("a", state: "pre", start: hour), board("b", state: "post", start: -30 * hour)]
        let today = [board("a", state: "in", start: hour, away: ("1", 7, nil)), board("c", state: "pre", start: 2 * hour)]
        let merged = HomeFeed.overlay(week, with: today, addingNew: true)
        #expect(merged.map(\.gameID) == ["a", "b", "c"])
        #expect(merged.first?.state == "in")
        #expect(HomeFeed.overlay(week, with: today, addingNew: false).map(\.gameID) == ["a", "b"])
        #expect(HomeFeed.overlay(week, with: [], addingNew: true) == week)
    }

    @Test("A row reads as the game stands: live with its stage, to come with its start, over as Final")
    func status() throws {
        let nfl = parseScoreboard(from: try Fixture.json("nfl_scoreboard_20260927"))
        var settings = HomeLeaguesSettings.standard
        settings.includesMyTeams = true
        let games = HomeFeed.leagueGames(nfl.games, league: .nfl, favorites: [chiefs], settings: settings)
        // Live first, then the two finals, the later start first.
        #expect(games.map(\.id) == ["401872962", "401872961", "401872952"])

        let sunday = try #require(parseGameDate("2026-09-27T23:00Z"))
        let live = HomeFeed.leagueStatus(of: games[0], now: sunday)
        #expect(live == HomeLeagueStatus(primary: "Live", detail: "4th Quarter · 0:48", isLive: true))
        #expect(games[0].accessibilityLabel(now: sunday) == "Rams 26, Broncos 23, Live, 4th Quarter · 0:48")

        let result = HomeFeed.leagueStatus(of: games[2], now: sunday)
        #expect(result.primary == "Final")
        #expect(!result.isLive)
        #expect(games[2].isWinner(games[2].away))
        #expect(!games[2].isWinner(games[2].home))
        #expect(games[2].accessibilityLabel(now: sunday).hasPrefix("Chiefs 24, Dolphins 10, Final"))
        #expect(games[2].accessibilityLabel(now: sunday).hasSuffix("your team, Chiefs"))

        // Monday night's, the day before: its start and its networks.
        let monday = parseScoreboard(from: try Fixture.json("nfl_scoreboard_20260928"))
        let upcoming = try #require(HomeFeed.leagueGames(monday.games, league: .nfl, favorites: [], settings: .standard).first)
        let pregame = HomeFeed.leagueStatus(of: upcoming, now: sunday)
        #expect(pregame.detail == "ESPN/ABC")
        #expect(!pregame.isLive)
        #expect(upcoming.shownScore(upcoming.home) == nil)
        #expect(upcoming.accessibilityLabel(now: sunday).hasPrefix("Eagles at Bears, "))

        // A cancelled game reads as one, without its 0–0.
        let mlb = parseScoreboard(from: try Fixture.json("mlb_scoreboard_20260927"))
        let cancelled = try #require(HomeFeed.leagueGames(mlb.games, league: .mlb, favorites: [], settings: .standard).first { $0.id == "401817103" })
        #expect(HomeFeed.leagueStatus(of: cancelled, now: sunday).primary == "Canceled")
        #expect(cancelled.shownScore(cancelled.home) == nil)
    }

    @Test("A card picks out the winner, the side ahead while live (both while level), the reader's team before")
    func emphasis() throws {
        func game(_ board: ScoreboardGame, favorites: [TeamRef] = []) throws -> HomeLeagueGame {
            var settings = HomeLeaguesSettings.standard
            settings.includesMyTeams = true
            return try #require(HomeFeed.leagueGames([board], league: .nfl, favorites: favorites, settings: settings).first)
        }

        let live = try game(board("live", state: "in", start: -hour, away: ("1", 14, nil), home: ("2", 10, nil)))
        #expect(live.isEmphasized(live.away))
        #expect(!live.isEmphasized(live.home))
        let level = try game(board("level", state: "in", start: -hour, away: ("1", 7, nil), home: ("2", 7, nil)))
        #expect(level.isEmphasized(level.away))
        #expect(level.isEmphasized(level.home))

        let final = try game(board("final", state: "post", start: -4 * hour, away: ("1", 3, nil), home: ("2", 20, nil)))
        #expect(!final.isEmphasized(final.away))
        #expect(final.isEmphasized(final.home))
        let draw = try game(board("draw", state: "post", start: -4 * hour, away: ("1", 1, nil), home: ("2", 1, nil)))
        #expect(draw.isEmphasized(draw.away))
        #expect(draw.isEmphasized(draw.home))

        // Before it starts: the reader's own team, if either is.
        let upcoming = try game(board("next", state: "pre", start: 2 * hour, away: ("12", 0, nil), home: ("2", 0, nil)), favorites: [chiefs])
        #expect(upcoming.isEmphasized(upcoming.away))
        #expect(!upcoming.isEmphasized(upcoming.home))
        let neither = try game(board("other", state: "pre", start: 2 * hour))
        #expect(!neither.isEmphasized(neither.away))
        #expect(!neither.isEmphasized(neither.home))
    }

    @Test("A league's label counts its most pressing games; a card's status line is short")
    func railWords() throws {
        let live = board("live", state: "in", start: -hour)
        let upcoming = board("next", state: "pre", start: 2 * hour)
        let final = board("final", state: "post", start: -4 * hour)
        func games(_ boards: [ScoreboardGame]) -> [HomeLeagueGame] {
            HomeFeed.leagueGames(boards, league: .nfl, favorites: [], settings: .standard)
        }
        #expect(HomeFeed.leagueSummary(games([final, upcoming, live, live])) == "1 live")
        #expect(HomeFeed.leagueSummary(games([final, upcoming, board("next2", state: "pre", start: 3 * hour)])) == "2 upcoming")
        #expect(HomeFeed.leagueSummary(games([final])) == "1 final")
        #expect(HomeFeed.leagueSummary([]) == nil)

        #expect(HomeFeed.shortStage("4th Quarter · 0:48") == "4th 0:48")
        #expect(HomeFeed.shortStage("2nd Half · 67'") == "2nd 67'")
        #expect(HomeFeed.shortStage("3rd Period · 12:01") == "3rd 12:01")
        #expect(HomeFeed.shortStage("5th Inning") == "5th")
        #expect(HomeFeed.shortStage("Halftime") == "Halftime")
        #expect(HomeFeed.shortStage("Extra Time · 105'") == "ET 105'")

        // A live card says where the game is, after its own "Live".
        let nfl = parseScoreboard(from: try Fixture.json("nfl_scoreboard_20260927"))
        let listed = games(nfl.games)
        let sunday = try #require(parseGameDate("2026-09-27T23:00Z"))
        let underWay = try #require(listed.first { $0.id == "401872962" })
        #expect(HomeFeed.leagueCardStatus(of: underWay, now: sunday) == "4th 0:48")
        let played = try #require(listed.first { $0.phase == .final })
        #expect(HomeFeed.leagueCardStatus(of: played, now: sunday).hasPrefix("Final"))
        // A result from another day says which, by its weekday alone.
        let dayOld = try #require(games([board("old", state: "post", start: -30 * hour)]).first)
        let calendar = HomeFeedTests.calendar
        let weekday = Self.now.addingTimeInterval(-30 * hour).formatted(
            Date.FormatStyle(calendar: calendar, timeZone: calendar.timeZone).weekday(.abbreviated)
        )
        #expect(HomeFeed.leagueCardStatus(of: dayOld, now: Self.now, calendar: calendar) == "Final · \(weekday)")
        #expect(HomeFeed.leagueCardStatus(of: dayOld, now: Self.now.addingTimeInterval(-29 * hour), calendar: calendar) == "Final")
    }

    @Test("A row's status column never needs more than its width: the time alone, the day and channel beneath")
    func rowStatus() throws {
        let calendar = HomeFeedTests.calendar
        func row(_ board: ScoreboardGame) throws -> HomeLeagueStatus {
            let game = try #require(HomeFeed.leagueGames([board], league: .nfl, favorites: [], settings: .standard).first)
            return HomeFeed.leagueRowStatus(of: game, now: Self.now, calendar: calendar)
        }

        // To come: the time on its own line, the day with the channel.
        let tomorrow = try row(board("next", state: "pre", start: 26 * hour, broadcast: "ESPN"))
        #expect(tomorrow.primary == GameCardContent.timeLabel(of: Self.now.addingTimeInterval(26 * hour), calendar: calendar))
        #expect(tomorrow.detail == "Tomorrow · ESPN")
        #expect(!tomorrow.isLive)
        // No channel named: the day alone.
        #expect(try row(board("later", state: "pre", start: 4 * hour)).detail == "Today")

        // Inside the hour the countdown stays whole, over the channel.
        let soon = try row(board("soon", state: "pre", start: 25 * 60, broadcast: "ESPN"))
        #expect(soon.primary == "In 25 min")
        #expect(soon.detail == "ESPN")

        // Under way: the short stage. Over: as the card's label has it.
        let nfl = parseScoreboard(from: try Fixture.json("nfl_scoreboard_20260927"))
        let listed = HomeFeed.leagueGames(nfl.games, league: .nfl, favorites: [], settings: .standard)
        let sunday = try #require(parseGameDate("2026-09-27T23:00Z"))
        let underWay = try #require(listed.first { $0.id == "401872962" })
        #expect(HomeFeed.leagueRowStatus(of: underWay, now: sunday)
            == HomeLeagueStatus(primary: "Live", detail: "4th 0:48", isLive: true))
        let played = try #require(listed.first { $0.phase == .final })
        #expect(HomeFeed.leagueRowStatus(of: played, now: sunday) == HomeFeed.leagueStatus(of: played, now: sunday))
    }

    @Test("A league row opens a game sheet from the favorite's side, else the home side's")
    func sheetEntry() throws {
        let nfl = parseScoreboard(from: try Fixture.json("nfl_scoreboard_20260927"))
        var settings = HomeLeaguesSettings.standard
        settings.includesMyTeams = true
        let games = HomeFeed.leagueGames(nfl.games, league: .nfl, favorites: [chiefs], settings: settings)

        // Rams at Broncos, followed by neither: the Broncos' side.
        let neutral = HomeFeed.sheetEntry(for: try #require(games.first { $0.id == "401872962" }), now: Self.now)
        #expect(neutral.team.espnID == "7")
        #expect(neutral.team.shortName == "Broncos")
        #expect(neutral.team.colorHex == "0a2343")
        #expect(neutral.game.gameID == "401872962")
        #expect(neutral.game.opponent == "Rams")
        #expect(neutral.game.opponentID == "14")
        #expect(neutral.game.gameHome)
        #expect(neutral.game.score == "23")
        #expect(neutral.game.opponentScore == "26")
        #expect(!neutral.game.completed)
        #expect(neutral.game.channel == "NBC")
        #expect(neutral.game.location == "Empower Field at Mile High")
        #expect(neutral.game.competition == .nfl)
        #expect(!neutral.game.date.isEmpty)

        // The Chiefs' win at Miami: theirs.
        let followed = HomeFeed.sheetEntry(for: try #require(games.first { $0.id == "401872952" }), now: Self.now)
        #expect(followed.team == chiefs)
        #expect(!followed.game.gameHome)
        #expect(followed.game.score == "24")
        #expect(followed.game.opponentScore == "10")
        #expect(followed.game.gameWin)
        #expect(followed.game.completed)
    }
}
